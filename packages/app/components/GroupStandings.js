"use client";

import { useQuery } from "@apollo/client/react";
import { GET_GROUP_STANDINGS } from "@worldcuppvp/shared/graphql";
import { GROUP_LETTERS, hexToTeamCode, teamMeta } from "@worldcuppvp/shared";

export default function GroupStandings({ groupId }) {
  const { data, loading } = useQuery(GET_GROUP_STANDINGS, {
    variables: { groupId },
    fetchPolicy: "cache-and-network",
  });
  const standings = data?.groupStandings?.items ?? [];

  // Sort client-side by (points, gd, gf) so the UI doesn't depend on indexer
  // ordering — the contract uses the same ordering for qualifier selection.
  const sorted = [...standings].sort((a, b) => {
    if (b.points !== a.points) return b.points - a.points;
    if (b.goalDiff !== a.goalDiff) return b.goalDiff - a.goalDiff;
    return b.goalsFor - a.goalsFor;
  });

  return (
    <div className="card p-3">
      <div className="text-xs text-zinc-400 mb-2 flex items-center justify-between">
        <span className="uppercase tracking-wider">Group {GROUP_LETTERS[groupId]}</span>
        {loading && <span className="text-zinc-500">…</span>}
      </div>
      <table className="w-full text-sm">
        <thead>
          <tr className="text-[10px] uppercase text-zinc-500">
            <th className="text-left">Team</th>
            <th className="tabular-nums">P</th>
            <th className="tabular-nums">GD</th>
            <th className="tabular-nums">Pts</th>
          </tr>
        </thead>
        <tbody>
          {sorted.map((row, i) => {
            const code = hexToTeamCode(row.code);
            const meta = teamMeta(code);
            const qualifies = i < 2;
            return (
              <tr key={row.code} className={qualifies ? "text-emerald-200" : "text-zinc-400"}>
                <td className="py-1">
                  <span className="mr-1">{meta.flag}</span>
                  <span>{code}</span>
                </td>
                <td className="tabular-nums text-center">{row.played}</td>
                <td className="tabular-nums text-center">{row.goalDiff > 0 ? "+" : ""}{row.goalDiff}</td>
                <td className="tabular-nums text-center font-semibold">{row.points}</td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}
