"use client";

import { useState } from "react";
import { useWriteContract } from "wagmi";
import { useActiveChainId, useContracts } from "@/lib/useContracts";
import { WorldCupGameAbi } from "@/lib/contracts";

/// Keeper / owner controls. Anyone can render this, but the txs revert unless
/// the connected wallet is the contract owner.
export default function AdminPanel() {
  const chainId = useActiveChainId();
  const contracts = useContracts();
  const { writeContract, isPending } = useWriteContract();
  const [matchIds, setMatchIds] = useState("");

  function call(fn, args = []) {
    writeContract({
      address: contracts.worldCupGame,
      abi: WorldCupGameAbi,
      functionName: fn,
      args,
      chainId,
    });
  }

  function startBatch() {
    const ids = matchIds
      .split(",")
      .map((s) => Number(s.trim()))
      .filter((n) => Number.isFinite(n) && n > 0);
    if (ids.length === 0) return;
    call("startMatchBatch", [ids]);
  }

  const buttonClass = "px-3 py-1.5 rounded bg-zinc-800 hover:bg-zinc-700 text-sm";

  return (
    <div className="card p-4 space-y-3">
      <h3 className="text-sm font-semibold">Keeper controls</h3>
      <p className="text-[11px] text-zinc-500">
        Reverts unless your wallet owns the WorldCupGame contract.
      </p>

      <div className="grid grid-cols-2 gap-2">
        <button className={buttonClass} disabled={isPending} onClick={() => call("scheduleGroupStage")}>
          scheduleGroupStage
        </button>
        <button className={buttonClass} disabled={isPending} onClick={() => call("startGame")}>
          startGame
        </button>
        <button className={buttonClass} disabled={isPending} onClick={() => call("finalizeGroupStage")}>
          finalizeGroupStage
        </button>
        <button className={buttonClass} disabled={isPending} onClick={() => call("cancelPendingBatch")}>
          cancelPendingBatch
        </button>
      </div>

      <div className="space-y-1.5">
        <label className="text-[11px] text-zinc-500 block">
          startMatchBatch (comma-separated match IDs)
        </label>
        <div className="flex gap-2">
          <input
            value={matchIds}
            onChange={(e) => setMatchIds(e.target.value)}
            placeholder="1,2,3"
            className="flex-1 bg-zinc-900/60 border border-zinc-700 rounded px-2 py-1 text-sm"
          />
          <button className={buttonClass} disabled={isPending} onClick={startBatch}>
            send
          </button>
        </div>
      </div>
    </div>
  );
}
