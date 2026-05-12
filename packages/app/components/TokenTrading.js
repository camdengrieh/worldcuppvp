"use client";

import { useState } from "react";
import { useAccount, useWriteContract, useReadContract } from "wagmi";
import { parseEther } from "viem";
import { useActiveChainId, useContracts } from "@/lib/useContracts";
import { TeamSwapRouterAbi, MatchHookAbi } from "@/lib/contracts";
import { teamMeta } from "@worldcuppvp/shared";

/// Compact buy/sell widget for a single team. Shows a banner when the team is
/// currently locked for a match (50% sell tax). Buys remain free either way.
export default function TokenTrading({ teamCode, poolId }) {
  const chainId = useActiveChainId();
  const contracts = useContracts();
  const { isConnected } = useAccount();
  const [amount, setAmount] = useState("0.01");
  const [side, setSide] = useState("buy");
  const { writeContract, isPending } = useWriteContract();

  const meta = teamMeta(teamCode);

  // Read match-lock for this pool. We need the pool key, which we don't reconstruct
  // client-side — instead read matchLockedUntil(poolId) on the hook.
  const { data: lockedUntil } = useReadContract({
    address: contracts.hook,
    abi: MatchHookAbi,
    functionName: "matchLockedUntil",
    args: [poolId],
    chainId,
    query: { enabled: !!poolId, refetchInterval: 5000 },
  });

  const isLocked = lockedUntil != null && Number(lockedUntil) * 1000 > Date.now();

  function onSubmit(e) {
    e.preventDefault();
    if (side === "buy") {
      writeContract({
        address: contracts.swapRouter,
        abi: TeamSwapRouterAbi,
        functionName: "buyTokens",
        args: [teamCode, 0n],
        value: parseEther(amount || "0"),
        chainId,
      });
    } else {
      writeContract({
        address: contracts.swapRouter,
        abi: TeamSwapRouterAbi,
        functionName: "sellTokens",
        args: [teamCode, parseEther(amount || "0"), 0n],
        chainId,
      });
    }
  }

  return (
    <div className="card p-4 space-y-3">
      <div className="flex items-center gap-2">
        <span className="text-2xl">{meta.flag}</span>
        <div className="font-semibold">{meta.name}</div>
      </div>

      {isLocked && (
        <div className="text-xs px-2 py-1.5 rounded bg-amber-500/15 text-amber-200">
          Match in progress — sells are taxed 50% until resolution.
        </div>
      )}

      <div className="flex gap-2">
        <button
          type="button"
          className={`flex-1 px-3 py-1.5 rounded ${side === "buy" ? "bg-emerald-500/25 text-emerald-200" : "text-zinc-400"}`}
          onClick={() => setSide("buy")}
        >
          Buy
        </button>
        <button
          type="button"
          className={`flex-1 px-3 py-1.5 rounded ${side === "sell" ? "bg-rose-500/25 text-rose-200" : "text-zinc-400"}`}
          onClick={() => setSide("sell")}
        >
          Sell
        </button>
      </div>

      <form onSubmit={onSubmit} className="space-y-2">
        <input
          type="number"
          step="0.0001"
          min="0"
          value={amount}
          onChange={(e) => setAmount(e.target.value)}
          className="w-full bg-zinc-900/60 border border-zinc-700 rounded px-3 py-2 text-sm"
          placeholder={side === "buy" ? "ETH" : "tokens"}
        />
        <button
          type="submit"
          disabled={!isConnected || isPending}
          className="w-full px-3 py-2 rounded bg-emerald-500/30 hover:bg-emerald-500/50 disabled:opacity-30 text-emerald-100 font-medium"
        >
          {isPending ? "Confirm in wallet…" : side === "buy" ? `Buy ${teamCode}` : `Sell ${teamCode}`}
        </button>
      </form>
    </div>
  );
}
