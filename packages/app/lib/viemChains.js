import { base, baseSepolia } from "viem/chains";

const BY_ID = {
  [base.id]: base,
  [baseSepolia.id]: baseSepolia,
};

export function getViemChain(chainId) {
  return BY_ID[chainId] ?? base;
}
