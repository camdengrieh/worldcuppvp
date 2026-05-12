import { onchainTable, onchainEnum, index, primaryKey } from "ponder";

// ── Enums ──

export const activityType = onchainEnum("activity_type", [
  "BUY",
  "SELL",
  "GAME_STARTED",
  "TEAM_REGISTERED",
  "MATCH_SCHEDULED",
  "MATCH_STARTED",
  "MATCH_RESOLVED",
  "TEAM_ELIMINATED",
  "BUYBACK_EXECUTED",
  "ANTI_SNIPE",
  "GROUP_STAGE_FINALIZED",
  "STAGE_SCHEDULED",
  "TOURNAMENT_FINISHED",
  "PM_MARKET_CREATED",
  "PM_BET_PLACED",
  "PM_MARKET_RESOLVED",
  "PM_CLAIMED",
  "PM_REFUNDED",
]);

export const matchStage = onchainEnum("match_stage", [
  "GROUP",
  "R32",
  "R16",
  "QF",
  "SF",
  "FINAL",
]);

export const matchOutcome = onchainEnum("match_outcome", [
  "PENDING",
  "WIN_A",
  "WIN_B",
  "DRAW",
]);

export const xpCategory = onchainEnum("xp_category", ["TRADE", "PREDICTION"]);

// ── Activity feed ──

export const activity = onchainTable(
  "activity",
  (t) => ({
    id: t.text().primaryKey(),
    chainId: t.integer().notNull(),
    type: activityType("type").notNull(),
    timestamp: t.integer().notNull(),
    blockNumber: t.bigint().notNull(),
    txHash: t.hex().notNull(),
    actor: t.hex(),
    teamCode: t.hex(),
    ethAmount: t.bigint(),
    tokenAmount: t.bigint(),
    matchId: t.integer(),
    stage: t.text(),
    outcome: t.text(),
    scoreA: t.integer(),
    scoreB: t.integer(),
    tokenAddress: t.hex(),
    poolId: t.hex(),
  }),
  (table) => ({
    chainIdx: index().on(table.chainId),
    timestampIdx: index().on(table.timestamp),
    typeIdx: index().on(table.type),
    actorIdx: index().on(table.actor),
    teamIdx: index().on(table.teamCode),
  }),
);

// ── Teams ──

export const teamToken = onchainTable(
  "team_token",
  (t) => ({
    chainId: t.integer().notNull(),
    code: t.hex().notNull(),       // bytes3
    name: t.text().notNull(),
    symbol: t.text().notNull(),
    address: t.hex().notNull(),
    strength: t.integer().notNull(),
    groupId: t.integer().notNull(),
    alive: t.boolean().notNull().default(true),
    poolId: t.hex(),
  }),
  (table) => ({
    pk: primaryKey({ columns: [table.chainId, table.code] }),
    groupIdx: index().on(table.chainId, table.groupId),
  }),
);

// ── Matches ──

export const match = onchainTable(
  "match",
  (t) => ({
    chainId: t.integer().notNull(),
    id: t.integer().notNull(),     // matchId (uint16 on chain)
    stage: matchStage("stage").notNull(),
    teamA: t.hex().notNull(),
    teamB: t.hex().notNull(),
    outcome: matchOutcome("outcome").notNull().default("PENDING"),
    scoreA: t.integer().notNull().default(0),
    scoreB: t.integer().notNull().default(0),
    simulated: t.boolean().notNull().default(false),
    vrfRequestId: t.bigint(),
    lockedUntil: t.bigint(),
    startedAt: t.bigint(),
    resolvedAt: t.bigint(),
    scheduledAt: t.bigint().notNull(),
  }),
  (table) => ({
    pk: primaryKey({ columns: [table.chainId, table.id] }),
    stageIdx: index().on(table.chainId, table.stage),
    teamAIdx: index().on(table.chainId, table.teamA),
    teamBIdx: index().on(table.chainId, table.teamB),
  }),
);

// ── Group standings (snapshot per-team) ──

export const groupStanding = onchainTable(
  "group_standing",
  (t) => ({
    chainId: t.integer().notNull(),
    groupId: t.integer().notNull(),
    code: t.hex().notNull(),
    played: t.integer().notNull().default(0),
    points: t.integer().notNull().default(0),
    won: t.integer().notNull().default(0),
    drawn: t.integer().notNull().default(0),
    lost: t.integer().notNull().default(0),
    goalsFor: t.integer().notNull().default(0),
    goalsAgainst: t.integer().notNull().default(0),
    goalDiff: t.integer().notNull().default(0),
  }),
  (table) => ({
    pk: primaryKey({ columns: [table.chainId, table.code] }),
    groupIdx: index().on(table.chainId, table.groupId),
  }),
);

// ── Trades & balances ──

export const tokenTrade = onchainTable(
  "token_trade",
  (t) => ({
    id: t.text().primaryKey(),         // {chainId}-{blockNumber}-{logIndex}
    chainId: t.integer().notNull(),
    timestamp: t.integer().notNull(),
    blockNumber: t.bigint().notNull(),
    txHash: t.hex().notNull(),
    trader: t.hex().notNull(),
    teamCode: t.hex().notNull(),
    tokenAddress: t.hex().notNull(),
    isBuy: t.boolean().notNull(),
    ethAmount: t.bigint().notNull(),
    tokenAmount: t.bigint().notNull(),
    poolId: t.hex(),
  }),
  (table) => ({
    chainIdx: index().on(table.chainId),
    timestampIdx: index().on(table.timestamp),
    traderIdx: index().on(table.trader),
    teamIdx: index().on(table.teamCode),
  }),
);

export const holderBalance = onchainTable(
  "holder_balance",
  (t) => ({
    chainId: t.integer().notNull(),
    holder: t.hex().notNull(),
    tokenAddress: t.hex().notNull(),
    teamCode: t.hex().notNull(),
    balance: t.bigint().notNull().default(0n),
  }),
  (table) => ({
    pk: primaryKey({ columns: [table.chainId, table.holder, table.tokenAddress] }),
    teamIdx: index().on(table.chainId, table.teamCode),
  }),
);

// ── Prediction markets ──

export const predictionMarket = onchainTable(
  "prediction_market",
  (t) => ({
    chainId: t.integer().notNull(),
    marketId: t.bigint().notNull(),
    kind: t.integer().notNull(),       // 0=MATCH_RESULT, 1=GROUP_WINNER, 2=WINNER
    refId: t.bigint().notNull(),
    resolved: t.boolean().notNull().default(false),
    cancelled: t.boolean().notNull().default(false),
    totalPool: t.bigint().notNull().default(0n),
    winningPoolGross: t.bigint(),
    distributablePot: t.bigint(),
    feeToPrizePot: t.bigint(),
    createdAt: t.bigint().notNull(),
    resolvedAt: t.bigint(),
  }),
  (table) => ({
    pk: primaryKey({ columns: [table.chainId, table.marketId] }),
    kindIdx: index().on(table.chainId, table.kind),
  }),
);

export const predictionBet = onchainTable(
  "prediction_bet",
  (t) => ({
    id: t.text().primaryKey(),
    chainId: t.integer().notNull(),
    marketId: t.bigint().notNull(),
    bettor: t.hex().notNull(),
    outcome: t.hex().notNull(),
    amount: t.bigint().notNull(),
    timestamp: t.integer().notNull(),
    txHash: t.hex().notNull(),
  }),
  (table) => ({
    marketIdx: index().on(table.chainId, table.marketId),
    bettorIdx: index().on(table.chainId, table.bettor),
  }),
);

export const predictionOutcome = onchainTable(
  "prediction_outcome",
  (t) => ({
    chainId: t.integer().notNull(),
    marketId: t.bigint().notNull(),
    outcome: t.hex().notNull(),
    pool: t.bigint().notNull().default(0n),
    isWinning: t.boolean().notNull().default(false),
  }),
  (table) => ({
    pk: primaryKey({ columns: [table.chainId, table.marketId, table.outcome] }),
  }),
);

// ── XP ──

export const playerXp = onchainTable(
  "player_xp",
  (t) => ({
    chainId: t.integer().notNull(),
    player: t.hex().notNull(),
    totalXp: t.bigint().notNull().default(0n),
    tradeXp: t.bigint().notNull().default(0n),
    predictionXp: t.bigint().notNull().default(0n),
  }),
  (table) => ({
    pk: primaryKey({ columns: [table.chainId, table.player] }),
  }),
);

export const xpEvent = onchainTable(
  "xp_event",
  (t) => ({
    id: t.text().primaryKey(),
    chainId: t.integer().notNull(),
    player: t.hex().notNull(),
    category: xpCategory("category").notNull(),
    xpAwarded: t.bigint().notNull(),
    timestamp: t.integer().notNull(),
    txHash: t.hex().notNull(),
  }),
  (table) => ({
    playerIdx: index().on(table.chainId, table.player),
  }),
);
