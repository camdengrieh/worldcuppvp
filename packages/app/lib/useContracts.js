"use client";

import { useChainId } from "wagmi";
import { DEFAULT_CHAIN_ID, SUPPORTED_CHAIN_IDS, getContracts } from "./contracts";

const ENV_DEFAULT = process.env.NEXT_PUBLIC_DEFAULT_CHAIN_ID
  ? Number(process.env.NEXT_PUBLIC_DEFAULT_CHAIN_ID)
  : DEFAULT_CHAIN_ID;

export function useActiveChainId() {
  const wagmiChainId = useChainId();
  return SUPPORTED_CHAIN_IDS.includes(wagmiChainId) ? wagmiChainId : ENV_DEFAULT;
}

export function useContracts() {
  return getContracts(useActiveChainId());
}
