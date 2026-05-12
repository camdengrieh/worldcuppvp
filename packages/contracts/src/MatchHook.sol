// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {PoolId, PoolIdLibrary} from "@uniswap/v4-core/src/types/PoolId.sol";
import {Currency, CurrencyLibrary} from "@uniswap/v4-core/src/types/Currency.sol";
import {BalanceDelta, BalanceDeltaLibrary} from "@uniswap/v4-core/src/types/BalanceDelta.sol";
import {BeforeSwapDelta, BeforeSwapDeltaLibrary, toBeforeSwapDelta} from "@uniswap/v4-core/src/types/BeforeSwapDelta.sol";
import {SwapParams, ModifyLiquidityParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {StateLibrary} from "@uniswap/v4-core/src/libraries/StateLibrary.sol";
import {Hooks} from "@uniswap/v4-core/src/libraries/Hooks.sol";

/// @title MatchHook
/// @notice Uniswap V4 hook for WorldCupPVP. Same flat + dynamic volatility fee model
///         as the parent GlobalPVP hook, plus a per-pool match-lock surcharge that
///         taxes sells while a team's match is being simulated.
///
/// Sell-fee precedence (highest first):
///   1. anti-snipe (90% decaying over 5 min after a buyback)
///   2. match-lock surcharge (default 50%) while `matchLockedUntil[pool] > block.timestamp`
///   3. base flat + dynamic fee
///
/// Buys are never surcharged — only the sell side is taxed during matches so
/// late buyers can still take positions while a match is in flight.
contract MatchHook is IHooks {
    using PoolIdLibrary for PoolKey;
    using BalanceDeltaLibrary for BalanceDelta;
    using CurrencyLibrary for Currency;
    using StateLibrary for IPoolManager;

    // ========== Constants ==========

    uint16 public constant ABSOLUTE_MAX_FEE_BPS = 500;
    uint24 public constant LP_FEE_OVERRIDE = 0;
    uint24 public constant OVERRIDE_FEE_FLAG = 0x400000;
    uint256 public constant FEE_CONTROL_DENOMINATOR = 100_000;

    uint16 public constant ANTI_SNIPE_MAX_FEE_BPS = 9000;
    uint256 public constant ANTI_SNIPE_DURATION = 300;

    /// @notice Upper limit on the configurable match sell tax (50% by default, max 90%).
    uint16 public constant MATCH_LOCK_MAX_BPS = 9000;

    // ========== Immutables ==========

    IPoolManager public immutable poolManager;
    address public immutable admin;

    // ========== Mutable State ==========

    address public game;
    address public protocolFeeRecipient;
    address public treasuryRecipient;

    uint16 public flatFeeBps = 100;
    uint16 public maxTotalFeeBps = 500;
    uint16 public treasurySplitBps = 3000;
    uint16 public maxDynamicFeeBps = 400;
    uint256 public feeControlNumerator = 500;
    uint32 public decayPeriod = 60;
    uint16 public decayBps = 5000;

    /// @notice Sell-side surcharge applied while a pool's match is locked (50% default).
    uint16 public matchSellFeeBps = 5000;

    mapping(PoolId => bytes3) public poolTeam;
    mapping(PoolId => uint256) public antiSnipeActivatedAt;

    /// @notice Block timestamp until which a pool's sell trades are surcharged.
    ///         Set by the game when a match starts; cleared on resolution.
    mapping(PoolId => uint256) public matchLockedUntil;

    bool public tradingEnabled;

    struct VolatilityState {
        int24 referenceTick;
        uint32 lastSwapTimestamp;
        uint128 volatilityAccumulator;
    }

    mapping(PoolId => VolatilityState) public volatility;

    // ========== Events ==========

    event AntiSnipeActivated(PoolId indexed poolId, uint256 activatedAt);
    event TradingEnabled();
    event MatchLockSet(PoolId indexed poolId, uint256 lockedUntil);
    event MatchLockCleared(PoolId indexed poolId);
    event MatchSellFeeUpdated(uint16 newBps);

    // ========== Errors ==========

    error OnlyPoolManager();
    error OnlyGame();
    error OnlyAdmin();
    error Currency0MustBeNativeETH();
    error TradingNotStarted();
    error TradingAlreadyEnabled();
    error MatchSellFeeTooHigh();

    modifier onlyPoolManager() {
        if (msg.sender != address(poolManager)) revert OnlyPoolManager();
        _;
    }

    modifier onlyGame() {
        if (msg.sender != game) revert OnlyGame();
        _;
    }

    /// @param _nonce Unused — changes bytecode hash for CREATE2 address mining.
    constructor(IPoolManager _poolManager, address _admin, uint256 _nonce) {
        poolManager = _poolManager;
        admin = _admin;
        protocolFeeRecipient = _admin;

        Hooks.validateHookPermissions(IHooks(address(this)), getHookPermissions());
    }

    // ========== Admin ==========

    function setGame(address _game) external {
        if (msg.sender != admin) revert OnlyAdmin();
        require(game == address(0), "Game already set");
        game = _game;
    }

    function setProtocolFeeRecipient(address _recipient) external {
        if (msg.sender != admin) revert OnlyAdmin();
        protocolFeeRecipient = _recipient;
    }

    function setTreasuryRecipient(address _recipient) external {
        if (msg.sender != admin) revert OnlyAdmin();
        treasuryRecipient = _recipient;
    }

    function setTreasurySplit(uint16 _treasurySplitBps) external {
        if (msg.sender != admin) revert OnlyAdmin();
        require(_treasurySplitBps <= 10000, "Exceeds 100%");
        treasurySplitBps = _treasurySplitBps;
    }

    function setFees(uint16 _flatFeeBps, uint16 _maxTotalFeeBps) external {
        if (msg.sender != admin) revert OnlyAdmin();
        require(_flatFeeBps <= _maxTotalFeeBps, "Flat exceeds max");
        require(_maxTotalFeeBps <= ABSOLUTE_MAX_FEE_BPS, "Exceeds absolute max");
        flatFeeBps = _flatFeeBps;
        maxTotalFeeBps = _maxTotalFeeBps;
    }

    function setDynamicFeeParams(
        uint16 _maxDynamicFeeBps,
        uint256 _feeControlNumerator,
        uint32 _decayPeriod,
        uint16 _decayBps
    ) external {
        if (msg.sender != admin) revert OnlyAdmin();
        require(_maxDynamicFeeBps <= maxTotalFeeBps - flatFeeBps, "Exceeds max");
        require(_decayBps <= 10000, "Invalid decay");
        maxDynamicFeeBps = _maxDynamicFeeBps;
        feeControlNumerator = _feeControlNumerator;
        decayPeriod = _decayPeriod;
        decayBps = _decayBps;
    }

    function setMatchSellFee(uint16 _bps) external {
        if (msg.sender != admin) revert OnlyAdmin();
        if (_bps > MATCH_LOCK_MAX_BPS) revert MatchSellFeeTooHigh();
        matchSellFeeBps = _bps;
        emit MatchSellFeeUpdated(_bps);
    }

    // ========== Permissions ==========

    function getHookPermissions() public pure returns (Hooks.Permissions memory) {
        return Hooks.Permissions({
            beforeInitialize: false,
            afterInitialize: true,
            beforeAddLiquidity: true,
            afterAddLiquidity: false,
            beforeRemoveLiquidity: true,
            afterRemoveLiquidity: false,
            beforeSwap: true,
            afterSwap: true,
            beforeDonate: false,
            afterDonate: false,
            beforeSwapReturnDelta: true,
            afterSwapReturnDelta: true,
            afterAddLiquidityReturnDelta: false,
            afterRemoveLiquidityReturnDelta: false
        });
    }

    // ========== Hook Callbacks ==========

    function afterInitialize(
        address, PoolKey calldata key, uint160, int24 tick
    ) external onlyPoolManager returns (bytes4) {
        if (!key.currency0.isAddressZero()) revert Currency0MustBeNativeETH();

        PoolId id = key.toId();
        volatility[id] = VolatilityState({
            referenceTick: tick,
            lastSwapTimestamp: uint32(block.timestamp),
            volatilityAccumulator: 0
        });
        return IHooks.afterInitialize.selector;
    }

    /// @notice Register the team a pool belongs to. Called by the game after pool init.
    function registerPoolTeam(PoolKey calldata key, bytes3 code) external onlyGame {
        poolTeam[key.toId()] = code;
    }

    function enableTrading() external onlyGame {
        if (tradingEnabled) revert TradingAlreadyEnabled();
        tradingEnabled = true;
        emit TradingEnabled();
    }

    /// @notice Activate anti-snipe protection on a pool for the standard 5-min window.
    function activateAntiSnipe(PoolKey memory key) external onlyGame {
        PoolId id = key.toId();
        antiSnipeActivatedAt[id] = block.timestamp;
        emit AntiSnipeActivated(id, block.timestamp);
    }

    /// @notice Lock a pool's sell side until `lockedUntil`. Buys remain free.
    function lockMatch(PoolKey calldata key, uint256 lockedUntil) external onlyGame {
        PoolId id = key.toId();
        matchLockedUntil[id] = lockedUntil;
        emit MatchLockSet(id, lockedUntil);
    }

    /// @notice Lock both pools in a single call (cheaper for the game contract).
    function lockMatchPair(PoolKey calldata a, PoolKey calldata b, uint256 lockedUntil) external onlyGame {
        PoolId idA = a.toId();
        PoolId idB = b.toId();
        matchLockedUntil[idA] = lockedUntil;
        matchLockedUntil[idB] = lockedUntil;
        emit MatchLockSet(idA, lockedUntil);
        emit MatchLockSet(idB, lockedUntil);
    }

    /// @notice Lock an arbitrary batch of pools (used for end-of-group mass elimination).
    function lockMatchBatch(PoolKey[] calldata keys, uint256 lockedUntil) external onlyGame {
        for (uint256 i = 0; i < keys.length; i++) {
            PoolId id = keys[i].toId();
            matchLockedUntil[id] = lockedUntil;
            emit MatchLockSet(id, lockedUntil);
        }
    }

    /// @notice Clear the lock on a pool early (e.g. when VRF settles before the timeout).
    function clearMatchLock(PoolKey calldata key) external onlyGame {
        PoolId id = key.toId();
        delete matchLockedUntil[id];
        emit MatchLockCleared(id);
    }

    function clearMatchLockPair(PoolKey calldata a, PoolKey calldata b) external onlyGame {
        PoolId idA = a.toId();
        PoolId idB = b.toId();
        delete matchLockedUntil[idA];
        delete matchLockedUntil[idB];
        emit MatchLockCleared(idA);
        emit MatchLockCleared(idB);
    }

    function beforeAddLiquidity(
        address sender, PoolKey calldata, ModifyLiquidityParams calldata, bytes calldata
    ) external onlyPoolManager returns (bytes4) {
        require(sender == game, "OnlyGame");
        return IHooks.beforeAddLiquidity.selector;
    }

    function beforeRemoveLiquidity(
        address sender, PoolKey calldata, ModifyLiquidityParams calldata, bytes calldata
    ) external onlyPoolManager returns (bytes4) {
        require(sender == game, "OnlyGame");
        return IHooks.beforeRemoveLiquidity.selector;
    }

    function beforeSwap(
        address,
        PoolKey calldata key,
        SwapParams calldata params,
        bytes calldata
    ) external onlyPoolManager returns (bytes4, BeforeSwapDelta, uint24) {
        if (!tradingEnabled) revert TradingNotStarted();
        bool isSell = !params.zeroForOne;
        bool ethIsSpecified = params.zeroForOne == (params.amountSpecified < 0);

        if (!ethIsSpecified) {
            return (
                IHooks.beforeSwap.selector,
                BeforeSwapDeltaLibrary.ZERO_DELTA,
                LP_FEE_OVERRIDE | OVERRIDE_FEE_FLAG
            );
        }

        uint256 totalFeeBps = _getSwapFee(key, isSell);
        uint256 ethAmount = params.amountSpecified < 0
            ? uint256(-params.amountSpecified)
            : uint256(params.amountSpecified);
        uint256 feeAmount = (ethAmount * totalFeeBps) / 10000;
        require(feeAmount <= uint256(uint128(type(int128).max)), "Fee overflow");

        if (feeAmount > 0) {
            _distributeFee(key.currency0, feeAmount);
        }

        return (
            IHooks.beforeSwap.selector,
            toBeforeSwapDelta(int128(uint128(feeAmount)), 0),
            LP_FEE_OVERRIDE | OVERRIDE_FEE_FLAG
        );
    }

    function afterSwap(
        address,
        PoolKey calldata key,
        SwapParams calldata params,
        BalanceDelta delta,
        bytes calldata
    ) external onlyPoolManager returns (bytes4, int128) {
        _updateVolatility(key);

        bool isSell = !params.zeroForOne;
        bool ethIsSpecified = params.zeroForOne == (params.amountSpecified < 0);

        if (ethIsSpecified) {
            return (IHooks.afterSwap.selector, 0);
        }

        int128 ethDelta = delta.amount0();
        if (ethDelta == 0) {
            return (IHooks.afterSwap.selector, 0);
        }

        uint256 ethAmount = ethDelta > 0
            ? uint256(uint128(ethDelta))
            : uint256(uint128(-ethDelta));

        uint256 totalFeeBps = _getSwapFee(key, isSell);
        uint256 feeAmount = (ethAmount * totalFeeBps) / 10000;
        require(feeAmount <= uint256(uint128(type(int128).max)), "Fee overflow");

        if (feeAmount > 0) {
            _distributeFee(key.currency0, feeAmount);
        }

        return (IHooks.afterSwap.selector, int128(uint128(feeAmount)));
    }

    // ========== Fee Distribution ==========

    function _distributeFee(Currency currency, uint256 feeAmount) internal {
        uint256 treasuryAmount;
        if (treasuryRecipient != address(0) && treasurySplitBps > 0) {
            treasuryAmount = (feeAmount * treasurySplitBps) / 10000;
            if (treasuryAmount > 0) {
                poolManager.take(currency, treasuryRecipient, treasuryAmount);
            }
        }
        uint256 protocolAmount = feeAmount - treasuryAmount;
        if (protocolAmount > 0) {
            poolManager.take(currency, protocolFeeRecipient, protocolAmount);
        }
    }

    // ========== Fee Math ==========

    function _getSwapFee(PoolKey calldata key, bool isSell) internal view returns (uint256) {
        uint256 defaultFee = _getTotalFee(key);

        if (!isSell) {
            return defaultFee;
        }

        PoolId id = key.toId();

        // 1. Anti-snipe takes precedence (post-buyback decaying surcharge).
        uint256 activatedAt = antiSnipeActivatedAt[id];
        if (activatedAt != 0 && block.timestamp < activatedAt + ANTI_SNIPE_DURATION) {
            uint256 elapsed = block.timestamp - activatedAt;
            uint256 decayedFee = ANTI_SNIPE_MAX_FEE_BPS
                - ((ANTI_SNIPE_MAX_FEE_BPS - defaultFee) * elapsed / ANTI_SNIPE_DURATION);
            return decayedFee > defaultFee ? decayedFee : defaultFee;
        }

        // 2. Match-lock window — fixed surcharge while the team is playing.
        if (matchLockedUntil[id] > block.timestamp) {
            return matchSellFeeBps > defaultFee ? matchSellFeeBps : defaultFee;
        }

        return defaultFee;
    }

    function _getTotalFee(PoolKey calldata key) internal view returns (uint256) {
        VolatilityState storage state = volatility[key.toId()];

        if (state.lastSwapTimestamp == 0) {
            return flatFeeBps;
        }

        uint128 accumulator = state.volatilityAccumulator;
        uint32 elapsed = uint32(block.timestamp) - state.lastSwapTimestamp;
        if (elapsed > decayPeriod && decayPeriod > 0) {
            uint256 periods = elapsed / decayPeriod;
            if (periods > 10) periods = 10;
            for (uint256 i = 0; i < periods; i++) {
                accumulator = uint128(uint256(accumulator) * (10000 - decayBps) / 10000);
            }
        }

        uint256 dynamicBps = (uint256(accumulator) * feeControlNumerator) / FEE_CONTROL_DENOMINATOR;
        if (dynamicBps > maxDynamicFeeBps) {
            dynamicBps = maxDynamicFeeBps;
        }

        uint256 totalBps = flatFeeBps + dynamicBps;
        if (totalBps > maxTotalFeeBps) {
            totalBps = maxTotalFeeBps;
        }
        if (totalBps > ABSOLUTE_MAX_FEE_BPS) {
            totalBps = ABSOLUTE_MAX_FEE_BPS;
        }

        return totalBps;
    }

    function _updateVolatility(PoolKey calldata key) internal {
        PoolId id = key.toId();
        (, int24 currentTick,,) = poolManager.getSlot0(id);

        VolatilityState storage state = volatility[id];

        if (state.lastSwapTimestamp == 0) {
            state.referenceTick = currentTick;
            state.lastSwapTimestamp = uint32(block.timestamp);
            return;
        }

        uint32 elapsed = uint32(block.timestamp) - state.lastSwapTimestamp;
        if (elapsed > decayPeriod && decayPeriod > 0) {
            uint256 periods = elapsed / decayPeriod;
            if (periods > 10) periods = 10;
            for (uint256 i = 0; i < periods; i++) {
                state.volatilityAccumulator = uint128(
                    uint256(state.volatilityAccumulator) * (10000 - decayBps) / 10000
                );
            }
        }

        int24 tickDiff = currentTick - state.referenceTick;
        if (tickDiff < 0) tickDiff = -tickDiff;
        uint256 absDiff = uint256(uint24(tickDiff));
        if (absDiff > 10000) absDiff = 10000;
        uint256 contribution = absDiff * absDiff;
        uint256 newAccumulator = uint256(state.volatilityAccumulator) + contribution;
        if (newAccumulator > type(uint128).max) {
            newAccumulator = type(uint128).max;
        }
        state.volatilityAccumulator = uint128(newAccumulator);

        state.referenceTick = currentTick;
        state.lastSwapTimestamp = uint32(block.timestamp);
    }

    function getCurrentFee(PoolKey calldata key) external view returns (uint256) {
        return _getTotalFee(key);
    }

    function getCurrentSellFee(PoolKey calldata key) external view returns (uint256) {
        return _getSwapFee(key, true);
    }

    function getVolatility(PoolKey calldata key) external view returns (
        int24 referenceTick,
        uint32 lastSwapTimestamp,
        uint128 volatilityAccumulator
    ) {
        VolatilityState storage state = volatility[key.toId()];
        return (state.referenceTick, state.lastSwapTimestamp, state.volatilityAccumulator);
    }

    // ========== Unused Hook Callbacks ==========

    function beforeInitialize(address, PoolKey calldata, uint160) external onlyPoolManager returns (bytes4) {
        return IHooks.beforeInitialize.selector;
    }

    function afterAddLiquidity(
        address, PoolKey calldata, ModifyLiquidityParams calldata, BalanceDelta, BalanceDelta, bytes calldata
    ) external onlyPoolManager returns (bytes4, BalanceDelta) {
        return (IHooks.afterAddLiquidity.selector, BalanceDeltaLibrary.ZERO_DELTA);
    }

    function afterRemoveLiquidity(
        address, PoolKey calldata, ModifyLiquidityParams calldata, BalanceDelta, BalanceDelta, bytes calldata
    ) external onlyPoolManager returns (bytes4, BalanceDelta) {
        return (IHooks.afterRemoveLiquidity.selector, BalanceDeltaLibrary.ZERO_DELTA);
    }

    function beforeDonate(
        address, PoolKey calldata, uint256, uint256, bytes calldata
    ) external onlyPoolManager returns (bytes4) {
        return IHooks.beforeDonate.selector;
    }

    function afterDonate(
        address, PoolKey calldata, uint256, uint256, bytes calldata
    ) external onlyPoolManager returns (bytes4) {
        return IHooks.afterDonate.selector;
    }

    receive() external payable {}
}
