"use client";

import { useState } from "react";
import { ConnectButton } from "@rainbow-me/rainbowkit";
import { useQuery } from "@apollo/client/react";
import { GET_TEAMS } from "@worldcuppvp/shared/graphql";
import { hexToTeamCode, teamMeta } from "@worldcuppvp/shared";
import Bracket from "@/components/Bracket";
import TokenTrading from "@/components/TokenTrading";
import AdminPanel from "@/components/AdminPanel";
import { useGameState } from "@/components/providers/GameStateContext";

export default function HomePage() {
  const game = useGameState();
  const [selectedTeam, setSelectedTeam] = useState(null);
  const { data: teamsData } = useQuery(GET_TEAMS, { fetchPolicy: "cache-and-network" });
  const teams = teamsData?.teamTokens?.items ?? [];

  return (
    <div className="min-h-screen px-4 sm:px-8 py-6 max-w-[1600px] mx-auto">
      <header className="flex items-center justify-between mb-6">
        <div>
          <h1 className="text-2xl font-bold">⚽ WorldCupPVP</h1>
          <p className="text-xs text-zinc-400">
            Phase: <span className="text-emerald-300">{game.phase}</span> · Stage:{" "}
            <span className="text-emerald-300">{game.currentStage}</span>
            {game.champion && (
              <>
                {" "}· Champion:{" "}
                <span className="text-amber-300 font-semibold">
                  {hexToTeamCode(game.champion)}
                </span>
              </>
            )}
          </p>
        </div>
        <ConnectButton chainStatus="icon" showBalance={false} accountStatus="address" />
      </header>

      <div className="grid grid-cols-1 lg:grid-cols-[1fr_320px] gap-6">
        <main>
          <Bracket />
        </main>

        <aside className="space-y-4">
          <div className="card p-3">
            <h3 className="text-sm font-semibold mb-2">Pick a team</h3>
            <div className="grid grid-cols-4 gap-1 max-h-72 overflow-y-auto">
              {teams.map((t) => {
                const code = hexToTeamCode(t.code);
                const meta = teamMeta(code);
                const isAlive = t.alive;
                return (
                  <button
                    key={t.code}
                    onClick={() => setSelectedTeam({ code, poolId: t.poolId })}
                    className={`p-2 rounded text-[11px] flex flex-col items-center gap-1 ${isAlive ? "hover:bg-zinc-800" : "opacity-40"}`}
                  >
                    <span className="text-xl">{meta.flag}</span>
                    <span>{code}</span>
                  </button>
                );
              })}
            </div>
          </div>

          {selectedTeam && (
            <TokenTrading teamCode={selectedTeam.code} poolId={selectedTeam.poolId} />
          )}

          <AdminPanel />
        </aside>
      </div>
    </div>
  );
}
