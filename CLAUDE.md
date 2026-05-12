# CLAUDE.md

This file provides guidance to Claude Code when working with code in this repository.

## Project Overview

WorldCupPVP — onchain simulated FIFA World Cup. Every team has an ERC20 on Uniswap V4; matches resolve via Chainlink VRF + team strength ratings; champion's holders claim ETH from the prize pot. Forked from [GlobalPVP](https://globalpvp.fun) — shares the V4 hook, VRF V2.5, PrizePot RFV, and liquidity-staircase mechanics.

## Monorepo Structure

```
packages/
  app/          — Next.js 15 web app (React 18, Tailwind, wagmi, RainbowKit)
  shared/       — Shared ABIs, contract addresses, GraphQL queries, team metadata
  contracts/    — Solidity smart contracts (Foundry, Uniswap V4 hook, Chainlink VRF)
  ponder/       — Ponder blockchain event indexer (GraphQL + REST on :42069)
```

## Commands

```bash
# Root
yarn dev                 # Next.js dev server
yarn build               # Production build
yarn lint                # ESLint
yarn build:contracts     # forge build
yarn test:contracts      # forge test

# Per workspace
yarn workspace @worldcuppvp/app dev
yarn workspace @worldcuppvp/ponder dev

# Foundry
cd packages/contracts
forge build
forge test
forge script script/Deploy.s.sol:Deploy --rpc-url https://sepolia.base.org --broadcast -v
```

## Package Details

### `packages/contracts/` — Smart contracts
- Solidity 0.8.26 / EVM Cancun, via-IR, runs=200
- Submodules: `lib/v4-core`, `lib/v4-periphery`, `lib/forge-std`, `lib/chainlink-brownie-contracts`
- Remappings: `@uniswap/v4-core/=lib/v4-core/`, `@chainlink/=lib/chainlink-brownie-contracts/contracts/`, `@openzeppelin/contracts/=lib/v4-core/lib/openzeppelin-contracts/contracts/`

Core contracts:

| Contract            | Role                                                           |
|---------------------|----------------------------------------------------------------|
| `WorldCupGame`      | Game controller. Tournament state, VRF batching, knockout buybacks. Direct-funded VRF V2.5 consumer. |
| `MatchHook`         | V4 hook. Flat + dynamic volatility fee, anti-snipe, **match-lock surcharge** (50% on sells while a match is in flight). |
| `TeamToken`         | ERC20 per team, fixed 1B supply, `eliminated` flag             |
| `TeamTokenFactory`  | Deploys `TeamToken` instances                                  |
| `TeamSwapRouter`    | Buy / sell entry point                                         |
| `PrizePot`          | Accumulates ETH, distributes ETH to champion's holders pro-rata |
| `PredictionMarket`  | Parimutuel markets: MATCH_RESULT, GROUP_WINNER, WINNER         |
| `libraries/BracketLib` | Pure helpers: `sampleOutcome` (VRF → outcome), `groupRoundRobin`, `rankHigher` |
| `libraries/TeamLib`    | 3-letter team code ↔ bytes3                                  |

Deploy order:
1. `Deploy.s.sol` — factory, hook (CREATE2-mined), game (creates PrizePot internally), wiring
2. `DeployTeams1.s.sol` + `DeployTeams2.s.sol` — 24 teams each, with strengths + groupIds
3. `DeployRouter.s.sol`
4. `DeployPredictionMarket.s.sol`
5. `ScheduleAndStart.s.sol` — calls `scheduleGroupStage()` and `startGame()`

Required envs in `.env`: `PRIVATE_KEY`, `TREASURY` (optional), `WORLD_CUP_GAME` (after step 1).

### `packages/ponder/` — Indexer
- Indexes Base mainnet (8453) and Base Sepolia (84532) in one instance, every table carries `chainId`.
- Tables: `activity`, `teamToken`, `match`, `groupStanding`, `tokenTrade`, `holderBalance`, `predictionMarket`, `predictionBet`, `predictionOutcome`, `playerXp`, `xpEvent`
- REST API: `/teams`, `/standings?group=<id>`, `/matches?stage=<>`, `/match/:id`, `/upcoming-matches`, `/recent-trades`, `/leaderboard`, `/player-xp?address=`, `/holders?team=`, `/prediction-markets`, `/activity`, `/health`. All accept `?chain=<id|name>`.
- GraphQL at `/graphql` (and `/`).

Env vars per chain (set both for multi-chain): `PONDER_RPC_URL_BASE_SEPOLIA`, `PONDER_RPC_URL_BASE_MAINNET`, `SEPOLIA_GAME_ADDRESS`, `SEPOLIA_HOOK_ADDRESS`, `SEPOLIA_FACTORY_ADDRESS`, `SEPOLIA_ROUTER_ADDRESS`, `SEPOLIA_PREDICTION_MARKET_ADDRESS`, `SEPOLIA_START_BLOCK` (and matching `MAINNET_*`). Leave a chain's `*_START_BLOCK` blank to skip that chain entirely.

### `packages/shared/` — Shared code
- `contracts.js` — `buildContractsMap(env)` per-chain address resolution, ABI re-exports
- `teamSymbols.js` — 48-team metadata (name, flag emoji, color, groupId) + `hexToTeamCode` / `teamCodeToHex` helpers
- `graphql/queries.js` — Apollo queries (every one takes `$chainId: Int!`)
- `abis/` — generated from forge build artifacts

### `packages/app/` — Web app
- Next.js 15 App Router, React 18, Tailwind
- Path alias: `@/*` → `packages/app/`
- Env vars (`packages/app/.env.local`): `NEXT_PUBLIC_*_ADDRESS_{8453,84532}`, `NEXT_PUBLIC_DEFAULT_CHAIN_ID`, `NEXT_PUBLIC_RPC_URL_8453`, `NEXT_PUBLIC_RPC_URL_84532`, `NEXT_PUBLIC_PONDER_URL`, `NEXT_PUBLIC_WALLETCONNECT_PROJECT_ID`

Components:

| File                                       | Role                                                    |
|--------------------------------------------|----------------------------------------------------------|
| `app/layout.js`                            | Provider hierarchy (Theme → Web3 → Apollo → GameState)   |
| `app/page.js`                              | Bracket-centered three-pane layout                       |
| `components/providers/Web3Provider.js`     | Wagmi + RainbowKit                                      |
| `components/providers/GameStateContext.js` | Polls game contract state every 10s                     |
| `components/Bracket.js`                    | Full tournament bracket — groups + knockout columns     |
| `components/MatchCard.js`                  | Match display, win-probability bar (`winProbabilities`) |
| `components/GroupStandings.js`             | Group table sorted client-side by points/GD/GF          |
| `components/LiveMatchSimulation.js`        | Deterministic seeded animation from on-chain VRF outcome |
| `components/TokenTrading.js`               | Buy/sell with match-lock warning banner                 |
| `components/AdminPanel.js`                 | Keeper buttons (reverts unless wallet owns the game)    |

## Architecture

### Game flow
1. Owner registers 48 teams (each gets ERC20 + V4 pool with 7-position staircase liquidity)
2. `scheduleGroupStage()` enqueues 72 group matches
3. `startGame()` enables trading
4. Keeper calls `startMatchBatch([...])` — locks both teams' pool sells, requests one VRF word for the batch
5. VRF callback resolves each match deterministically from `keccak256(seed, matchId)`:
   - Group: update standings, no liquidity moves
   - Knockout: eliminate loser → 50/30/10/10 buyback flywheel
6. After 72 group matches → `finalizeGroupStage()` — sorts groups, picks 32 qualifiers, eliminates 16 (liquidity → PrizePot)
7. Knockout stages auto-advance via `_advanceStage()` once each round completes
8. Final match resolved → `TournamentFinished(champion)` → PrizePot finalized

### Match-lock fee precedence
In `MatchHook._getSwapFee`:
1. Buy → base fee only
2. Sell + anti-snipe active → 90% decaying to base over 5 min
3. Sell + match locked → `matchSellFeeBps` (default 50%)
4. Otherwise → base fee (flat + volatility dynamic)

### VRF
Direct-funded V2.5 wrapper, native ETH. Game holds an ETH reserve; each `startMatchBatch` consumes ~0.002-0.01 ETH. Owner can `cancelPendingBatch()` after `VRF_TIMEOUT = 1 hour` to fall back to `prevrandao` if the callback never fires.

### Bracket layout (R32)
After `finalizeGroupStage`:
- Slots 0–11: 12 group winners
- Slots 12–23: 12 runners-up
- Slots 24–31: 8 best 3rd-placed teams
- R32 pairings: slot i vs slot (31 − i) — mirror layout. Subsequent rounds use the same mirror against the previous round's winners.

Authentic 2026 FIFA bracket layout is an out-of-scope refinement; the current mirror seeding is functionally complete.

## Chains

| Chain        | Chain ID | PoolManager (V4)                              | VRF V2.5 Wrapper                              |
|--------------|----------|-----------------------------------------------|------------------------------------------------|
| Base Sepolia | 84532    | `0x05E73354cFDd6745C338b50BcFDfA3Aa6fA03408`  | `0x7a1BaC17Ccc5b313516C5E16fb24f7659aA5ebed`   |
| Base Mainnet | 8453     | `0x498581fF718922c3f8e6A244956aF099B2652b2b`  | `0xb0407dbe851f8318bd31404A49e658143C982F23`   |

Deploy scripts select the right address by `block.chainid`. Reset `deployNonce` in `Deploy.s.sol` when first deploying to a new chain (CREATE2 collisions are per-chain).
