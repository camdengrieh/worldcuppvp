"use client";

import { useEffect, useMemo, useState } from "react";
import seedrandom from "seedrandom";
import { teamMeta, hexToTeamCode } from "@worldcuppvp/shared";

/// Replay the match deterministically from the on-chain VRF seed + matchId.
/// Produces a list of (minute, type, team) events whose final tally matches
/// the on-chain `(scoreA, scoreB)` outcome. Drives no on-chain state.
function generateEventScript(match) {
  if (!match.simulated) return [];
  const seed = `${match.vrfRequestId ?? "0"}-${match.id}`;
  const rng = seedrandom(seed);
  const total = match.scoreA + match.scoreB;
  const events = [];

  // Spread goal minutes across 90' weighted toward late game (matches real-world distribution).
  for (let i = 0; i < total; i++) {
    const minute = Math.floor(rng() * rng() * 90 + 5); // bias toward earlier when squared
    events.push({ minute, type: "GOAL", _r: rng() });
  }
  events.sort((a, b) => a.minute - b.minute);

  // Assign each goal to a team in alternating order biased by score share.
  let aRemaining = match.scoreA;
  let bRemaining = match.scoreB;
  for (const ev of events) {
    if (aRemaining === 0) ev.team = "B";
    else if (bRemaining === 0) ev.team = "A";
    else if (ev._r < aRemaining / (aRemaining + bRemaining)) ev.team = "A";
    else ev.team = "B";
    if (ev.team === "A") aRemaining--;
    else bRemaining--;
  }

  // Sprinkle in shot / save / yellow events for flavour.
  const flavorCount = Math.floor(rng() * 4) + 2;
  for (let i = 0; i < flavorCount; i++) {
    const minute = Math.floor(rng() * 90);
    const team = rng() < 0.5 ? "A" : "B";
    const type = rng() < 0.6 ? "SHOT" : rng() < 0.8 ? "SAVE" : "YELLOW";
    events.push({ minute, type, team });
  }
  events.sort((a, b) => a.minute - b.minute);
  return events;
}

const TICK_MS = 100; // 90 sim-minutes in ~9 seconds

export default function LiveMatchSimulation({ match, onClose }) {
  const aCode = hexToTeamCode(match.teamA);
  const bCode = hexToTeamCode(match.teamB);
  const aMeta = teamMeta(aCode);
  const bMeta = teamMeta(bCode);

  const script = useMemo(() => generateEventScript(match), [match]);
  const [minute, setMinute] = useState(0);
  const [scoreA, setScoreA] = useState(0);
  const [scoreB, setScoreB] = useState(0);
  const [playedEvents, setPlayedEvents] = useState([]);

  useEffect(() => {
    if (!match.simulated) return;
    const interval = setInterval(() => {
      setMinute((m) => {
        if (m >= 90) {
          clearInterval(interval);
          return 90;
        }
        return m + 1;
      });
    }, TICK_MS);
    return () => clearInterval(interval);
  }, [match.simulated]);

  useEffect(() => {
    const due = script.filter((e) => e.minute === minute);
    if (due.length === 0) return;
    setPlayedEvents((prev) => [...prev, ...due]);
    for (const ev of due) {
      if (ev.type === "GOAL") {
        if (ev.team === "A") setScoreA((s) => s + 1);
        else setScoreB((s) => s + 1);
      }
    }
  }, [minute, script]);

  return (
    <div
      className="fixed inset-0 z-50 bg-black/70 flex items-center justify-center p-4"
      onClick={onClose}
    >
      <div
        className="card max-w-2xl w-full p-6"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex items-center justify-between mb-4 text-xs text-zinc-400 uppercase">
          <span>{match.stage} · Match #{match.id}</span>
          <button onClick={onClose} className="text-zinc-300 hover:text-white">close ✕</button>
        </div>

        <div className="pitch-gradient rounded-xl py-8 px-6 text-center text-white shadow-inner">
          <div className="flex items-center justify-between mb-4">
            <Team meta={aMeta} code={aCode} />
            <div>
              <div className="text-5xl font-bold tabular-nums">
                {scoreA} – {scoreB}
              </div>
              <div className="text-xs uppercase tracking-widest opacity-80">
                {minute < 90 ? `${minute}'` : "Full time"}
              </div>
            </div>
            <Team meta={bMeta} code={bCode} align="right" />
          </div>
          <Pitch minute={minute} aColor={aMeta.color} bColor={bMeta.color} />
        </div>

        <div className="mt-4 max-h-48 overflow-y-auto text-sm space-y-1">
          {playedEvents.length === 0 && (
            <div className="text-zinc-500">Kickoff…</div>
          )}
          {playedEvents.map((e, i) => (
            <div key={i} className="flex items-center gap-2">
              <span className="w-10 text-zinc-500 tabular-nums">{e.minute}'</span>
              <span className="text-xl">{e.team === "A" ? aMeta.flag : bMeta.flag}</span>
              <span className={e.type === "GOAL" ? "font-semibold text-emerald-300" : "text-zinc-400"}>
                {labelFor(e.type)}
              </span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

function labelFor(type) {
  switch (type) {
    case "GOAL": return "Goal!";
    case "SHOT": return "Shot on target";
    case "SAVE": return "Save by keeper";
    case "YELLOW": return "Yellow card";
    default: return type;
  }
}

function Team({ meta, code, align = "left" }) {
  return (
    <div className={`flex items-center gap-2 ${align === "right" ? "flex-row-reverse text-right" : ""}`}>
      <span className="text-4xl">{meta.flag}</span>
      <div>
        <div className="font-semibold">{code}</div>
        <div className="text-xs opacity-80">{meta.name}</div>
      </div>
    </div>
  );
}

function Pitch({ minute, aColor, bColor }) {
  // A simple animated possession indicator — sweeps across based on minute progress.
  const sweep = (minute / 90) * 100;
  return (
    <div className="relative h-3 bg-white/20 rounded overflow-hidden">
      <div
        className="absolute top-0 bottom-0 transition-all duration-200"
        style={{ left: 0, width: `${sweep}%`, background: aColor, opacity: 0.6 }}
      />
      <div
        className="absolute top-0 bottom-0 transition-all duration-200"
        style={{ right: 0, width: `${100 - sweep}%`, background: bColor, opacity: 0.6 }}
      />
    </div>
  );
}
