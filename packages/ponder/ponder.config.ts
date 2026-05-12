import { createConfig, factory, loadBalance, rateLimit } from "ponder";
import { http } from "viem";

import { WorldCupGameAbi } from "./abis/WorldCupGameAbi";
import { MatchHookAbi } from "./abis/MatchHookAbi";
import { TeamTokenFactoryAbi } from "./abis/TeamTokenFactoryAbi";
import { TeamTokenAbi } from "./abis/TeamTokenAbi";
import { TeamSwapRouterAbi } from "./abis/TeamSwapRouterAbi";
import { PredictionMarketAbi } from "./abis/PredictionMarketAbi";
import { PoolManagerAbi } from "./abis/PoolManagerAbi";

const DEFAULT_RPS = 8;

function parseRpcEntries(raw: string | undefined, fallback: string) {
  return (raw ?? fallback)
    .split(",")
    .map((entry) => entry.trim())
    .filter(Boolean)
    .map((entry) => {
      const [url, rpsRaw] = entry.split("|");
      const rps = Number(rpsRaw);
      return {
        url: url.trim(),
        requestsPerSecond: Number.isFinite(rps) && rps > 0 ? rps : DEFAULT_RPS,
      };
    });
}

function buildRpc(raw: string | undefined, fallback: string) {
  const entries = parseRpcEntries(raw, fallback);
  const transports = entries.map(({ url, requestsPerSecond }) =>
    rateLimit(http(url), { requestsPerSecond }),
  );
  return transports.length > 1 ? loadBalance(transports) : transports[0];
}

const sepoliaRpc = buildRpc(
  process.env.PONDER_RPC_URL_BASE_SEPOLIA,
  "https://sepolia.base.org",
);

const mainnetRpc = buildRpc(
  process.env.PONDER_RPC_URL_BASE_MAINNET,
  "https://mainnet.base.org",
);

const SEPOLIA_GAME_ADDRESS = process.env.SEPOLIA_GAME_ADDRESS as `0x${string}` | undefined;
const SEPOLIA_HOOK_ADDRESS = process.env.SEPOLIA_HOOK_ADDRESS as `0x${string}` | undefined;
const SEPOLIA_FACTORY_ADDRESS = process.env.SEPOLIA_FACTORY_ADDRESS as `0x${string}` | undefined;
const SEPOLIA_ROUTER_ADDRESS = process.env.SEPOLIA_ROUTER_ADDRESS as `0x${string}` | undefined;
const SEPOLIA_PREDICTION_MARKET_ADDRESS = process.env.SEPOLIA_PREDICTION_MARKET_ADDRESS as
  | `0x${string}`
  | undefined;
const SEPOLIA_POOL_MANAGER_ADDRESS =
  (process.env.SEPOLIA_POOL_MANAGER_ADDRESS as `0x${string}`) ??
  "0x05E73354cFDd6745C338b50BcFDfA3Aa6fA03408";
const SEPOLIA_START_BLOCK = process.env.SEPOLIA_START_BLOCK
  ? Number(process.env.SEPOLIA_START_BLOCK)
  : undefined;

const MAINNET_GAME_ADDRESS = process.env.MAINNET_GAME_ADDRESS as `0x${string}` | undefined;
const MAINNET_HOOK_ADDRESS = process.env.MAINNET_HOOK_ADDRESS as `0x${string}` | undefined;
const MAINNET_FACTORY_ADDRESS = process.env.MAINNET_FACTORY_ADDRESS as `0x${string}` | undefined;
const MAINNET_ROUTER_ADDRESS = process.env.MAINNET_ROUTER_ADDRESS as `0x${string}` | undefined;
const MAINNET_PREDICTION_MARKET_ADDRESS = process.env.MAINNET_PREDICTION_MARKET_ADDRESS as
  | `0x${string}`
  | undefined;
const MAINNET_POOL_MANAGER_ADDRESS =
  (process.env.MAINNET_POOL_MANAGER_ADDRESS as `0x${string}`) ??
  "0x498581fF718922c3f8e6A244956aF099B2652b2b";
const MAINNET_START_BLOCK = process.env.MAINNET_START_BLOCK
  ? Number(process.env.MAINNET_START_BLOCK)
  : undefined;

function chainEntry<A extends `0x${string}`>(
  address: A | undefined,
  startBlock: number | undefined,
) {
  if (!address || startBlock === undefined) return undefined;
  return { address, startBlock };
}

function withChains<T extends Record<string, unknown>>(entries: T): T {
  const filtered = Object.fromEntries(
    Object.entries(entries).filter(([, v]) => v !== undefined),
  );
  return filtered as T;
}

export default createConfig({
  chains: {
    baseSepolia: { id: 84532, rpc: sepoliaRpc, ethGetLogsBlockRange: 10 },
    baseMainnet: { id: 8453, rpc: mainnetRpc, ethGetLogsBlockRange: 10 },
  },
  contracts: {
    WorldCupGame: {
      abi: WorldCupGameAbi,
      chain: withChains({
        baseSepolia: chainEntry(SEPOLIA_GAME_ADDRESS, SEPOLIA_START_BLOCK),
        baseMainnet: chainEntry(MAINNET_GAME_ADDRESS, MAINNET_START_BLOCK),
      }),
    },
    MatchHook: {
      abi: MatchHookAbi,
      chain: withChains({
        baseSepolia: chainEntry(SEPOLIA_HOOK_ADDRESS, SEPOLIA_START_BLOCK),
        baseMainnet: chainEntry(MAINNET_HOOK_ADDRESS, MAINNET_START_BLOCK),
      }),
    },
    TeamSwapRouter: {
      abi: TeamSwapRouterAbi,
      chain: withChains({
        baseSepolia: chainEntry(SEPOLIA_ROUTER_ADDRESS, SEPOLIA_START_BLOCK),
        baseMainnet: chainEntry(MAINNET_ROUTER_ADDRESS, MAINNET_START_BLOCK),
      }),
    },
    TeamToken: {
      abi: TeamTokenAbi,
      chain: withChains({
        baseSepolia:
          SEPOLIA_FACTORY_ADDRESS && SEPOLIA_START_BLOCK !== undefined
            ? {
                address: factory({
                  address: SEPOLIA_FACTORY_ADDRESS,
                  event: TeamTokenFactoryAbi.find(
                    (e: any) => e.type === "event" && e.name === "TeamTokenDeployed",
                  )!,
                  parameter: "token",
                }),
                startBlock: SEPOLIA_START_BLOCK,
              }
            : undefined,
        baseMainnet:
          MAINNET_FACTORY_ADDRESS && MAINNET_START_BLOCK !== undefined
            ? {
                address: factory({
                  address: MAINNET_FACTORY_ADDRESS,
                  event: TeamTokenFactoryAbi.find(
                    (e: any) => e.type === "event" && e.name === "TeamTokenDeployed",
                  )!,
                  parameter: "token",
                }),
                startBlock: MAINNET_START_BLOCK,
              }
            : undefined,
      }),
    },
    PredictionMarket: {
      abi: PredictionMarketAbi,
      chain: withChains({
        baseSepolia: chainEntry(SEPOLIA_PREDICTION_MARKET_ADDRESS, SEPOLIA_START_BLOCK),
        baseMainnet: chainEntry(MAINNET_PREDICTION_MARKET_ADDRESS, MAINNET_START_BLOCK),
      }),
    },
    // Indexed globally; handler filters by poolTeam mapping so we only react
    // to swaps on team pools, regardless of which router triggered them.
    PoolManager: {
      abi: PoolManagerAbi,
      chain: withChains({
        baseSepolia:
          SEPOLIA_START_BLOCK !== undefined
            ? { address: SEPOLIA_POOL_MANAGER_ADDRESS, startBlock: SEPOLIA_START_BLOCK }
            : undefined,
        baseMainnet:
          MAINNET_START_BLOCK !== undefined
            ? { address: MAINNET_POOL_MANAGER_ADDRESS, startBlock: MAINNET_START_BLOCK }
            : undefined,
      }),
    },
  },
});
