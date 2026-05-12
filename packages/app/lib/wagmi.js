"use client";

import { connectorsForWallets } from "@rainbow-me/rainbowkit";
import {
  coinbaseWallet,
  injectedWallet,
  metaMaskWallet,
  rainbowWallet,
  safeWallet,
  walletConnectWallet,
} from "@rainbow-me/rainbowkit/wallets";
import { cookieStorage, createConfig, createStorage, http } from "wagmi";
import { fallback } from "viem";
import { base, baseSepolia } from "wagmi/chains";

const APP_NAME = "WorldCupPVP";
const PROJECT_ID =
  process.env.NEXT_PUBLIC_WALLETCONNECT_PROJECT_ID || "00000000000000000000000000000000";

const mainnetRpc = process.env.NEXT_PUBLIC_RPC_URL_8453;
const sepoliaRpc = process.env.NEXT_PUBLIC_RPC_URL_84532;

function buildTransport(httpUrl, tenderlyUrl) {
  const transports = [];
  if (tenderlyUrl) transports.push(http(tenderlyUrl));
  if (httpUrl) transports.push(http(httpUrl));
  return transports.length === 1 ? transports[0] : fallback(transports);
}

const chains = [base, baseSepolia];

const rainbowKitConnectors = connectorsForWallets(
  [
    {
      groupName: "Popular",
      wallets: [injectedWallet, coinbaseWallet, rainbowWallet, metaMaskWallet, safeWallet, walletConnectWallet],
    },
  ],
  { projectId: PROJECT_ID, appName: APP_NAME },
);

export const config = createConfig({
  chains,
  connectors: rainbowKitConnectors,
  transports: {
    [base.id]: buildTransport(mainnetRpc, "https://base.gateway.tenderly.co"),
    [baseSepolia.id]: buildTransport(sepoliaRpc, "https://base-sepolia.gateway.tenderly.co"),
  },
  storage: createStorage({ storage: cookieStorage }),
  ssr: true,
});
