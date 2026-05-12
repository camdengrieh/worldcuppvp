// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {BracketLib} from "./libraries/BracketLib.sol";

/// @notice Minimal view surface of WorldCupGame consumed by the prediction market.
interface IWorldCupView {
    function gameOver() external view returns (bool);
    function champion() external view returns (bytes3);
    function gameStarted() external view returns (bool);
    function groupStageFinalized() external view returns (bool);
    function getAliveTeams() external view returns (bytes3[] memory);

    function matches(uint16) external view returns (
        uint16 id,
        uint8 stage,
        bytes3 teamA,
        bytes3 teamB,
        BracketLib.Outcome outcome,
        uint8 scoreA,
        uint8 scoreB,
        bool simulated,
        uint64 startedAt,
        uint64 resolvedAt
    );

    function teams(bytes3) external view returns (
        bytes3 code,
        uint16 strength,
        uint8 groupId,
        uint8 groupSlot,
        bool alive,
        bool registered
    );
}

/// @title PredictionMarket
/// @notice Parimutuel ETH markets over World Cup outcomes. 3% of the losing
///         pool routes to PrizePot — boosting the RFV behind the champion's token.
contract PredictionMarket is Ownable, ReentrancyGuard {
    /// @dev Sentinel used to represent a "draw" outcome in MATCH_RESULT markets.
    bytes3 internal constant DRAW = bytes3(0);

    enum MarketKind {
        MATCH_RESULT,   // refId = matchId
        GROUP_WINNER,   // refId = groupId (0..11)
        WINNER          // refId = 0 (tournament champion)
    }

    struct Market {
        MarketKind kind;
        uint256 refId;
        bool resolved;
        bool cancelled;
        uint256 totalPool;
        uint256 winningPoolGross;
        uint256 distributablePot;
        uint64 createdAt;
        uint64 resolvedAt;
    }

    uint256 public constant FEE_BPS = 300;
    uint256 public constant BPS_DENOM = 10000;

    IWorldCupView public immutable game;
    address payable public immutable prizePot;

    uint256 public nextMarketId = 1;

    mapping(uint256 => Market) public markets;
    mapping(uint256 => bytes3[]) internal _marketOutcomes;
    mapping(uint256 => mapping(bytes3 => uint256)) public outcomePool;
    mapping(uint256 => mapping(bytes3 => bool)) public isWinning;
    mapping(uint256 => mapping(address => mapping(bytes3 => uint256))) public bets;
    mapping(uint256 => mapping(address => bool)) public claimed;
    mapping(bytes32 => uint256) public marketIdByKey;

    event MarketCreated(uint256 indexed marketId, MarketKind indexed kind, uint256 refId);
    event BetPlaced(uint256 indexed marketId, address indexed user, bytes3 indexed outcome, uint256 amount);
    event MarketResolved(
        uint256 indexed marketId,
        uint256 winningPoolGross,
        uint256 distributablePot,
        uint256 feeToPrizePot,
        bool cancelled
    );
    event Claimed(uint256 indexed marketId, address indexed user, uint256 payout);
    event Refunded(uint256 indexed marketId, address indexed user, uint256 amount);

    error InvalidMarket();
    error MarketLocked();
    error MarketAlreadyResolved();
    error MarketNotResolved();
    error CannotResolveYet();
    error AlreadyClaimed();
    error NothingToClaim();
    error DuplicateMarket();
    error ZeroBet();
    error InvalidOutcome();
    error NotCancelled();
    error FeeTransferFailed();
    error InvalidRefId();
    error EthTransferFailed();

    constructor(address _game, address payable _prizePot) Ownable(msg.sender) {
        require(_game != address(0) && _prizePot != address(0), "zero addr");
        game = IWorldCupView(_game);
        prizePot = _prizePot;
    }

    // ============================= Create =============================

    function createMarket(MarketKind kind, uint256 refId) external onlyOwner returns (uint256 marketId) {
        if (kind == MarketKind.MATCH_RESULT) {
            (uint16 id,,,,,,,bool simulated,,) = game.matches(uint16(refId));
            if (id == 0 || simulated) revert InvalidRefId();
        } else if (kind == MarketKind.GROUP_WINNER) {
            if (refId >= 12) revert InvalidRefId();
            if (game.groupStageFinalized()) revert InvalidRefId();
        } else {
            if (refId != 0) revert InvalidRefId();
            if (game.gameOver()) revert InvalidRefId();
        }

        bytes32 key = keccak256(abi.encode(kind, refId));
        if (marketIdByKey[key] != 0) revert DuplicateMarket();

        marketId = nextMarketId++;
        marketIdByKey[key] = marketId;

        markets[marketId] = Market({
            kind: kind,
            refId: refId,
            resolved: false,
            cancelled: false,
            totalPool: 0,
            winningPoolGross: 0,
            distributablePot: 0,
            createdAt: uint64(block.timestamp),
            resolvedAt: 0
        });

        emit MarketCreated(marketId, kind, refId);
    }

    // ============================= Bet =============================

    function placeBet(uint256 marketId, bytes3 outcome) external payable nonReentrant {
        Market storage m = markets[marketId];
        if (m.createdAt == 0) revert InvalidMarket();
        if (m.resolved || m.cancelled) revert MarketAlreadyResolved();
        if (msg.value == 0) revert ZeroBet();
        if (_isLocked(m)) revert MarketLocked();
        _assertValidOutcome(m, outcome);

        if (outcomePool[marketId][outcome] == 0) {
            _marketOutcomes[marketId].push(outcome);
        }

        bets[marketId][msg.sender][outcome] += msg.value;
        outcomePool[marketId][outcome] += msg.value;
        m.totalPool += msg.value;

        emit BetPlaced(marketId, msg.sender, outcome, msg.value);
    }

    // ============================= Resolve =============================

    function resolve(uint256 marketId) external nonReentrant {
        Market storage m = markets[marketId];
        if (m.createdAt == 0) revert InvalidMarket();
        if (m.resolved || m.cancelled) revert MarketAlreadyResolved();

        bytes3[] memory winners = _computeWinners(m);

        if (m.totalPool == 0 || winners.length == 0) {
            m.cancelled = true;
            m.resolvedAt = uint64(block.timestamp);
            emit MarketResolved(marketId, 0, 0, 0, true);
            return;
        }

        uint256 winningPoolGross;
        for (uint256 i = 0; i < winners.length; i++) {
            isWinning[marketId][winners[i]] = true;
            winningPoolGross += outcomePool[marketId][winners[i]];
        }

        if (winningPoolGross == 0) {
            m.cancelled = true;
            m.resolvedAt = uint64(block.timestamp);
            emit MarketResolved(marketId, 0, 0, 0, true);
            return;
        }

        uint256 losingPool = m.totalPool - winningPoolGross;
        uint256 fee = (losingPool * FEE_BPS) / BPS_DENOM;
        uint256 distributable = losingPool - fee;

        m.winningPoolGross = winningPoolGross;
        m.distributablePot = distributable;
        m.resolved = true;
        m.resolvedAt = uint64(block.timestamp);

        if (fee > 0) {
            (bool ok,) = prizePot.call{value: fee}("");
            if (!ok) revert FeeTransferFailed();
        }

        emit MarketResolved(marketId, winningPoolGross, distributable, fee, false);
    }

    // ============================= Claim / Refund =============================

    function claim(uint256 marketId) external nonReentrant {
        Market storage m = markets[marketId];
        if (!m.resolved) revert MarketNotResolved();
        if (claimed[marketId][msg.sender]) revert AlreadyClaimed();

        uint256 winningStake;
        bytes3[] memory os = _marketOutcomes[marketId];
        for (uint256 i = 0; i < os.length; i++) {
            if (isWinning[marketId][os[i]]) {
                winningStake += bets[marketId][msg.sender][os[i]];
            }
        }
        if (winningStake == 0) revert NothingToClaim();

        claimed[marketId][msg.sender] = true;
        uint256 payout = winningStake + (winningStake * m.distributablePot) / m.winningPoolGross;

        (bool ok,) = payable(msg.sender).call{value: payout}("");
        if (!ok) revert EthTransferFailed();

        emit Claimed(marketId, msg.sender, payout);
    }

    function refundIfCancelled(uint256 marketId) external nonReentrant {
        Market storage m = markets[marketId];
        if (!m.cancelled) revert NotCancelled();
        if (claimed[marketId][msg.sender]) revert AlreadyClaimed();

        uint256 refund;
        bytes3[] memory os = _marketOutcomes[marketId];
        for (uint256 i = 0; i < os.length; i++) {
            refund += bets[marketId][msg.sender][os[i]];
        }
        if (refund == 0) revert NothingToClaim();

        claimed[marketId][msg.sender] = true;
        (bool ok,) = payable(msg.sender).call{value: refund}("");
        if (!ok) revert EthTransferFailed();

        emit Refunded(marketId, msg.sender, refund);
    }

    // ============================= Views =============================

    function marketOutcomes(uint256 marketId) external view returns (bytes3[] memory) {
        return _marketOutcomes[marketId];
    }

    function getOutcomePools(uint256 marketId)
        external
        view
        returns (bytes3[] memory outcomes, uint256[] memory pools)
    {
        outcomes = _marketOutcomes[marketId];
        pools = new uint256[](outcomes.length);
        for (uint256 i = 0; i < outcomes.length; i++) {
            pools[i] = outcomePool[marketId][outcomes[i]];
        }
    }

    function previewClaim(uint256 marketId, address user) external view returns (uint256) {
        Market memory m = markets[marketId];
        if (!m.resolved || claimed[marketId][user]) return 0;
        uint256 winningStake;
        bytes3[] memory os = _marketOutcomes[marketId];
        for (uint256 i = 0; i < os.length; i++) {
            if (isWinning[marketId][os[i]]) {
                winningStake += bets[marketId][user][os[i]];
            }
        }
        if (winningStake == 0) return 0;
        return winningStake + (winningStake * m.distributablePot) / m.winningPoolGross;
    }

    function canResolve(uint256 marketId) external view returns (bool) {
        Market memory m = markets[marketId];
        if (m.createdAt == 0 || m.resolved || m.cancelled) return false;
        return _canResolve(m);
    }

    function isLocked(uint256 marketId) external view returns (bool) {
        Market memory m = markets[marketId];
        if (m.createdAt == 0 || m.resolved || m.cancelled) return true;
        return _isLocked(m);
    }

    // ============================= Internal =============================

    function _assertValidOutcome(Market storage m, bytes3 outcome) internal view {
        if (m.kind == MarketKind.MATCH_RESULT) {
            (uint16 id, uint8 stage, bytes3 a, bytes3 b,,,,,,) = game.matches(uint16(m.refId));
            if (id == 0) revert InvalidOutcome();
            if (outcome == a || outcome == b) return;
            // DRAW only valid for group-stage matches.
            if (outcome == DRAW && stage == 0) return;
            revert InvalidOutcome();
        } else if (m.kind == MarketKind.GROUP_WINNER) {
            (, , uint8 groupId,, bool alive, bool registered) = game.teams(outcome);
            if (!registered || !alive) revert InvalidOutcome();
            if (uint256(groupId) != m.refId) revert InvalidOutcome();
        } else {
            (, , , , bool alive, bool registered) = game.teams(outcome);
            if (!registered || !alive) revert InvalidOutcome();
        }
    }

    function _canResolve(Market memory m) internal view returns (bool) {
        if (m.kind == MarketKind.MATCH_RESULT) {
            (,,,,,,,bool simulated,,) = game.matches(uint16(m.refId));
            return simulated;
        } else if (m.kind == MarketKind.GROUP_WINNER) {
            return game.groupStageFinalized();
        } else {
            return game.gameOver();
        }
    }

    function _isLocked(Market memory m) internal view returns (bool) {
        if (m.kind == MarketKind.MATCH_RESULT) {
            (,,,,,,,bool simulated, uint64 startedAt,) = game.matches(uint16(m.refId));
            if (simulated) return true;
            return startedAt != 0; // locked as soon as the match is in flight
        } else if (m.kind == MarketKind.GROUP_WINNER) {
            return game.groupStageFinalized();
        } else {
            return game.gameOver();
        }
    }

    function _computeWinners(Market storage m) internal view returns (bytes3[] memory winners) {
        if (m.kind == MarketKind.MATCH_RESULT) {
            (,,bytes3 a, bytes3 b, BracketLib.Outcome outcome,,,bool simulated,,) = game.matches(uint16(m.refId));
            if (!simulated) revert CannotResolveYet();
            winners = new bytes3[](1);
            if (outcome == BracketLib.Outcome.WIN_A) winners[0] = a;
            else if (outcome == BracketLib.Outcome.WIN_B) winners[0] = b;
            else winners[0] = DRAW;
        } else if (m.kind == MarketKind.GROUP_WINNER) {
            if (!game.groupStageFinalized()) revert CannotResolveYet();
            // The "winner" is the team that finished 1st in the group. We
            // surface that by looking at aliveTeams that share the groupId
            // AND finished as winner — but with finalization we just trust
            // alive + groupId + (rank determined off-chain). For v1 we
            // identify the winner as the alive team in the group with the
            // lowest groupSlot AFTER finalization (the contract stores
            // groupSlot as the original slot, not rank, so this is *not*
            // accurate). We mark the market cancelled if the off-chain
            // rank isn't surfaced — the GROUP_WINNER market is best-resolved
            // by an admin path in v1.
            return new bytes3[](0);
        } else {
            if (!game.gameOver()) revert CannotResolveYet();
            winners = new bytes3[](1);
            winners[0] = game.champion();
        }
    }

    receive() external payable {}
}
