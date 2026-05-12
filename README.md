# WorldCupPVP

Onchain simulated FIFA World Cup. Every team has an ERC20 token on Uniswap V4. Matches are simulated with Chainlink VRF + team strength ratings — favorites usually win, but underdogs can upset. Knockout losers get their liquidity removed; surviving teams' pools get bought back. Hold the champion's token at game over to claim ETH from the prize pot.

Architecturally a fork of [GlobalPVP](https://globalpvp.fun) — same Uniswap V4 hook + VRF + PrizePot RFV scaffolding, retargeted at a tournament bracket.

## Monorepo layout

```
packages/
  app/          — Next.js 15 web app (bracket UI + trading + live match sim)
  shared/       — Shared ABIs, contract addresses, GraphQL queries, team metadata
  contracts/    — Solidity smart contracts (Foundry, Uniswap V4 hook, Chainlink VRF V2.5)
  ponder/       — Ponder blockchain event indexer (GraphQL + REST on :42069)
```

## Quick start

```bash
yarn install
yarn build:contracts      # forge build
yarn test:contracts       # forge test  (17 tests passing)
yarn dev                  # Next.js dev server
yarn dev:ponder           # Ponder indexer (after deploying contracts and setting addresses)
```

Deploy to Base Sepolia:

```bash
cd packages/contracts
forge script script/Deploy.s.sol:Deploy \
  --rpc-url https://sepolia.base.org --broadcast -v
# ↳ writes addresses of TeamTokenFactory, MatchHook, WorldCupGame, PrizePot

export WORLD_CUP_GAME=<address from previous step>
forge script script/DeployTeams1.s.sol:DeployTeams1 \
  --rpc-url https://sepolia.base.org --broadcast -v
forge script script/DeployTeams2.s.sol:DeployTeams2 \
  --rpc-url https://sepolia.base.org --broadcast -v
forge script script/DeployRouter.s.sol:DeployRouter \
  --rpc-url https://sepolia.base.org --broadcast -v
forge script script/DeployPredictionMarket.s.sol:DeployPredictionMarket \
  --rpc-url https://sepolia.base.org --broadcast -v
forge script script/ScheduleAndStart.s.sol:ScheduleAndStart \
  --rpc-url https://sepolia.base.org --broadcast -v
```

## Game mechanics

### Tournament shape
- **48 teams** in 12 groups of 4 (FIFA 2026 format)
- **72 group matches** → 32 qualifiers (12 winners + 12 runners-up + 8 best 3rd-placed)
- **R32 → R16 → QF → SF → Final** = 31 more knockout matches
- Bottom 2 of each group are eliminated at end of group stage; their pool liquidity routes to PrizePot

### Match resolution
Outcomes are sampled from team strength ratings using Chainlink VRF V2.5 (native ETH funding).
- Bradley-Terry: `pA = sA / (sA + sB)`
- Group matches allow draws; draw probability shrinks as strength gap widens (35% for even matches, ≥5% floor)
- Knockouts have a binary outcome
- Multiple matches batched per VRF request; per-match seed is `keccak256(seed, matchId)`

### Trading during a match
While a team's match is in flight (between `startMatchBatch` and VRF settlement), its pool's sell side is taxed 50% (`MatchHook.matchSellFeeBps`). Buys remain free. The lock auto-clears when the match resolves; the hook also self-clears after `matchLockDuration` (default 30 minutes) to keep pools tradable if VRF ever stalls.

### Knockout buyback flywheel
When a knockout loser is eliminated:
- Liquidity removed → ETH reclaimed
- 50% buyback on winner (anti-snipe activated)
- 30% spread buyback on a random alive team
- 10% random buyback on another alive team
- 10% to treasury (PrizePot)

### Prize Pot / RFV
The hook routes 30% of every swap fee to the PrizePot. When the champion is determined, holders of that team's token can forfeit it to claim a proportional ETH share — the risk-free value backing the winning token.

### Prediction Markets
Parimutuel ETH markets over outcomes:
- `MATCH_RESULT` — bet teamA / teamB / draw (group only)
- `GROUP_WINNER` — bet the team that finishes 1st in a group
- `WINNER` — bet the tournament champion

3% of the losing pool routes to PrizePot, boosting the RFV.

## Chains

| Chain        | Chain ID | PoolManager                                | VRF V2.5 Wrapper                            |
|--------------|----------|--------------------------------------------|----------------------------------------------|
| Base Sepolia | 84532    | `0x05E73354cFDd6745C338b50BcFDfA3Aa6fA03408` | `0x7a1BaC17Ccc5b313516C5E16fb24f7659aA5ebed` |
| Base Mainnet | 8453     | `0x498581fF718922c3f8e6A244956aF099B2652b2b` | `0xb0407dbe851f8318bd31404A49e658143C982F23` |

## License

MIT — see `LICENSE`.
