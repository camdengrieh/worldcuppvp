import { WorldCupGameAbi } from "./abis/WorldCupGameAbi.js";
import { MatchHookAbi } from "./abis/MatchHookAbi.js";
import { TeamTokenAbi } from "./abis/TeamTokenAbi.js";
import { TeamTokenFactoryAbi } from "./abis/TeamTokenFactoryAbi.js";
import { TeamSwapRouterAbi } from "./abis/TeamSwapRouterAbi.js";
import { PrizePotAbi } from "./abis/PrizePotAbi.js";
import { PredictionMarketAbi } from "./abis/PredictionMarketAbi.js";

export const BASE_MAINNET_CHAIN_ID = 8453;
export const BASE_SEPOLIA_CHAIN_ID = 84532;
export const SUPPORTED_CHAIN_IDS = [BASE_MAINNET_CHAIN_ID, BASE_SEPOLIA_CHAIN_ID];

/// Default chain when nothing is connected.
export const DEFAULT_CHAIN_ID = BASE_MAINNET_CHAIN_ID;

const ZERO_ADDRESS = "0x0000000000000000000000000000000000000000";

const CONTRACT_KEYS = [
  ["poolManager", "POOL_MANAGER_ADDRESS"],
  ["worldCupGame", "WORLD_CUP_GAME_ADDRESS"],
  ["hook", "HOOK_ADDRESS"],
  ["factory", "FACTORY_ADDRESS"],
  ["swapRouter", "SWAP_ROUTER_ADDRESS"],
  ["prizePot", "PRIZE_POT_ADDRESS"],
  ["predictionMarket", "PREDICTION_MARKET_ADDRESS"],
];

export function buildContractsForChain(env = {}, chainId = DEFAULT_CHAIN_ID) {
  const suffix = `_${chainId}`;
  const out = {};
  for (const [outKey, envKey] of CONTRACT_KEYS) {
    out[outKey] = env[`${envKey}${suffix}`] || ZERO_ADDRESS;
  }
  return out;
}

export function buildContractsMap(env = {}) {
  const map = {};
  for (const id of SUPPORTED_CHAIN_IDS) map[id] = buildContractsForChain(env, id);
  return map;
}

export {
  WorldCupGameAbi,
  MatchHookAbi,
  TeamTokenAbi,
  TeamTokenFactoryAbi,
  TeamSwapRouterAbi,
  PrizePotAbi,
  PredictionMarketAbi,
};

// Stage labels exposed for UI display + filter dropdowns.
export const STAGE_LABELS = ["GROUP", "R32", "R16", "QF", "SF", "FINAL"];

// Group letter labels (A..L for 12 groups).
export const GROUP_LETTERS = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L"];
