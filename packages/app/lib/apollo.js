"use client";

import { useMemo } from "react";
import { ApolloClient, InMemoryCache, HttpLink, ApolloLink } from "@apollo/client/core";
import { ApolloProvider } from "@apollo/client/react";
import { useActiveChainId } from "@/lib/useContracts";
import { DEFAULT_CHAIN_ID } from "@/lib/contracts";

const PONDER_GRAPHQL_URL =
  process.env.NEXT_PUBLIC_PONDER_URL || "http://localhost:42069/graphql";

function chainIdLink(getChainId) {
  return new ApolloLink((operation, forward) => {
    if (operation.variables?.chainId == null) {
      operation.variables = { ...operation.variables, chainId: getChainId() };
    }
    return forward(operation);
  });
}

function buildClient(chainIdRef) {
  return new ApolloClient({
    link: ApolloLink.from([
      chainIdLink(() => chainIdRef.current ?? DEFAULT_CHAIN_ID),
      new HttpLink({ uri: PONDER_GRAPHQL_URL }),
    ]),
    cache: new InMemoryCache(),
    defaultOptions: { watchQuery: { fetchPolicy: "cache-and-network" } },
  });
}

export function PonderApolloProvider({ children }) {
  const chainId = useActiveChainId();

  const client = useMemo(() => {
    const ref = { current: chainId };
    const c = buildClient(ref);
    c.__chainIdRef = ref;
    return c;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  if (client.__chainIdRef) client.__chainIdRef.current = chainId;

  return <ApolloProvider client={client}>{children}</ApolloProvider>;
}
