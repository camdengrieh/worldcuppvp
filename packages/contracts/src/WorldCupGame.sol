// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {IUnlockCallback} from "@uniswap/v4-core/src/interfaces/callback/IUnlockCallback.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {PoolId, PoolIdLibrary} from "@uniswap/v4-core/src/types/PoolId.sol";
import {Currency, CurrencyLibrary} from "@uniswap/v4-core/src/types/Currency.sol";
import {BalanceDelta, BalanceDeltaLibrary} from "@uniswap/v4-core/src/types/BalanceDelta.sol";
import {SwapParams, ModifyLiquidityParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {StateLibrary} from "@uniswap/v4-core/src/libraries/StateLibrary.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";
import {FullMath} from "@uniswap/v4-core/src/libraries/FullMath.sol";
import {VRFV2PlusWrapperConsumerBase} from "@chainlink/src/v0.8/vrf/dev/VRFV2PlusWrapperConsumerBase.sol";
import {VRFV2PlusClient} from "@chainlink/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";

import {TeamTokenFactory} from "./TeamTokenFactory.sol";
import {TeamToken} from "./TeamToken.sol";
import {MatchHook} from "./MatchHook.sol";
import {PrizePot} from "./PrizePot.sol";
import {TeamLib} from "./libraries/TeamLib.sol";
import {BracketLib} from "./libraries/BracketLib.sol";

/// @title WorldCupGame
/// @notice Tournament-style elimination game. Forks the GlobalPVP NukeGame liquidity
///         mechanics (V4 staircase add/remove, anti-snipe + buyback flywheel) and
///         replaces the holder-vote loop with simulated football matches whose
///         outcomes are sampled from team strength via Chainlink VRF.
contract WorldCupGame is Ownable, IUnlockCallback, VRFV2PlusWrapperConsumerBase {
    using PoolIdLibrary for PoolKey;
    using CurrencyLibrary for Currency;
    using StateLibrary for IPoolManager;
    using TeamLib for string;

    // ========== Constants ==========

    uint24 public constant DYNAMIC_FEE_FLAG = 0x800000;
    int24 public constant TICK_SPACING = 60;
    uint256 public constant NUM_POSITIONS = 7;

    /// @notice Fixed tournament shape (FIFA 2026 format).
    uint8 public constant NUM_GROUPS = 12;
    uint8 public constant TEAMS_PER_GROUP = 4;
    uint8 public constant NUM_TEAMS = 48;          // 12 × 4
    uint8 public constant GROUP_MATCHES = 72;      // 12 groups × 6
    uint8 public constant R32_QUALIFIERS = 32;     // top 2 + 8 best 3rds

    /// @notice Knockout buyback split (sums to 10000). Higher winner share than
    ///         NukeGame because knockout matches have a definitive winner — the
    ///         loser's holders are wiped out so the surviving pools soak it up.
    uint16 public winnerBuybackBps = 5000; // 50%
    uint16 public spreadBuybackBps = 3000; // 30% — random alive team
    uint16 public randomBuybackBps = 1000; // 10% — another random alive team
    uint16 public treasuryBps      = 1000; // 10% — PrizePot RFV

    // ========== VRF ==========

    uint32 public constant VRF_CALLBACK_GAS_LIMIT_MAX = 2_400_000;
    uint32 public vrfCallbackGasLimit = VRF_CALLBACK_GAS_LIMIT_MAX;
    uint16 public vrfRequestConfirmations = 3;
    uint256 public constant VRF_TIMEOUT = 1 hours;

    struct PendingBatch {
        uint16[] matchIds;     // resolved deterministically from one VRF word
        uint64 createdAt;
    }

    mapping(uint256 => PendingBatch) internal pendingBatches;
    mapping(uint256 => uint256) public vrfRequestTimestamp;
    uint256 public activeVrfRequestId;
    bool public batchInProgress;

    // ========== Game State ==========

    enum Phase { PRE_GAME, GROUP, KNOCKOUT, FINISHED }
    enum Stage { GROUP, R32, R16, QF, SF, FINAL }

    struct Team {
        bytes3 code;
        uint16 strength;
        uint8 groupId;
        uint8 groupSlot;       // 0..3 within its group
        bool alive;
        bool registered;
    }

    struct Match {
        uint16 id;
        Stage stage;
        bytes3 teamA;
        bytes3 teamB;
        BracketLib.Outcome outcome;
        uint8 scoreA;
        uint8 scoreB;
        bool simulated;
        uint64 startedAt;
        uint64 resolvedAt;
    }

    struct GroupStanding {
        bytes3 code;
        uint8 points;
        uint8 played;
        int16 goalDiff;
        uint16 goalsFor;
    }

    TeamTokenFactory public factory;
    MatchHook public hook;
    IPoolManager public poolManager;
    PrizePot public prizePot;
    address public treasury;

    mapping(bytes3 => Team) public teams;
    mapping(bytes3 => PoolKey) public teamPools;
    bytes3[] public allTeams;
    bytes3[] public aliveTeams;

    mapping(uint16 => Match) public matches;
    uint16 public nextMatchId = 1;
    uint16 public lastScheduledMatchId;

    /// @notice 12 groups × 4 standings each (slot indices match Team.groupSlot).
    mapping(uint8 => GroupStanding[4]) internal _groupStandings;
    /// @notice Set to true after `finalizeGroupStage()` populates qualifiers.
    bool public groupStageFinalized;
    /// @notice Number of group-stage matches resolved so far (0..72).
    uint16 public groupMatchesResolved;

    /// @notice Number of matches per knockout stage (R32 → R16 → QF → SF → FINAL).
    uint8[5] internal _stageMatchCount = [16, 8, 4, 2, 1];
    /// @notice Number of matches resolved in the current knockout stage.
    uint8 public currentStageMatchesResolved;

    Phase public phase;
    Stage public currentStage;
    bool public gameStarted;
    bool public gameOver;
    bytes3 public champion;

    /// @notice Default duration of the match-lock window (per-match VRF could fall in this).
    uint256 public matchLockDuration = 30 minutes;

    // ========== Uniswap unlock callback ==========

    enum CallbackType { ADD_LIQUIDITY, REMOVE_LIQUIDITY, SWAP }

    struct CallbackData {
        CallbackType cbType;
        bytes data;
    }

    // ========== Events ==========

    event TeamRegistered(bytes3 indexed code, address token, PoolId poolId, uint8 groupId, uint16 strength);
    event GameStarted(uint64 startedAt);
    event MatchScheduled(uint16 indexed matchId, Stage indexed stage, bytes3 teamA, bytes3 teamB);
    event MatchStarted(uint16 indexed matchId, uint256 vrfRequestId, uint64 lockedUntil);
    event MatchResolved(
        uint16 indexed matchId,
        Stage indexed stage,
        bytes3 teamA,
        bytes3 teamB,
        BracketLib.Outcome outcome,
        uint8 scoreA,
        uint8 scoreB
    );
    event TeamEliminated(bytes3 indexed code, uint16 matchId, Stage stage);
    event BuybackExecuted(bytes3 indexed code, uint256 ethAmount);
    event GroupStageFinalized(bytes3[] qualifiers, bytes3[] eliminated);
    event StageScheduled(Stage indexed stage);
    event TournamentFinished(bytes3 indexed champion, address prizePot, uint256 potBalance);
    event ParameterUpdated(string name, uint256 value);
    event TreasuryTransferFailed(address treasury, uint256 amount);
    event BatchCancelled(uint256 requestId);

    // ========== Errors ==========

    error GameNotStarted();
    error GameAlreadyStarted();
    error GameIsOver();
    error AlreadyRegistered();
    error UnknownTeam();
    error InvalidGroup();
    error InvalidStrength();
    error TooManyTeams();
    error WrongPhase();
    error MatchUnknown();
    error MatchAlreadySimulated();
    error MatchNotReady();
    error BatchInProgress();
    error NoBatchInProgress();
    error VrfTimeoutNotReached();
    error UnknownVrfRequest();
    error VrfCallbackGasLimitTooHigh(uint32 provided, uint32 max);
    error VrfRequestConfirmationsOutOfRange(uint16 provided);
    error OnlyPoolManager();
    error InvalidBps();
    error GroupStageNotComplete();
    error GroupStageAlreadyFinalized();
    error EmptyBatch();

    // ========== Constructor ==========

    constructor(
        IPoolManager _poolManager,
        TeamTokenFactory _factory,
        MatchHook _hook,
        address _treasury,
        address _vrfWrapper
    ) Ownable(msg.sender) VRFV2PlusWrapperConsumerBase(_vrfWrapper) {
        poolManager = _poolManager;
        factory = _factory;
        hook = _hook;
        treasury = _treasury;
        prizePot = new PrizePot(address(this), msg.sender);
    }

    // ========== Owner Configuration ==========

    function setBuybackSplit(uint16 _winner, uint16 _spread, uint16 _random, uint16 _treasury) external onlyOwner {
        if (_winner + _spread + _random + _treasury != 10000) revert InvalidBps();
        winnerBuybackBps = _winner;
        spreadBuybackBps = _spread;
        randomBuybackBps = _random;
        treasuryBps = _treasury;
    }

    function setMatchLockDuration(uint256 _seconds) external onlyOwner {
        matchLockDuration = _seconds;
        emit ParameterUpdated("matchLockDuration", _seconds);
    }

    function setTreasury(address _treasury) external onlyOwner {
        treasury = _treasury;
    }

    function setVrfCallbackGasLimit(uint32 _gasLimit) external onlyOwner {
        if (_gasLimit > VRF_CALLBACK_GAS_LIMIT_MAX || _gasLimit < 300_000) {
            revert VrfCallbackGasLimitTooHigh(_gasLimit, VRF_CALLBACK_GAS_LIMIT_MAX);
        }
        vrfCallbackGasLimit = _gasLimit;
    }

    function setVrfRequestConfirmations(uint16 _confirmations) external onlyOwner {
        if (_confirmations < 3 || _confirmations > 200) {
            revert VrfRequestConfirmationsOutOfRange(_confirmations);
        }
        vrfRequestConfirmations = _confirmations;
    }

    /// @notice Update a team's strength rating. Locked once the game starts so
    ///         match outcomes can't be tilted retroactively.
    function setStrength(bytes3 code, uint16 strength) external onlyOwner {
        if (gameStarted) revert GameAlreadyStarted();
        if (strength == 0) revert InvalidStrength();
        Team storage t = teams[code];
        if (!t.registered) revert UnknownTeam();
        t.strength = strength;
    }

    // ========== Team Registration ==========

    /// @notice Register a single team. Deploys its ERC20, initializes the V4 pool
    ///         with staircase liquidity, and assigns it to a group slot.
    function registerTeam(
        string calldata name,
        string calldata symbol,
        string calldata teamCode,
        uint16 strength,
        uint8 groupId
    ) external onlyOwner {
        _registerTeam(name, symbol, teamCode, strength, groupId);
    }

    /// @notice Register many teams in one transaction. Each array must have equal length.
    function batchRegisterTeams(
        string[] calldata names,
        string[] calldata symbols,
        string[] calldata teamCodes,
        uint16[] calldata strengths,
        uint8[] calldata groupIds
    ) external onlyOwner {
        uint256 n = names.length;
        require(
            n == symbols.length && n == teamCodes.length && n == strengths.length && n == groupIds.length,
            "Length mismatch"
        );
        for (uint256 i = 0; i < n; i++) {
            _registerTeam(names[i], symbols[i], teamCodes[i], strengths[i], groupIds[i]);
        }
    }

    function _registerTeam(
        string calldata name,
        string calldata symbol,
        string calldata teamCode,
        uint16 strength,
        uint8 groupId
    ) internal {
        if (gameStarted) revert GameAlreadyStarted();
        if (strength == 0) revert InvalidStrength();
        if (groupId >= NUM_GROUPS) revert InvalidGroup();
        if (allTeams.length >= NUM_TEAMS) revert TooManyTeams();

        bytes3 code = TeamLib.toBytes3(teamCode);
        if (teams[code].registered) revert AlreadyRegistered();

        // Place into next free slot of the group (0..3).
        uint8 slot;
        bool placed;
        for (uint8 i = 0; i < TEAMS_PER_GROUP; i++) {
            if (_groupStandings[groupId][i].code == bytes3(0)) {
                slot = i;
                placed = true;
                break;
            }
        }
        require(placed, "Group full");
        _groupStandings[groupId][slot] = GroupStanding({
            code: code,
            points: 0,
            played: 0,
            goalDiff: 0,
            goalsFor: 0
        });

        // Deploy token + pool.
        address token = factory.deployTeam(name, symbol, teamCode, address(this));

        Currency ethCurrency = Currency.wrap(address(0));
        Currency tokenCurrency = Currency.wrap(token);

        PoolKey memory key;
        if (ethCurrency < tokenCurrency) {
            key = PoolKey({
                currency0: ethCurrency,
                currency1: tokenCurrency,
                fee: DYNAMIC_FEE_FLAG,
                tickSpacing: TICK_SPACING,
                hooks: IHooks(address(hook))
            });
        } else {
            key = PoolKey({
                currency0: tokenCurrency,
                currency1: ethCurrency,
                fee: DYNAMIC_FEE_FLAG,
                tickSpacing: TICK_SPACING,
                hooks: IHooks(address(hook))
            });
        }

        uint160 sqrtPriceX96 = 792281625142643375935439503360000;
        poolManager.initialize(key, sqrtPriceX96);
        hook.registerPoolTeam(key, code);

        teamPools[code] = key;
        teams[code] = Team({
            code: code,
            strength: strength,
            groupId: groupId,
            groupSlot: slot,
            alive: true,
            registered: true
        });
        allTeams.push(code);
        aliveTeams.push(code);

        IERC20(token).approve(address(poolManager), type(uint256).max);

        uint256 totalTokens = IERC20(token).balanceOf(address(this));
        _addStaircaseLiquidity(key, totalTokens);

        emit TeamRegistered(code, token, key.toId(), groupId, strength);
    }

    // ========== Game Flow ==========

    /// @notice Start the tournament. Requires all 48 teams registered and the
    ///         group-stage schedule already generated via `scheduleGroupStage()`.
    function startGame() external onlyOwner {
        if (gameStarted) revert GameAlreadyStarted();
        require(allTeams.length == NUM_TEAMS, "Need 48 teams");
        require(lastScheduledMatchId == GROUP_MATCHES, "Schedule first");

        gameStarted = true;
        phase = Phase.GROUP;
        currentStage = Stage.GROUP;
        hook.enableTrading();

        emit GameStarted(uint64(block.timestamp));
    }

    /// @notice Generate the 72 group-stage matches. Idempotent: must be called
    ///         exactly once after all 48 teams are registered, before `startGame()`.
    function scheduleGroupStage() external onlyOwner {
        require(allTeams.length == NUM_TEAMS, "Need 48 teams");
        require(lastScheduledMatchId == 0, "Already scheduled");

        uint8[2][6] memory rr = BracketLib.groupRoundRobin();
        for (uint8 g = 0; g < NUM_GROUPS; g++) {
            for (uint8 m = 0; m < 6; m++) {
                uint8 slotA = rr[m][0];
                uint8 slotB = rr[m][1];
                bytes3 codeA = _groupStandings[g][slotA].code;
                bytes3 codeB = _groupStandings[g][slotB].code;
                uint16 id = nextMatchId++;
                matches[id] = Match({
                    id: id,
                    stage: Stage.GROUP,
                    teamA: codeA,
                    teamB: codeB,
                    outcome: BracketLib.Outcome.PENDING,
                    scoreA: 0,
                    scoreB: 0,
                    simulated: false,
                    startedAt: 0,
                    resolvedAt: 0
                });
                emit MatchScheduled(id, Stage.GROUP, codeA, codeB);
            }
        }
        lastScheduledMatchId = GROUP_MATCHES;
    }

    /// @notice Kick off a batch of matches. All matches in `matchIds` must share
    ///         the same stage and be in the current stage. Locks both teams'
    ///         pools and requests one VRF word for the whole batch.
    function startMatchBatch(uint16[] calldata matchIds) external onlyOwner {
        if (!gameStarted) revert GameNotStarted();
        if (gameOver) revert GameIsOver();
        if (batchInProgress) revert BatchInProgress();
        if (matchIds.length == 0) revert EmptyBatch();

        uint64 lockUntil = uint64(block.timestamp + matchLockDuration);
        for (uint256 i = 0; i < matchIds.length; i++) {
            uint16 id = matchIds[i];
            Match storage m = matches[id];
            if (m.id == 0) revert MatchUnknown();
            if (m.simulated) revert MatchAlreadySimulated();
            if (m.stage != currentStage) revert WrongPhase();

            m.startedAt = uint64(block.timestamp);
            hook.lockMatchPair(teamPools[m.teamA], teamPools[m.teamB], lockUntil);
        }

        bytes memory extraArgs = VRFV2PlusClient._argsToBytes(
            VRFV2PlusClient.ExtraArgsV1({nativePayment: true})
        );
        (uint256 requestId,) = requestRandomnessPayInNative(
            vrfCallbackGasLimit,
            vrfRequestConfirmations,
            1,
            extraArgs
        );

        PendingBatch storage pb = pendingBatches[requestId];
        pb.createdAt = uint64(block.timestamp);
        // Copy matchIds into storage (calldata → storage)
        for (uint256 i = 0; i < matchIds.length; i++) {
            pb.matchIds.push(matchIds[i]);
            emit MatchStarted(matchIds[i], requestId, lockUntil);
        }
        vrfRequestTimestamp[requestId] = block.timestamp;
        activeVrfRequestId = requestId;
        batchInProgress = true;
    }

    /// @notice Chainlink VRF callback. Iterates the batched matches and resolves each
    ///         deterministically from `keccak256(seed, matchId)`.
    function fulfillRandomWords(uint256 requestId, uint256[] memory randomWords) internal override {
        PendingBatch storage pb = pendingBatches[requestId];
        if (pb.matchIds.length == 0) revert UnknownVrfRequest();
        _resolveBatch(requestId, randomWords[0]);
    }

    /// @notice Owner fallback if Chainlink VRF never fires. Resolves the active
    ///         batch using `block.prevrandao` so the tournament can progress.
    function cancelPendingBatch() external onlyOwner {
        if (!batchInProgress) revert NoBatchInProgress();
        if (block.timestamp <= vrfRequestTimestamp[activeVrfRequestId] + VRF_TIMEOUT) {
            revert VrfTimeoutNotReached();
        }
        uint256 requestId = activeVrfRequestId;
        _resolveBatch(requestId, block.prevrandao);
        emit BatchCancelled(requestId);
    }

    function _resolveBatch(uint256 requestId, uint256 seed) internal {
        PendingBatch storage pb = pendingBatches[requestId];
        uint256 n = pb.matchIds.length;
        for (uint256 i = 0; i < n; i++) {
            uint16 matchId = pb.matchIds[i];
            uint256 derived = uint256(keccak256(abi.encode(seed, matchId)));
            _resolveMatch(matchId, derived);
        }

        delete pendingBatches[requestId];
        delete vrfRequestTimestamp[requestId];
        activeVrfRequestId = 0;
        batchInProgress = false;

        // Auto-advance once a stage completes.
        if (currentStage != Stage.GROUP) {
            uint8 stageIdx = uint8(currentStage) - 1; // R32..FINAL → 0..4
            if (currentStageMatchesResolved == _stageMatchCount[stageIdx]) {
                _advanceStage();
            }
        }
    }

    function _resolveMatch(uint16 matchId, uint256 seed) internal {
        Match storage m = matches[matchId];
        bool allowDraw = (m.stage == Stage.GROUP);
        Team storage tA = teams[m.teamA];
        Team storage tB = teams[m.teamB];

        (BracketLib.Outcome outcome, uint8 scoreA, uint8 scoreB) =
            BracketLib.sampleOutcome(tA.strength, tB.strength, seed, allowDraw);

        m.outcome = outcome;
        m.scoreA = scoreA;
        m.scoreB = scoreB;
        m.simulated = true;
        m.resolvedAt = uint64(block.timestamp);

        // Clear locks early so trading resumes immediately.
        hook.clearMatchLockPair(teamPools[m.teamA], teamPools[m.teamB]);

        emit MatchResolved(matchId, m.stage, m.teamA, m.teamB, outcome, scoreA, scoreB);

        if (m.stage == Stage.GROUP) {
            _applyGroupResult(m.teamA, m.teamB, scoreA, scoreB, outcome);
            groupMatchesResolved++;
        } else {
            bytes3 loser = outcome == BracketLib.Outcome.WIN_A ? m.teamB : m.teamA;
            bytes3 winner = outcome == BracketLib.Outcome.WIN_A ? m.teamA : m.teamB;
            _eliminateAndBuyback(loser, winner, matchId, seed);
            currentStageMatchesResolved++;
        }
    }

    function _applyGroupResult(
        bytes3 codeA,
        bytes3 codeB,
        uint8 scoreA,
        uint8 scoreB,
        BracketLib.Outcome outcome
    ) internal {
        Team storage tA = teams[codeA];
        Team storage tB = teams[codeB];
        GroupStanding storage sA = _groupStandings[tA.groupId][tA.groupSlot];
        GroupStanding storage sB = _groupStandings[tB.groupId][tB.groupSlot];

        sA.played += 1;
        sB.played += 1;
        sA.goalsFor += scoreA;
        sB.goalsFor += scoreB;
        sA.goalDiff += int16(uint16(scoreA)) - int16(uint16(scoreB));
        sB.goalDiff += int16(uint16(scoreB)) - int16(uint16(scoreA));

        if (outcome == BracketLib.Outcome.WIN_A) {
            sA.points += 3;
        } else if (outcome == BracketLib.Outcome.WIN_B) {
            sB.points += 3;
        } else {
            sA.points += 1;
            sB.points += 1;
        }
    }

    /// @notice Remove a knockout loser's liquidity and run the buyback flywheel
    ///         on three surviving teams + treasury.
    function _eliminateAndBuyback(bytes3 loser, bytes3 winner, uint16 matchId, uint256 seed) internal {
        Team storage tLoser = teams[loser];
        if (!tLoser.alive) return; // safety

        tLoser.alive = false;
        _removeFromAlive(loser);

        address loserToken = factory.getToken(loser);
        TeamToken(loserToken).setEliminated();

        emit TeamEliminated(loser, matchId, matches[matchId].stage);

        PoolKey memory loserKey = teamPools[loser];
        uint256 balanceBefore = address(this).balance;
        _removeLiquidity(loserKey);
        uint256 ethReceived = address(this).balance - balanceBefore;

        if (ethReceived == 0 || aliveTeams.length == 0) return;

        uint256 spreadSeed = uint256(keccak256(abi.encode(seed, uint256(101))));
        uint256 randomSeed = uint256(keccak256(abi.encode(seed, uint256(202))));

        // Pick spread target distinct from winner if possible.
        bytes3 spreadCode;
        {
            uint256 idx = spreadSeed % aliveTeams.length;
            spreadCode = aliveTeams[idx];
            if (spreadCode == winner && aliveTeams.length > 1) {
                idx = (idx + 1) % aliveTeams.length;
                spreadCode = aliveTeams[idx];
            }
        }

        // Pick random target distinct from winner AND spread when possible.
        bytes3 randomCode;
        {
            uint256 idx = randomSeed % aliveTeams.length;
            randomCode = aliveTeams[idx];
            if (aliveTeams.length >= 3) {
                while (randomCode == winner || randomCode == spreadCode) {
                    idx = (idx + 1) % aliveTeams.length;
                    randomCode = aliveTeams[idx];
                }
            } else if (aliveTeams.length == 2 && randomCode == winner) {
                idx = (idx + 1) % aliveTeams.length;
                randomCode = aliveTeams[idx];
            }
        }

        uint256 winnerAmount = (ethReceived * winnerBuybackBps) / 10000;
        if (winnerAmount > 0) {
            PoolKey memory wk = teamPools[winner];
            hook.activateAntiSnipe(wk);
            _executeSwap(wk, winnerAmount);
            emit BuybackExecuted(winner, winnerAmount);
        }

        uint256 spreadAmount = (ethReceived * spreadBuybackBps) / 10000;
        if (spreadAmount > 0) {
            PoolKey memory sk = teamPools[spreadCode];
            hook.activateAntiSnipe(sk);
            _executeSwap(sk, spreadAmount);
            emit BuybackExecuted(spreadCode, spreadAmount);
        }

        uint256 randomAmount = (ethReceived * randomBuybackBps) / 10000;
        if (randomAmount > 0) {
            PoolKey memory rk = teamPools[randomCode];
            hook.activateAntiSnipe(rk);
            _executeSwap(rk, randomAmount);
            emit BuybackExecuted(randomCode, randomAmount);
        }

        uint256 treasuryAmount = ethReceived - winnerAmount - spreadAmount - randomAmount;
        if (treasuryAmount > 0) {
            (bool success,) = treasury.call{value: treasuryAmount}("");
            if (!success) {
                emit TreasuryTransferFailed(treasury, treasuryAmount);
            }
        }
    }

    // ========== Group → Knockout transition ==========

    /// @notice After all 72 group matches resolve, sort the standings, identify
    ///         32 qualifiers (12 winners + 12 runners-up + 8 best 3rd-placed),
    ///         eliminate the rest, send their pool ETH straight to the PrizePot,
    ///         and seed the 16 R32 matches.
    function finalizeGroupStage() external onlyOwner {
        if (phase != Phase.GROUP) revert WrongPhase();
        if (groupMatchesResolved != GROUP_MATCHES) revert GroupStageNotComplete();
        if (groupStageFinalized) revert GroupStageAlreadyFinalized();

        // Sort each group into rank order.
        bytes3[4][12] memory ranked;
        bytes3[12] memory winners;
        bytes3[12] memory runnersUp;

        // Collect 3rd-placed teams to pick the best 8.
        GroupStanding[12] memory thirds;

        for (uint8 g = 0; g < NUM_GROUPS; g++) {
            GroupStanding[4] memory group;
            for (uint8 i = 0; i < TEAMS_PER_GROUP; i++) {
                group[i] = _groupStandings[g][i];
            }
            _sortGroupDesc(group);
            ranked[g][0] = group[0].code;
            ranked[g][1] = group[1].code;
            ranked[g][2] = group[2].code;
            ranked[g][3] = group[3].code;
            winners[g] = group[0].code;
            runnersUp[g] = group[1].code;
            thirds[g] = group[2];
        }

        // Pick the 8 best 3rd-placed teams across all 12 groups (full sort, 12 items).
        uint8[12] memory thirdOrder = _orderIndicesByStanding(thirds);
        bool[12] memory thirdQualifies;
        for (uint8 i = 0; i < 8; i++) thirdQualifies[thirdOrder[i]] = true;

        // Eliminate 16 non-qualifiers: every 4th-placed team + the 4 worst 3rds.
        bytes3[] memory eliminated = new bytes3[](16);
        uint256 elimIdx;
        for (uint8 g = 0; g < NUM_GROUPS; g++) {
            // 4th placed always eliminated.
            eliminated[elimIdx++] = ranked[g][3];
            if (!thirdQualifies[g]) {
                eliminated[elimIdx++] = ranked[g][2];
            }
        }

        // Process eliminations: liquidity → PrizePot (no buybacks).
        for (uint256 i = 0; i < eliminated.length; i++) {
            bytes3 code = eliminated[i];
            Team storage t = teams[code];
            if (!t.alive) continue;
            t.alive = false;
            _removeFromAlive(code);
            address tok = factory.getToken(code);
            TeamToken(tok).setEliminated();

            PoolKey memory key = teamPools[code];
            uint256 balanceBefore = address(this).balance;
            _removeLiquidity(key);
            uint256 reclaimed = address(this).balance - balanceBefore;
            if (reclaimed > 0) {
                (bool ok,) = payable(address(prizePot)).call{value: reclaimed}("");
                if (!ok) emit TreasuryTransferFailed(address(prizePot), reclaimed);
            }
            emit TeamEliminated(code, 0, Stage.GROUP);
        }

        // Build the 32-team qualifier ordering and emit.
        bytes3[] memory qualifiers = new bytes3[](R32_QUALIFIERS);
        // First 24: winners (groupId order) then runners-up.
        for (uint8 g = 0; g < NUM_GROUPS; g++) qualifiers[g] = winners[g];
        for (uint8 g = 0; g < NUM_GROUPS; g++) qualifiers[12 + g] = runnersUp[g];
        // Next 8: best 3rds in rank order.
        for (uint8 i = 0; i < 8; i++) {
            qualifiers[24 + i] = thirds[thirdOrder[i]].code;
        }

        // Schedule R32 matches: slot i plays slot (31 - i) for the 16 pairings.
        for (uint8 i = 0; i < 16; i++) {
            bytes3 a = qualifiers[i];
            bytes3 b = qualifiers[31 - i];
            uint16 id = nextMatchId++;
            matches[id] = Match({
                id: id,
                stage: Stage.R32,
                teamA: a,
                teamB: b,
                outcome: BracketLib.Outcome.PENDING,
                scoreA: 0,
                scoreB: 0,
                simulated: false,
                startedAt: 0,
                resolvedAt: 0
            });
            emit MatchScheduled(id, Stage.R32, a, b);
        }
        lastScheduledMatchId = nextMatchId - 1;

        phase = Phase.KNOCKOUT;
        currentStage = Stage.R32;
        currentStageMatchesResolved = 0;
        groupStageFinalized = true;

        emit GroupStageFinalized(qualifiers, eliminated);
        emit StageScheduled(Stage.R32);
    }

    /// @dev Sort a group of 4 standings in descending rank order in-place.
    function _sortGroupDesc(GroupStanding[4] memory g) internal pure {
        // Simple bubble for n=4.
        for (uint8 i = 0; i < 3; i++) {
            for (uint8 j = 0; j < 3 - i; j++) {
                if (!BracketLib.rankHigher(
                    g[j].points, g[j].goalDiff, g[j].goalsFor,
                    g[j + 1].points, g[j + 1].goalDiff, g[j + 1].goalsFor
                )) {
                    GroupStanding memory tmp = g[j];
                    g[j] = g[j + 1];
                    g[j + 1] = tmp;
                }
            }
        }
    }

    /// @dev Return the indices 0..11 sorted by standing (highest first).
    function _orderIndicesByStanding(GroupStanding[12] memory list)
        internal
        pure
        returns (uint8[12] memory order)
    {
        for (uint8 i = 0; i < 12; i++) order[i] = i;
        for (uint8 i = 0; i < 11; i++) {
            for (uint8 j = 0; j < 11 - i; j++) {
                GroupStanding memory a = list[order[j]];
                GroupStanding memory b = list[order[j + 1]];
                if (!BracketLib.rankHigher(
                    a.points, a.goalDiff, a.goalsFor,
                    b.points, b.goalDiff, b.goalsFor
                )) {
                    uint8 tmp = order[j];
                    order[j] = order[j + 1];
                    order[j + 1] = tmp;
                }
            }
        }
    }

    /// @dev Build the next knockout stage from the matches already resolved in
    ///      the current stage. Pairs winner[i] vs winner[N - 1 - i] following the
    ///      same mirror layout used for R32.
    function _advanceStage() internal {
        Stage next = _nextStage(currentStage);
        uint8 winners = _stageMatchCount[uint8(currentStage) - 1];

        if (next == Stage.FINAL && winners == 1) {
            // Final already resolved — declare champion.
            // Find the only alive team.
            require(aliveTeams.length == 1, "Bracket inconsistency");
            champion = aliveTeams[0];
            gameOver = true;
            phase = Phase.FINISHED;
            address winningToken = factory.getToken(champion);
            prizePot.finalize(winningToken);
            emit TournamentFinished(champion, address(prizePot), address(prizePot).balance);
            return;
        }

        // Walk the most recent `winners` matches in id order; collect the winners.
        bytes3[] memory advancing = new bytes3[](winners);
        uint16 firstId = uint16(lastScheduledMatchId - winners + 1);
        for (uint8 i = 0; i < winners; i++) {
            Match storage m = matches[firstId + i];
            advancing[i] = m.outcome == BracketLib.Outcome.WIN_A ? m.teamA : m.teamB;
        }

        // Schedule next stage: mirror pair (i, n-1-i).
        uint8 nextCount = _stageMatchCount[uint8(next) - 1];
        for (uint8 i = 0; i < nextCount; i++) {
            bytes3 a = advancing[i];
            bytes3 b = advancing[winners - 1 - i];
            uint16 id = nextMatchId++;
            matches[id] = Match({
                id: id,
                stage: next,
                teamA: a,
                teamB: b,
                outcome: BracketLib.Outcome.PENDING,
                scoreA: 0,
                scoreB: 0,
                simulated: false,
                startedAt: 0,
                resolvedAt: 0
            });
            emit MatchScheduled(id, next, a, b);
        }
        lastScheduledMatchId = nextMatchId - 1;
        currentStage = next;
        currentStageMatchesResolved = 0;
        emit StageScheduled(next);
    }

    function _nextStage(Stage s) internal pure returns (Stage) {
        if (s == Stage.R32) return Stage.R16;
        if (s == Stage.R16) return Stage.QF;
        if (s == Stage.QF) return Stage.SF;
        if (s == Stage.SF) return Stage.FINAL;
        return Stage.FINAL; // FINAL itself
    }

    // ========== Views ==========

    function getAliveTeams() external view returns (bytes3[] memory) {
        return aliveTeams;
    }

    function getAllTeams() external view returns (bytes3[] memory) {
        return allTeams;
    }

    function getGroupStanding(uint8 groupId, uint8 slot) external view returns (GroupStanding memory) {
        return _groupStandings[groupId][slot];
    }

    function getPendingMatchIds(uint256 requestId) external view returns (uint16[] memory) {
        return pendingBatches[requestId].matchIds;
    }

    function getMarketCap(bytes3 code) public view returns (uint256) {
        if (!teams[code].alive) return 0;
        PoolKey memory key = teamPools[code];
        (uint160 sqrtPriceX96,,,) = poolManager.getSlot0(key.toId());
        if (sqrtPriceX96 == 0) return 0;
        uint256 priceX192 = FullMath.mulDiv(uint256(sqrtPriceX96), uint256(sqrtPriceX96), 1);
        return FullMath.mulDiv(1_000_000_000e18, uint256(1) << 192, priceX192);
    }

    function getTokenPriceInETH(bytes3 code) public view returns (uint256) {
        if (!teams[code].alive) return 0;
        PoolKey memory key = teamPools[code];
        (uint160 sqrtPriceX96,,,) = poolManager.getSlot0(key.toId());
        if (sqrtPriceX96 == 0) return 0;
        uint256 priceX192 = FullMath.mulDiv(uint256(sqrtPriceX96), uint256(sqrtPriceX96), 1);
        return FullMath.mulDiv(1e18, uint256(1) << 192, priceX192);
    }

    // ========== Unlock Callback (identical to NukeGame) ==========

    function unlockCallback(bytes calldata data) external returns (bytes memory) {
        if (msg.sender != address(poolManager)) revert OnlyPoolManager();
        CallbackData memory cbd = abi.decode(data, (CallbackData));
        if (cbd.cbType == CallbackType.ADD_LIQUIDITY) return _handleAddLiquidity(cbd.data);
        if (cbd.cbType == CallbackType.REMOVE_LIQUIDITY) return _handleRemoveLiquidity(cbd.data);
        if (cbd.cbType == CallbackType.SWAP) return _handleSwap(cbd.data);
        return "";
    }

    function _handleAddLiquidity(bytes memory data) internal returns (bytes memory) {
        (PoolKey memory key, ModifyLiquidityParams memory params) =
            abi.decode(data, (PoolKey, ModifyLiquidityParams));
        (BalanceDelta delta,) = poolManager.modifyLiquidity(key, params, "");
        _settleDeltas(key, delta);
        return abi.encode(delta);
    }

    function _handleRemoveLiquidity(bytes memory data) internal returns (bytes memory) {
        (PoolKey memory key, ModifyLiquidityParams memory params) =
            abi.decode(data, (PoolKey, ModifyLiquidityParams));
        (BalanceDelta delta,) = poolManager.modifyLiquidity(key, params, "");
        _takeDeltas(key, delta);
        return abi.encode(delta);
    }

    function _handleSwap(bytes memory data) internal returns (bytes memory) {
        (PoolKey memory key, SwapParams memory params) =
            abi.decode(data, (PoolKey, SwapParams));
        BalanceDelta delta = poolManager.swap(key, params, "");
        _settleSwapDeltas(key, params, delta);
        return abi.encode(delta);
    }

    function _settleDeltas(PoolKey memory key, BalanceDelta delta) internal {
        _settleCurrency(key.currency0, delta.amount0());
        _settleCurrency(key.currency1, delta.amount1());
    }

    function _takeDeltas(PoolKey memory key, BalanceDelta delta) internal {
        _takeCurrency(key.currency0, delta.amount0());
        _takeCurrency(key.currency1, delta.amount1());
    }

    function _settleSwapDeltas(PoolKey memory key, SwapParams memory params, BalanceDelta delta) internal {
        if (params.zeroForOne) {
            _settleCurrency(key.currency0, delta.amount0());
            _takeCurrency(key.currency1, delta.amount1());
        } else {
            _settleCurrency(key.currency1, delta.amount1());
            _takeCurrency(key.currency0, delta.amount0());
        }
    }

    function _settleCurrency(Currency currency, int128 amount) internal {
        if (amount >= 0) {
            if (amount > 0) poolManager.take(currency, address(this), uint128(amount));
        } else {
            uint256 amountToSettle = uint256(uint128(-amount));
            if (currency.isAddressZero()) {
                poolManager.settle{value: amountToSettle}();
            } else {
                poolManager.sync(currency);
                IERC20(Currency.unwrap(currency)).transfer(address(poolManager), amountToSettle);
                poolManager.settle();
            }
        }
    }

    function _takeCurrency(Currency currency, int128 amount) internal {
        if (amount > 0) {
            poolManager.take(currency, address(this), uint128(amount));
        } else if (amount < 0) {
            uint256 amountToSettle = uint256(uint128(-amount));
            if (currency.isAddressZero()) {
                poolManager.settle{value: amountToSettle}();
            } else {
                poolManager.sync(currency);
                IERC20(Currency.unwrap(currency)).transfer(address(poolManager), amountToSettle);
                poolManager.settle();
            }
        }
    }

    // ========== Liquidity helpers (identical to NukeGame) ==========

    function _getStaircaseTicks() internal pure returns (
        int24[7] memory lowers,
        int24[7] memory uppers,
        uint16[7] memory bps
    ) {
        lowers = [int24(-887220), int24(-300000), int24(0),       int24(100020), int24(144000), int24(168000), int24(180000)];
        uppers = [int24(-300000), int24(0),       int24(100020),  int24(144000), int24(168000), int24(180000), int24(184200)];
        bps =    [uint16(3500),   uint16(2300),   uint16(1700),  uint16(1100),  uint16(700),   uint16(400),   uint16(300)];
    }

    function _addStaircaseLiquidity(PoolKey memory key, uint256 totalTokens) internal {
        (int24[7] memory lowers, int24[7] memory uppers, uint16[7] memory bps) = _getStaircaseTicks();
        for (uint256 i = 0; i < NUM_POSITIONS; i++) {
            uint256 positionTokens = (totalTokens * bps[i]) / 10000;
            if (positionTokens == 0) continue;
            uint160 sqrtRatioLower = TickMath.getSqrtPriceAtTick(lowers[i]);
            uint160 sqrtRatioUpper = TickMath.getSqrtPriceAtTick(uppers[i]);
            uint128 liquidity = uint128(
                FullMath.mulDiv(positionTokens, uint256(1) << 96, uint256(sqrtRatioUpper - sqrtRatioLower))
            );
            if (liquidity == 0) continue;

            ModifyLiquidityParams memory params = ModifyLiquidityParams({
                tickLower: lowers[i],
                tickUpper: uppers[i],
                liquidityDelta: int256(uint256(liquidity)),
                salt: bytes32(uint256(i))
            });
            bytes memory callbackData = abi.encode(CallbackData({
                cbType: CallbackType.ADD_LIQUIDITY,
                data: abi.encode(key, params)
            }));
            poolManager.unlock(callbackData);
        }
    }

    function _removeLiquidity(PoolKey memory key) internal {
        (int24[7] memory lowers, int24[7] memory uppers,) = _getStaircaseTicks();
        for (uint256 i = 0; i < NUM_POSITIONS; i++) {
            bytes32 positionId = keccak256(
                abi.encodePacked(address(this), lowers[i], uppers[i], bytes32(uint256(i)))
            );
            uint128 posLiquidity = poolManager.getPositionLiquidity(key.toId(), positionId);
            if (posLiquidity == 0) continue;

            ModifyLiquidityParams memory params = ModifyLiquidityParams({
                tickLower: lowers[i],
                tickUpper: uppers[i],
                liquidityDelta: -int256(uint256(posLiquidity)),
                salt: bytes32(uint256(i))
            });
            bytes memory callbackData = abi.encode(CallbackData({
                cbType: CallbackType.REMOVE_LIQUIDITY,
                data: abi.encode(key, params)
            }));
            poolManager.unlock(callbackData);
        }
    }

    function _executeSwap(PoolKey memory key, uint256 ethAmount) internal {
        bool zeroForOne = Currency.unwrap(key.currency0) == address(0);
        SwapParams memory params = SwapParams({
            zeroForOne: zeroForOne,
            amountSpecified: -int256(ethAmount),
            sqrtPriceLimitX96: zeroForOne
                ? TickMath.MIN_SQRT_PRICE + 1
                : TickMath.MAX_SQRT_PRICE - 1
        });
        bytes memory callbackData = abi.encode(CallbackData({
            cbType: CallbackType.SWAP,
            data: abi.encode(key, params)
        }));
        poolManager.unlock(callbackData);
    }

    function _removeFromAlive(bytes3 code) internal {
        uint256 len = aliveTeams.length;
        for (uint256 i = 0; i < len; i++) {
            if (aliveTeams[i] == code) {
                aliveTeams[i] = aliveTeams[len - 1];
                aliveTeams.pop();
                return;
            }
        }
    }

    receive() external payable {}
}
