"use client";

import { useState, useMemo } from "react";
import { useQuery } from "@apollo/client/react";
import { GET_MATCHES, GET_TEAMS } from "@worldcuppvp/shared/graphql";
import { GROUP_LETTERS, STAGE_LABELS, hexToTeamCode } from "@worldcuppvp/shared";
import MatchCard from "./MatchCard";
import GroupStandings from "./GroupStandings";
import LiveMatchSimulation from "./LiveMatchSimulation";

const KNOCKOUT_STAGES = ["R32", "R16", "QF", "SF", "FINAL"];

export default function Bracket() {
  const [selectedMatch, setSelectedMatch] = useState(null);

  const { data: teamsData } = useQuery(GET_TEAMS, { fetchPolicy: "cache-and-network" });
  const teams = teamsData?.teamTokens?.items ?? [];
  const strengths = useMemo(() => {
    const map = {};
    for (const t of teams) {
      const code = hexToTeamCode(t.code);
      if (code) map[code] = t.strength;
    }
    return map;
  }, [teams]);

  return (
    <div className="grid grid-cols-1 lg:grid-cols-[1fr_2fr] gap-6">
      {/* Group stage column */}
      <section>
        <h2 className="text-lg font-semibold mb-3">Group Stage</h2>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          {GROUP_LETTERS.map((_, gid) => (
            <GroupStandings key={gid} groupId={gid} />
          ))}
        </div>
        <h3 className="text-sm font-semibold mt-6 mb-2 text-zinc-300">Group matches</h3>
        <MatchList stage="GROUP" strengths={strengths} onSelect={setSelectedMatch} />
      </section>

      {/* Knockout column */}
      <section>
        <h2 className="text-lg font-semibold mb-3">Knockout Bracket</h2>
        <div className="grid grid-cols-1 sm:grid-cols-5 gap-4">
          {KNOCKOUT_STAGES.map((stage) => (
            <div key={stage} className="space-y-3">
              <h3 className="text-xs uppercase tracking-wider text-zinc-400">{stage}</h3>
              <MatchList stage={stage} strengths={strengths} onSelect={setSelectedMatch} compact />
            </div>
          ))}
        </div>
      </section>

      {selectedMatch && (
        <LiveMatchSimulation
          match={selectedMatch}
          onClose={() => setSelectedMatch(null)}
        />
      )}
    </div>
  );
}

function MatchList({ stage, strengths, onSelect, compact = false }) {
  const { data } = useQuery(GET_MATCHES, {
    variables: { stage, limit: 100 },
    fetchPolicy: "cache-and-network",
  });
  const matches = data?.matchs?.items ?? [];

  if (matches.length === 0) {
    return (
      <div className="text-xs text-zinc-500 italic">
        No {STAGE_LABELS.includes(stage) ? stage.toLowerCase() : "stage"} matches yet
      </div>
    );
  }

  return (
    <div className={compact ? "space-y-2" : "grid grid-cols-1 sm:grid-cols-2 gap-3"}>
      {matches.map((m) => (
        <MatchCard key={m.id} match={m} strengths={strengths} onClick={() => onSelect(m)} />
      ))}
    </div>
  );
}
