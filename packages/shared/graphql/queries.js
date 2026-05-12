import { gql } from "@apollo/client/core";

// Every query takes `$chainId: Int!` — the Apollo link injects the active
// chain id automatically so the same hook works against Sepolia or mainnet
// data without any per-component branching.

export const GET_ACTIVITY_FEED = gql`
  query GetActivityFeed($chainId: Int!, $limit: Int) {
    activitys(
      where: { chainId: $chainId }
      limit: $limit
      orderBy: "timestamp"
      orderDirection: "desc"
    ) {
      items {
        id
        chainId
        type
        timestamp
        blockNumber
        txHash
        actor
        teamCode
        ethAmount
        tokenAmount
        matchId
        stage
        outcome
        scoreA
        scoreB
        tokenAddress
        poolId
      }
    }
  }
`;

export const GET_TEAMS = gql`
  query GetTeams($chainId: Int!) {
    teamTokens(where: { chainId: $chainId }, limit: 64) {
      items {
        chainId
        code
        name
        symbol
        address
        strength
        groupId
        alive
        poolId
      }
    }
  }
`;

export const GET_GROUP_STANDINGS = gql`
  query GetGroupStandings($chainId: Int!, $groupId: Int) {
    groupStandings(
      where: { chainId: $chainId, groupId: $groupId }
      orderBy: "points"
      orderDirection: "desc"
    ) {
      items {
        chainId
        groupId
        code
        played
        points
        won
        drawn
        lost
        goalsFor
        goalsAgainst
        goalDiff
      }
    }
  }
`;

export const GET_MATCHES = gql`
  query GetMatches($chainId: Int!, $stage: String, $limit: Int) {
    matchs(
      where: { chainId: $chainId, stage: $stage }
      limit: $limit
      orderBy: "id"
      orderDirection: "asc"
    ) {
      items {
        chainId
        id
        stage
        teamA
        teamB
        outcome
        scoreA
        scoreB
        simulated
        vrfRequestId
        lockedUntil
        startedAt
        resolvedAt
        scheduledAt
      }
    }
  }
`;

export const GET_TEAM_TRADES = gql`
  query GetTeamTrades($chainId: Int!, $teamCode: String!, $limit: Int) {
    tokenTrades(
      where: { chainId: $chainId, teamCode: $teamCode }
      limit: $limit
      orderBy: "timestamp"
      orderDirection: "desc"
    ) {
      items {
        id
        chainId
        trader
        teamCode
        isBuy
        ethAmount
        tokenAmount
        timestamp
        txHash
      }
    }
  }
`;

export const GET_LEADERBOARD = gql`
  query GetLeaderboard($chainId: Int!, $limit: Int) {
    playerXps(
      where: { chainId: $chainId }
      limit: $limit
      orderBy: "totalXp"
      orderDirection: "desc"
    ) {
      items {
        chainId
        player
        totalXp
        tradeXp
        predictionXp
      }
    }
  }
`;

export const GET_TOP_HOLDERS = gql`
  query GetTopHolders($chainId: Int!, $teamCode: String!, $limit: Int) {
    holderBalances(
      where: { chainId: $chainId, teamCode: $teamCode, balance_gt: "0" }
      limit: $limit
      orderBy: "balance"
      orderDirection: "desc"
    ) {
      items {
        chainId
        holder
        tokenAddress
        teamCode
        balance
      }
    }
  }
`;

export const GET_PREDICTION_MARKETS = gql`
  query GetPredictionMarkets($chainId: Int!, $limit: Int) {
    predictionMarkets(
      where: { chainId: $chainId }
      limit: $limit
      orderBy: "createdAt"
      orderDirection: "desc"
    ) {
      items {
        chainId
        marketId
        kind
        refId
        resolved
        cancelled
        totalPool
        winningPoolGross
        distributablePot
        feeToPrizePot
        createdAt
        resolvedAt
      }
    }
  }
`;
