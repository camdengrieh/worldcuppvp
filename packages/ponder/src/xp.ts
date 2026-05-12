import { playerXp, xpEvent } from "../ponder.schema";

const WEI_PER_XP = 10n ** 15n; // 1 XP per 0.001 ETH

export function ethToXp(weiAmount: bigint): number {
  const abs = weiAmount < 0n ? -weiAmount : weiAmount;
  return Number(abs / WEI_PER_XP);
}

export const RANK_THRESHOLDS = [
  { rank: 10, minXp: 1_000_000, name: "Legend" },
  { rank: 9, minXp: 500_000, name: "World Class" },
  { rank: 8, minXp: 250_000, name: "Veteran" },
  { rank: 7, minXp: 100_000, name: "Captain" },
  { rank: 6, minXp: 50_000, name: "Starter" },
  { rank: 5, minXp: 25_000, name: "Regular" },
  { rank: 4, minXp: 10_000, name: "Rotation" },
  { rank: 3, minXp: 5_000, name: "Squad" },
  { rank: 2, minXp: 2_500, name: "Sub" },
  { rank: 1, minXp: 1_000, name: "Trainee" },
  { rank: 0, minXp: 0, name: "Fan" },
] as const;

export function getRank(totalXp: number) {
  return RANK_THRESHOLDS.find((r) => totalXp >= r.minXp)!;
}

export async function awardXp(
  db: any,
  opts: {
    id: string;
    chainId: number;
    player: `0x${string}`;
    category: "TRADE" | "PREDICTION";
    xp: number;
    txHash: `0x${string}`;
    timestamp: number;
  },
) {
  if (opts.xp <= 0) return;
  if (
    !opts ||
    typeof opts.id !== "string" ||
    typeof opts.chainId !== "number" ||
    typeof opts.player !== "string" ||
    typeof opts.txHash !== "string" ||
    typeof opts.timestamp !== "number"
  ) {
    console.error("[xp] awardXp invalid args", opts);
    return;
  }

  await db.insert(xpEvent).values({
    id: opts.id,
    chainId: opts.chainId,
    player: opts.player,
    category: opts.category,
    xpAwarded: BigInt(opts.xp),
    txHash: opts.txHash,
    timestamp: opts.timestamp,
  });

  const xp = BigInt(opts.xp);
  await db
    .insert(playerXp)
    .values({
      chainId: opts.chainId,
      player: opts.player,
      totalXp: xp,
      tradeXp: opts.category === "TRADE" ? xp : 0n,
      predictionXp: opts.category === "PREDICTION" ? xp : 0n,
    })
    .onConflictDoUpdate((row: any) => ({
      totalXp: row.totalXp + xp,
      tradeXp: row.tradeXp + (opts.category === "TRADE" ? xp : 0n),
      predictionXp: row.predictionXp + (opts.category === "PREDICTION" ? xp : 0n),
    }));
}
