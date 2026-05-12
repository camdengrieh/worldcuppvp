import "./globals.css";
import { headers } from "next/headers";
import { cookieToInitialState } from "wagmi";
import { GeistSans } from "geist/font/sans";
import { ThemeProvider } from "next-themes";
import { Web3Provider } from "@/components/providers/Web3Provider";
import { GameStateProvider } from "@/components/providers/GameStateContext";
import { config as wagmiConfig } from "@/lib/wagmi";
import { PonderApolloProvider } from "@/lib/apollo";

export const viewport = {
  width: "device-width",
  initialScale: 1,
  maximumScale: 1,
  userScalable: false,
  themeColor: "#0b0d18",
};

export const metadata = {
  title: "WorldCupPVP — Onchain World Cup",
  description:
    "Every team has a token. Simulated matches resolve via Chainlink VRF + team strength ratings. Hold the champion's coin to claim ETH from the prize pot.",
};

export default async function RootLayout({ children }) {
  const initialState = cookieToInitialState(
    wagmiConfig,
    (await headers()).get("cookie"),
  );

  return (
    <html lang="en" className={GeistSans.className} suppressHydrationWarning>
      <body>
        <ThemeProvider attribute="class" defaultTheme="dark" enableSystem={false}>
          <Web3Provider initialState={initialState}>
            <PonderApolloProvider>
              <GameStateProvider>{children}</GameStateProvider>
            </PonderApolloProvider>
          </Web3Provider>
        </ThemeProvider>
      </body>
    </html>
  );
}
