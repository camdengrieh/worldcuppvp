"use client";

import { createContext, useContext, useEffect, useMemo, useState } from "react";
import { useReadContracts } from "wagmi";
import { useActiveChainId, useContracts } from "@/lib/useContracts";
import { WorldCupGameAbi } from "@/lib/contracts";

const GameStateContext = createContext({
  phase: "PRE_GAME",
  currentStage: "GROUP",
  aliveTeams: [],
  gameStarted: false,
  gameOver: false,
  champion: null,
});

const POLL_INTERVAL = 10_000;

const PHASE_NAMES = ["PRE_GAME", "GROUP", "KNOCKOUT", "FINISHED"];
const STAGE_NAMES = ["GROUP", "R32", "R16", "QF", "SF", "FINAL"];

export function GameStateProvider({ children }) {
  const chainId = useActiveChainId();
  const contracts = useContracts();

  const calls = useMemo(() => {
    const game = contracts.worldCupGame;
    if (!game || game === "0x0000000000000000000000000000000000000000") return [];
    return [
      { address: game, abi: WorldCupGameAbi, functionName: "phase", chainId },
      { address: game, abi: WorldCupGameAbi, functionName: "currentStage", chainId },
      { address: game, abi: WorldCupGameAbi, functionName: "gameStarted", chainId },
      { address: game, abi: WorldCupGameAbi, functionName: "gameOver", chainId },
      { address: game, abi: WorldCupGameAbi, functionName: "champion", chainId },
      { address: game, abi: WorldCupGameAbi, functionName: "getAliveTeams", chainId },
      { address: game, abi: WorldCupGameAbi, functionName: "groupStageFinalized", chainId },
    ];
  }, [contracts.worldCupGame, chainId]);

  const { data, refetch } = useReadContracts({
    contracts: calls,
    query: { enabled: calls.length > 0, refetchInterval: POLL_INTERVAL },
  });

  useEffect(() => {
    const t = setInterval(() => refetch(), POLL_INTERVAL);
    return () => clearInterval(t);
  }, [refetch]);

  const state = useMemo(() => {
    if (!data) return null;
    const [phase, stage, started, over, champ, alive, groupFinalized] = data.map((d) => d.result);
    return {
      phase: PHASE_NAMES[Number(phase ?? 0)] ?? "PRE_GAME",
      currentStage: STAGE_NAMES[Number(stage ?? 0)] ?? "GROUP",
      gameStarted: Boolean(started),
      gameOver: Boolean(over),
      champion: champ && champ !== "0x000000" ? champ : null,
      aliveTeams: alive ?? [],
      groupStageFinalized: Boolean(groupFinalized),
      chainId,
    };
  }, [data, chainId]);

  const [lastGood, setLastGood] = useState(null);
  useEffect(() => {
    if (state) setLastGood(state);
  }, [state]);

  return (
    <GameStateContext.Provider value={lastGood ?? {
      phase: "PRE_GAME",
      currentStage: "GROUP",
      aliveTeams: [],
      gameStarted: false,
      gameOver: false,
      champion: null,
      groupStageFinalized: false,
      chainId,
    }}>
      {children}
    </GameStateContext.Provider>
  );
}

export function useGameState() {
  return useContext(GameStateContext);
}
