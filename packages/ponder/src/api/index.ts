import { Hono } from "hono";
import type { Context } from "hono";
import { db as ponderDb } from "ponder:api";
import { graphql, desc, eq, and, gt } from "ponder";
import {
  activity,
  teamToken,
  match,
  groupStanding,
  tokenTrade,
  holderBalance,
  playerXp,
  predictionMarket,
  predictionBet,
} from "../../ponder.schema";
import { getRank, RANK_THRESHOLDS } from "../xp";

const app = new Hono();

const DEFAULT_CHAIN_ID = Number(process.env.PONDER_DEFAULT_CHAIN_ID ?? 8453);
const SUPPORTED_CHAIN_IDS = new Set([8453, 84532]);
const CHAIN_NAME_MAP: Record<string, number> = {
  base: 8453,
  baseMainnet: 8453,
  "base-mainnet": 8453,
  mainnet: 8453,
  baseSepolia: 84532,
  "base-sepolia": 84532,
  sepolia: 84532,
};

function serializeBigInts<T>(value: T): T {
  if (typeof value === "bigint") return value.toString() as unknown as T;
  if (Array.isArray(value)) return value.map(serializeBigInts) as unknown as T;
  if (value && typeof value === "object") {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      out[k] = serializeBigInts(v);
    }
    return out as unknown as T;
  }
  return value;
}

function resolveChainId(c: Context): number {
  const raw = c.req.query("chain") ?? c.req.query("chainId");
  if (!raw) return DEFAULT_CHAIN_ID;
  const asNum = Number(raw);
  if (Number.isFinite(asNum) && SUPPORTED_CHAIN_IDS.has(asNum)) return asNum;
  const mapped = CHAIN_NAME_MAP[raw];
  return mapped ?? DEFAULT_CHAIN_ID;
}

app.use("/graphql", graphql({ db: ponderDb }));
app.use("/", graphql({ db: ponderDb }));

app.get("/health", (c) => c.json({ ok: true }));

app.get("/teams", async (c) => {
  const chainId = resolveChainId(c);
  const rows = await ponderDb.select().from(teamToken).where(eq(teamToken.chainId, chainId));
  return c.json(serializeBigInts(rows));
});

app.get("/standings", async (c) => {
  const chainId = resolveChainId(c);
  const groupParam = c.req.query("group");
  const rows = await ponderDb
    .select()
    .from(groupStanding)
    .where(
      groupParam !== undefined
        ? and(eq(groupStanding.chainId, chainId), eq(groupStanding.groupId, Number(groupParam)))
        : eq(groupStanding.chainId, chainId),
    );
  return c.json(serializeBigInts(rows));
});

app.get("/matches", async (c) => {
  const chainId = resolveChainId(c);
  const stage = c.req.query("stage");
  const rows = await ponderDb
    .select()
    .from(match)
    .where(
      stage
        ? and(eq(match.chainId, chainId), eq(match.stage as any, stage))
        : eq(match.chainId, chainId),
    )
    .orderBy(match.id);
  return c.json(serializeBigInts(rows));
});

app.get("/match/:id", async (c) => {
  const chainId = resolveChainId(c);
  const id = Number(c.req.param("id"));
  const rows = await ponderDb
    .select()
    .from(match)
    .where(and(eq(match.chainId, chainId), eq(match.id, id)))
    .limit(1);
  return c.json(serializeBigInts(rows[0] ?? null));
});

app.get("/upcoming-matches", async (c) => {
  const chainId = resolveChainId(c);
  const rows = await ponderDb
    .select()
    .from(match)
    .where(and(eq(match.chainId, chainId), eq(match.simulated, false)))
    .orderBy(match.id)
    .limit(32);
  return c.json(serializeBigInts(rows));
});

app.get("/recent-trades", async (c) => {
  const chainId = resolveChainId(c);
  const limit = Math.min(Number(c.req.query("limit") ?? 50), 200);
  const rows = await ponderDb
    .select()
    .from(tokenTrade)
    .where(eq(tokenTrade.chainId, chainId))
    .orderBy(desc(tokenTrade.timestamp))
    .limit(limit);
  return c.json(serializeBigInts(rows));
});

app.get("/leaderboard", async (c) => {
  const chainId = resolveChainId(c);
  const limit = Math.min(Number(c.req.query("limit") ?? 50), 500);
  const rows = await ponderDb
    .select()
    .from(playerXp)
    .where(eq(playerXp.chainId, chainId))
    .orderBy(desc(playerXp.totalXp))
    .limit(limit);
  const enriched = rows.map((r) => ({ ...r, rank: getRank(Number(r.totalXp)) }));
  return c.json(serializeBigInts(enriched));
});

app.get("/player-xp", async (c) => {
  const chainId = resolveChainId(c);
  const address = c.req.query("address");
  if (!address) return c.json({ error: "address required" }, 400);
  const rows = await ponderDb
    .select()
    .from(playerXp)
    .where(and(eq(playerXp.chainId, chainId), eq(playerXp.player, address as `0x${string}`)))
    .limit(1);
  if (rows.length === 0) return c.json({ totalXp: "0", rank: getRank(0) });
  const r = rows[0];
  return c.json(serializeBigInts({ ...r, rank: getRank(Number(r.totalXp)) }));
});

app.get("/ranks", (c) => c.json(RANK_THRESHOLDS));

app.get("/holders", async (c) => {
  const chainId = resolveChainId(c);
  const team = c.req.query("team");
  if (!team) return c.json({ error: "team required (3-byte hex code)" }, 400);
  const rows = await ponderDb
    .select()
    .from(holderBalance)
    .where(
      and(
        eq(holderBalance.chainId, chainId),
        eq(holderBalance.teamCode, team as `0x${string}`),
        gt(holderBalance.balance, 0n),
      ),
    )
    .orderBy(desc(holderBalance.balance))
    .limit(100);
  return c.json(serializeBigInts(rows));
});

app.get("/prediction-markets", async (c) => {
  const chainId = resolveChainId(c);
  const rows = await ponderDb
    .select()
    .from(predictionMarket)
    .where(eq(predictionMarket.chainId, chainId))
    .orderBy(desc(predictionMarket.createdAt));
  return c.json(serializeBigInts(rows));
});

app.get("/activity", async (c) => {
  const chainId = resolveChainId(c);
  const limit = Math.min(Number(c.req.query("limit") ?? 50), 200);
  const rows = await ponderDb
    .select()
    .from(activity)
    .where(eq(activity.chainId, chainId))
    .orderBy(desc(activity.timestamp))
    .limit(limit);
  return c.json(serializeBigInts(rows));
});

export default app;
