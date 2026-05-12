// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IUnlockCallback} from "@uniswap/v4-core/src/interfaces/callback/IUnlockCallback.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {Currency, CurrencyLibrary} from "@uniswap/v4-core/src/types/Currency.sol";
import {BalanceDelta, BalanceDeltaLibrary} from "@uniswap/v4-core/src/types/BalanceDelta.sol";
import {SwapParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {WorldCupGame} from "./WorldCupGame.sol";
import {TeamLib} from "./libraries/TeamLib.sol";

/// @title TeamSwapRouter
/// @notice Buy / sell team tokens via the WorldCupGame's V4 pools.
contract TeamSwapRouter is IUnlockCallback {
    using CurrencyLibrary for Currency;
    using BalanceDeltaLibrary for BalanceDelta;
    using TeamLib for string;

    IPoolManager public immutable poolManager;
    WorldCupGame public immutable game;

    struct SwapCallbackData {
        PoolKey key;
        SwapParams params;
        address sender;
    }

    event TokensBought(address indexed buyer, bytes3 indexed teamCode, uint256 ethIn, int128 tokensOut);
    event TokensSold(address indexed seller, bytes3 indexed teamCode, uint256 tokensIn, int128 ethOut);

    error TeamNotAlive();
    error ZeroAmount();
    error GameNotStarted();

    constructor(IPoolManager _poolManager, WorldCupGame _game) {
        poolManager = _poolManager;
        game = _game;
    }

    function buyTokens(string calldata teamCode, uint256 minTokensOut)
        external
        payable
        returns (int128 tokensReceived)
    {
        if (msg.value == 0) revert ZeroAmount();
        if (!game.gameStarted()) revert GameNotStarted();
        bytes3 code = TeamLib.toBytes3(teamCode);
        (, , , , bool alive, bool registered) = game.teams(code);
        if (!registered || !alive) revert TeamNotAlive();

        (Currency currency0, Currency currency1, uint24 fee, int24 tickSpacing, IHooks hooks) = game.teamPools(code);
        PoolKey memory key = PoolKey({
            currency0: currency0,
            currency1: currency1,
            fee: fee,
            tickSpacing: tickSpacing,
            hooks: hooks
        });

        SwapParams memory params = SwapParams({
            zeroForOne: true,
            amountSpecified: -int256(msg.value),
            sqrtPriceLimitX96: TickMath.MIN_SQRT_PRICE + 1
        });

        bytes memory result = poolManager.unlock(
            abi.encode(SwapCallbackData({key: key, params: params, sender: msg.sender}))
        );
        BalanceDelta delta = abi.decode(result, (BalanceDelta));
        tokensReceived = delta.amount1();
        require(tokensReceived >= 0 && uint128(tokensReceived) >= minTokensOut, "Slippage");

        emit TokensBought(msg.sender, code, msg.value, tokensReceived);
    }

    function sellTokens(string calldata teamCode, uint256 tokenAmount, uint256 minEthOut)
        external
        returns (int128 ethReceived)
    {
        if (tokenAmount == 0) revert ZeroAmount();
        if (!game.gameStarted()) revert GameNotStarted();
        bytes3 code = TeamLib.toBytes3(teamCode);
        (, , , , bool alive, bool registered) = game.teams(code);
        if (!registered || !alive) revert TeamNotAlive();

        (Currency currency0, Currency currency1, uint24 fee, int24 tickSpacing, IHooks hooks) = game.teamPools(code);
        PoolKey memory key = PoolKey({
            currency0: currency0,
            currency1: currency1,
            fee: fee,
            tickSpacing: tickSpacing,
            hooks: hooks
        });

        address token = Currency.unwrap(currency1);
        IERC20(token).transferFrom(msg.sender, address(this), tokenAmount);

        SwapParams memory params = SwapParams({
            zeroForOne: false,
            amountSpecified: -int256(tokenAmount),
            sqrtPriceLimitX96: TickMath.MAX_SQRT_PRICE - 1
        });

        bytes memory result = poolManager.unlock(
            abi.encode(SwapCallbackData({key: key, params: params, sender: msg.sender}))
        );
        BalanceDelta delta = abi.decode(result, (BalanceDelta));
        ethReceived = delta.amount0();
        require(ethReceived >= 0 && uint128(ethReceived) >= minEthOut, "Slippage");

        emit TokensSold(msg.sender, code, tokenAmount, ethReceived);
    }

    function unlockCallback(bytes calldata data) external returns (bytes memory) {
        require(msg.sender == address(poolManager), "Only PoolManager");
        SwapCallbackData memory cbd = abi.decode(data, (SwapCallbackData));

        BalanceDelta delta = poolManager.swap(cbd.key, cbd.params, "");

        int128 amount0 = delta.amount0();
        int128 amount1 = delta.amount1();

        if (amount0 < 0) {
            poolManager.settle{value: uint256(uint128(-amount0))}();
        } else if (amount0 > 0) {
            poolManager.take(cbd.key.currency0, address(this), uint128(amount0));
        }

        if (amount1 < 0) {
            address token = Currency.unwrap(cbd.key.currency1);
            poolManager.sync(cbd.key.currency1);
            IERC20(token).transfer(address(poolManager), uint256(uint128(-amount1)));
            poolManager.settle();
        } else if (amount1 > 0) {
            poolManager.take(cbd.key.currency1, cbd.sender, uint128(amount1));
        }

        if (amount0 > 0) {
            (bool success,) = cbd.sender.call{value: uint128(amount0)}("");
            require(success, "ETH transfer failed");
        }

        return abi.encode(delta);
    }

    receive() external payable {}
}
