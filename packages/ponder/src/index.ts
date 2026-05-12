import { ponder } from "ponder:registry";
import {
  activity,
  teamToken,
  match,
  groupStanding,
  tokenTrade,
  holderBalance,
  predictionMarket,
  predictionBet,
  predictionOutcome,
} from "../ponder.schema";
import { awardXp, ethToXp } from "./xp";

const ZERO_ADDRESS = "0x0000000000000000000000000000000000000000";

function eventId(chainId: number, event: { id: string }) {
  return `${chainId}-${event.id}`;
}

// Protocol swap initiators (the game contract itself does buybacks) — we
// filter these out of user trade counts. Configured via env so they can be
// updated without a redeploy.
const PROTOCOL_SWAPPERS_BY_CHAIN: Record<number, string[]> = {
  84532: [process.env.SEPOLIA_GAME_ADDRESS ?? "", process.env.SEPOLIA_ROUTER_ADDRESS ?? ""],
  8453: [process.env.MAINNET_GAME_ADDRESS ?? "", process.env.MAINNET_ROUTER_ADDRESS ?? ""],
};
const PROTOCOL_SWAPPER_SETS: Record<number, Set<string>> = Object.fromEntries(
  Object.entries(PROTOCOL_SWAPPERS_BY_CHAIN).map(([chainId, addrs]) => [
    chainId,
    new Set(addrs.filter(Boolean).map((a) => a.toLowerCase())),
  ]),
);
function isProtocolSwap(chainId: number, sender: string): boolean {
  return PROTOCOL_SWAPPER_SETS[chainId]?.has(sender.toLowerCase()) ?? false;
}

const STAGE_NAMES = ["GROUP", "R32", "R16", "QF", "SF", "FINAL"] as const;
const OUTCOME_NAMES = ["PENDING", "WIN_A", "WIN_B", "DRAW"] as const;

// ═══════════════════════════════════════════
// WorldCupGame lifecycle
// ═══════════════════════════════════════════

ponder.on("WorldCupGame:TeamRegistered", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;

  await db
    .insert(teamToken)
    .values({
      chainId,
      code: event.args.code,
      name: "",
      symbol: "",
      address: event.args.token,
      strength: Number(event.args.strength),
      groupId: Number(event.args.groupId),
      alive: true,
      poolId: event.args.poolId,
    })
    .onConflictDoUpdate(() => ({
      address: event.args.token,
      strength: Number(event.args.strength),
      groupId: Number(event.args.groupId),
      alive: true,
      poolId: event.args.poolId,
    }));

  // Initialise the group-standing row.
  await db
    .insert(groupStanding)
    .values({
      chainId,
      code: event.args.code,
      groupId: Number(event.args.groupId),
    })
    .onConflictDoNothing();

  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "TEAM_REGISTERED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    teamCode: event.args.code,
    tokenAddress: event.args.token,
    poolId: event.args.poolId,
  });
});

ponder.on("WorldCupGame:GameStarted", async ({ event, context }) => {
  const chainId = context.chain.id;
  await context.db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "GAME_STARTED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
  });
});

ponder.on("WorldCupGame:MatchScheduled", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;
  const stage = STAGE_NAMES[Number(event.args.stage)] ?? "GROUP";

  await db
    .insert(match)
    .values({
      chainId,
      id: Number(event.args.matchId),
      stage,
      teamA: event.args.teamA,
      teamB: event.args.teamB,
      scheduledAt: event.block.timestamp,
    })
    .onConflictDoNothing();

  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "MATCH_SCHEDULED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    matchId: Number(event.args.matchId),
    stage,
    teamCode: event.args.teamA,
  });
});

ponder.on("WorldCupGame:MatchStarted", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;

  await db
    .update(match, { chainId, id: Number(event.args.matchId) })
    .set({
      vrfRequestId: event.args.vrfRequestId,
      lockedUntil: event.args.lockedUntil,
      startedAt: event.block.timestamp,
    });

  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "MATCH_STARTED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    matchId: Number(event.args.matchId),
  });
});

ponder.on("WorldCupGame:MatchResolved", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;
  const stage = STAGE_NAMES[Number(event.args.stage)] ?? "GROUP";
  const outcome = OUTCOME_NAMES[Number(event.args.outcome)] ?? "PENDING";
  const scoreA = Number(event.args.scoreA);
  const scoreB = Number(event.args.scoreB);

  await db
    .update(match, { chainId, id: Number(event.args.matchId) })
    .set({
      outcome,
      scoreA,
      scoreB,
      simulated: true,
      resolvedAt: event.block.timestamp,
    });

  if (stage === "GROUP") {
    // Update both teams' standings.
    const updates = [
      {
        code: event.args.teamA,
        gf: scoreA,
        ga: scoreB,
        pts: outcome === "WIN_A" ? 3 : outcome === "DRAW" ? 1 : 0,
        won: outcome === "WIN_A" ? 1 : 0,
        drawn: outcome === "DRAW" ? 1 : 0,
        lost: outcome === "WIN_B" ? 1 : 0,
      },
      {
        code: event.args.teamB,
        gf: scoreB,
        ga: scoreA,
        pts: outcome === "WIN_B" ? 3 : outcome === "DRAW" ? 1 : 0,
        won: outcome === "WIN_B" ? 1 : 0,
        drawn: outcome === "DRAW" ? 1 : 0,
        lost: outcome === "WIN_A" ? 1 : 0,
      },
    ];
    for (const u of updates) {
      await db
        .update(groupStanding, { chainId, code: u.code })
        .set((row: any) => ({
          played: row.played + 1,
          points: row.points + u.pts,
          won: row.won + u.won,
          drawn: row.drawn + u.drawn,
          lost: row.lost + u.lost,
          goalsFor: row.goalsFor + u.gf,
          goalsAgainst: row.goalsAgainst + u.ga,
          goalDiff: row.goalDiff + u.gf - u.ga,
        }));
    }
  }

  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "MATCH_RESOLVED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    matchId: Number(event.args.matchId),
    stage,
    outcome,
    scoreA,
    scoreB,
    teamCode: event.args.teamA,
  });
});

ponder.on("WorldCupGame:TeamEliminated", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;
  await db.update(teamToken, { chainId, code: event.args.code }).set({ alive: false });

  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "TEAM_ELIMINATED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    teamCode: event.args.code,
    matchId: Number(event.args.matchId),
    stage: STAGE_NAMES[Number(event.args.stage)],
  });
});

ponder.on("WorldCupGame:BuybackExecuted", async ({ event, context }) => {
  const chainId = context.chain.id;
  await context.db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "BUYBACK_EXECUTED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    teamCode: event.args.code,
    ethAmount: event.args.ethAmount,
  });
});

ponder.on("WorldCupGame:GroupStageFinalized", async ({ event, context }) => {
  const chainId = context.chain.id;
  await context.db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "GROUP_STAGE_FINALIZED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
  });
});

ponder.on("WorldCupGame:StageScheduled", async ({ event, context }) => {
  const chainId = context.chain.id;
  const stage = STAGE_NAMES[Number(event.args.stage)] ?? "GROUP";
  await context.db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "STAGE_SCHEDULED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    stage,
  });
});

ponder.on("WorldCupGame:TournamentFinished", async ({ event, context }) => {
  const chainId = context.chain.id;
  await context.db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "TOURNAMENT_FINISHED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    teamCode: event.args.champion,
  });
});

// ═══════════════════════════════════════════
// MatchHook
// ═══════════════════════════════════════════

ponder.on("MatchHook:AntiSnipeActivated", async ({ event, context }) => {
  const chainId = context.chain.id;
  await context.db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "ANTI_SNIPE",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    poolId: event.args.poolId,
  });
});

// ═══════════════════════════════════════════
// PoolManager:Swap → trade records + XP
// ═══════════════════════════════════════════
//
// Filter to swaps on team pools by joining against teamToken.poolId. For
// each swap: zeroForOne=true means buy (ETH→token), false means sell.
// Buyback swaps initiated by the game contract are skipped so user XP
// reflects organic activity only.

ponder.on("PoolManager:Swap", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;
  const sender = event.args.sender as `0x${string}`;
  if (isProtocolSwap(chainId, sender)) return;

  // Find the team this pool belongs to.
  const team: any = await db.find(teamToken, { chainId, poolId: event.args.id } as any);
  if (!team) return;

  // amount0 / amount1 are signed; currency0 = ETH.
  const amount0 = event.args.amount0 as bigint;
  const amount1 = event.args.amount1 as bigint;
  // For zeroForOne=true (buy): trader sends ETH in, receives tokens out.
  //   amount0 < 0 (user pays), amount1 > 0 (user receives).
  // For zeroForOne=false (sell): trader sends tokens in, receives ETH out.
  const isBuy = event.args.zeroForOne === true;
  const ethAmount = amount0 < 0n ? -amount0 : amount0;
  const tokenAmount = amount1 < 0n ? -amount1 : amount1;

  await db.insert(tokenTrade).values({
    id: eventId(chainId, event),
    chainId,
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    trader: event.transaction.from as `0x${string}`,
    teamCode: team.code,
    tokenAddress: team.address,
    isBuy,
    ethAmount,
    tokenAmount,
    poolId: event.args.id,
  });

  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: isBuy ? "BUY" : "SELL",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    actor: event.transaction.from as `0x${string}`,
    teamCode: team.code,
    ethAmount,
    tokenAmount,
    tokenAddress: team.address,
    poolId: event.args.id,
  });

  // XP based on ETH notional value of the trade.
  const xp = ethToXp(ethAmount);
  await awardXp(db, {
    id: eventId(chainId, event),
    chainId,
    player: event.transaction.from as `0x${string}`,
    category: "TRADE",
    xp,
    txHash: event.transaction.hash,
    timestamp: Number(event.block.timestamp),
  });
});

// ═══════════════════════════════════════════
// TeamToken:Transfer — keep holder balances current
// ═══════════════════════════════════════════

ponder.on("TeamToken:Transfer", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;
  const tokenAddress = event.log.address;
  const value = event.args.value as bigint;
  if (value === 0n) return;

  const team: any = await db.find(teamToken, { chainId, address: tokenAddress } as any);
  const teamCode = team?.code ?? ("0x000000" as `0x${string}`);

  const from = event.args.from as `0x${string}`;
  const to = event.args.to as `0x${string}`;

  if (from !== ZERO_ADDRESS) {
    await db
      .insert(holderBalance)
      .values({ chainId, holder: from, tokenAddress, teamCode, balance: 0n })
      .onConflictDoUpdate((row: any) => ({ balance: row.balance - value }));
  }
  if (to !== ZERO_ADDRESS) {
    await db
      .insert(holderBalance)
      .values({ chainId, holder: to, tokenAddress, teamCode, balance: value })
      .onConflictDoUpdate((row: any) => ({ balance: row.balance + value }));
  }
});

// ═══════════════════════════════════════════
// PredictionMarket
// ═══════════════════════════════════════════

ponder.on("PredictionMarket:MarketCreated", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;
  await db.insert(predictionMarket).values({
    chainId,
    marketId: event.args.marketId,
    kind: Number(event.args.kind),
    refId: event.args.refId,
    createdAt: event.block.timestamp,
  });
  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "PM_MARKET_CREATED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
  });
});

ponder.on("PredictionMarket:BetPlaced", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;
  await db.insert(predictionBet).values({
    id: eventId(chainId, event),
    chainId,
    marketId: event.args.marketId,
    bettor: event.args.user,
    outcome: event.args.outcome,
    amount: event.args.amount,
    timestamp: Number(event.block.timestamp),
    txHash: event.transaction.hash,
  });
  await db
    .insert(predictionOutcome)
    .values({ chainId, marketId: event.args.marketId, outcome: event.args.outcome, pool: event.args.amount })
    .onConflictDoUpdate((row: any) => ({ pool: row.pool + event.args.amount }));
  await db
    .update(predictionMarket, { chainId, marketId: event.args.marketId })
    .set((row: any) => ({ totalPool: row.totalPool + event.args.amount }));
  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "PM_BET_PLACED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    actor: event.args.user,
    ethAmount: event.args.amount,
  });
});

ponder.on("PredictionMarket:MarketResolved", async ({ event, context }) => {
  const { db } = context;
  const chainId = context.chain.id;
  await db.update(predictionMarket, { chainId, marketId: event.args.marketId }).set({
    resolved: !event.args.cancelled,
    cancelled: event.args.cancelled,
    winningPoolGross: event.args.winningPoolGross,
    distributablePot: event.args.distributablePot,
    feeToPrizePot: event.args.feeToPrizePot,
    resolvedAt: event.block.timestamp,
  });
  await db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "PM_MARKET_RESOLVED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
  });
});

ponder.on("PredictionMarket:Claimed", async ({ event, context }) => {
  const chainId = context.chain.id;
  await context.db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "PM_CLAIMED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    actor: event.args.user,
    ethAmount: event.args.payout,
  });
  // Award prediction XP for the winnings.
  await awardXp(context.db, {
    id: eventId(chainId, event),
    chainId,
    player: event.args.user as `0x${string}`,
    category: "PREDICTION",
    xp: ethToXp(event.args.payout as bigint),
    txHash: event.transaction.hash,
    timestamp: Number(event.block.timestamp),
  });
});

ponder.on("PredictionMarket:Refunded", async ({ event, context }) => {
  const chainId = context.chain.id;
  await context.db.insert(activity).values({
    id: eventId(chainId, event),
    chainId,
    type: "PM_REFUNDED",
    timestamp: Number(event.block.timestamp),
    blockNumber: event.block.number,
    txHash: event.transaction.hash,
    actor: event.args.user,
    ethAmount: event.args.amount,
  });
});
