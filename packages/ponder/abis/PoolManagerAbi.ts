// Minimal Uniswap V4 PoolManager ABI — only the Swap event.
//
// Indexed globally on Base; the handler filters in-process against
// poolCountry to keep only swaps on NukeGame country pools. Other event
// types (Initialize, ModifyLiquidity, Donate, etc.) are intentionally
// omitted — we don't need them and parsing them is wasted work.
export const PoolManagerAbi = [
  {
    type: "event",
    name: "Swap",
    inputs: [
      { name: "id", type: "bytes32", indexed: true },
      { name: "sender", type: "address", indexed: true },
      { name: "amount0", type: "int128", indexed: false },
      { name: "amount1", type: "int128", indexed: false },
      { name: "sqrtPriceX96", type: "uint160", indexed: false },
      { name: "liquidity", type: "uint128", indexed: false },
      { name: "tick", type: "int24", indexed: false },
      { name: "fee", type: "uint24", indexed: false },
    ],
    anonymous: false,
  },
] as const;
