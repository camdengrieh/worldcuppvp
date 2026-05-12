"use client";

import { teamMeta, hexToTeamCode } from "@worldcuppvp/shared";

/// Bradley-Terry probability mirroring BracketLib.sampleOutcome.
export function winProbabilities(strengthA, strengthB) {
  if (!strengthA || !strengthB) return { a: 0.5, draw: 0.0, b: 0.5 };
  const total = strengthA + strengthB;
  const baseA = strengthA / total;
  const delta = Math.abs(strengthA - strengthB);
  const drawDecay = 600;
  const minDraw = 0.05;
  const maxDraw = 0.35;
  const drawProb = delta >= drawDecay
    ? minDraw
    : maxDraw - ((maxDraw - minDraw) * delta) / drawDecay;
  const nonDraw = 1 - drawProb;
  return { a: baseA * nonDraw, draw: drawProb, b: (1 - baseA) * nonDraw };
}

export default function MatchCard({ match, strengths = {}, onClick }) {
  const aCode = hexToTeamCode(match.teamA);
  const bCode = hexToTeamCode(match.teamB);
  const aMeta = teamMeta(aCode);
  const bMeta = teamMeta(bCode);

  const probs = winProbabilities(strengths[aCode] ?? 1700, strengths[bCode] ?? 1700);
  const isLive = match.startedAt && !match.simulated;
  const isResolved = match.simulated;

  return (
    <button
      onClick={onClick}
      className="card w-full p-4 text-left hover:border-emerald-400/40 transition-colors"
    >
      <div className="flex items-center justify-between text-xs text-zinc-400 mb-2">
        <span className="uppercase tracking-wider">{match.stage}</span>
        {isLive && (
          <span className="px-2 py-0.5 rounded bg-amber-500/20 text-amber-300 animate-pulse">
            LIVE
          </span>
        )}
        {isResolved && (
          <span className="px-2 py-0.5 rounded bg-emerald-500/15 text-emerald-300">FT</span>
        )}
      </div>
      <div className="flex items-center justify-between">
        <Team meta={aMeta} code={aCode} />
        <div className="text-center">
          {isResolved ? (
            <div className="text-2xl font-semibold tabular-nums">
              {match.scoreA} – {match.scoreB}
            </div>
          ) : (
            <div className="text-xs text-zinc-500">vs</div>
          )}
        </div>
        <Team meta={bMeta} code={bCode} align="right" />
      </div>
      {!isResolved && (
        <div className="mt-3 flex items-center gap-1 text-[10px] text-zinc-400">
          <Bar pct={probs.a} color="#4ad991" />
          <Bar pct={probs.draw} color="#8b91ad" />
          <Bar pct={probs.b} color="#5b8def" />
          <span className="ml-2 tabular-nums">
            {(probs.a * 100).toFixed(0)}% / {(probs.draw * 100).toFixed(0)}% / {(probs.b * 100).toFixed(0)}%
          </span>
        </div>
      )}
    </button>
  );
}

function Team({ meta, code, align = "left" }) {
  return (
    <div className={`flex items-center gap-2 ${align === "right" ? "flex-row-reverse" : ""}`}>
      <span className="text-2xl">{meta.flag}</span>
      <div className={align === "right" ? "text-right" : ""}>
        <div className="font-semibold leading-tight">{code}</div>
        <div className="text-[10px] text-zinc-500">{meta.name}</div>
      </div>
    </div>
  );
}

function Bar({ pct, color }) {
  return (
    <div
      className="h-1.5 rounded"
      style={{
        width: `${Math.max(2, pct * 100)}%`,
        background: color,
      }}
    />
  );
}
