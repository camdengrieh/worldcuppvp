export const WorldCupGameAbi = [
  {
    "type": "constructor",
    "inputs": [
      {
        "name": "_poolManager",
        "type": "address",
        "internalType": "contract IPoolManager"
      },
      {
        "name": "_factory",
        "type": "address",
        "internalType": "contract TeamTokenFactory"
      },
      {
        "name": "_hook",
        "type": "address",
        "internalType": "contract MatchHook"
      },
      {
        "name": "_treasury",
        "type": "address",
        "internalType": "address"
      },
      {
        "name": "_vrfWrapper",
        "type": "address",
        "internalType": "address"
      }
    ],
    "stateMutability": "nonpayable"
  },
  {
    "type": "receive",
    "stateMutability": "payable"
  },
  {
    "type": "function",
    "name": "DYNAMIC_FEE_FLAG",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint24",
        "internalType": "uint24"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "GROUP_MATCHES",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint8",
        "internalType": "uint8"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "NUM_GROUPS",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint8",
        "internalType": "uint8"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "NUM_POSITIONS",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "NUM_TEAMS",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint8",
        "internalType": "uint8"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "R32_QUALIFIERS",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint8",
        "internalType": "uint8"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "TEAMS_PER_GROUP",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint8",
        "internalType": "uint8"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "TICK_SPACING",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "int24",
        "internalType": "int24"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "VRF_CALLBACK_GAS_LIMIT_MAX",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint32",
        "internalType": "uint32"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "VRF_TIMEOUT",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "activeVrfRequestId",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "aliveTeams",
    "inputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "outputs": [
      {
        "name": "",
        "type": "bytes3",
        "internalType": "bytes3"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "allTeams",
    "inputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "outputs": [
      {
        "name": "",
        "type": "bytes3",
        "internalType": "bytes3"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "batchInProgress",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "bool",
        "internalType": "bool"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "batchRegisterTeams",
    "inputs": [
      {
        "name": "names",
        "type": "string[]",
        "internalType": "string[]"
      },
      {
        "name": "symbols",
        "type": "string[]",
        "internalType": "string[]"
      },
      {
        "name": "teamCodes",
        "type": "string[]",
        "internalType": "string[]"
      },
      {
        "name": "strengths",
        "type": "uint16[]",
        "internalType": "uint16[]"
      },
      {
        "name": "groupIds",
        "type": "uint8[]",
        "internalType": "uint8[]"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "cancelPendingBatch",
    "inputs": [],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "champion",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "bytes3",
        "internalType": "bytes3"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "currentStage",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint8",
        "internalType": "enum WorldCupGame.Stage"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "currentStageMatchesResolved",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint8",
        "internalType": "uint8"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "factory",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "address",
        "internalType": "contract TeamTokenFactory"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "finalizeGroupStage",
    "inputs": [],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "gameOver",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "bool",
        "internalType": "bool"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "gameStarted",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "bool",
        "internalType": "bool"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "getAliveTeams",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "bytes3[]",
        "internalType": "bytes3[]"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "getAllTeams",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "bytes3[]",
        "internalType": "bytes3[]"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "getBalance",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "getGroupStanding",
    "inputs": [
      {
        "name": "groupId",
        "type": "uint8",
        "internalType": "uint8"
      },
      {
        "name": "slot",
        "type": "uint8",
        "internalType": "uint8"
      }
    ],
    "outputs": [
      {
        "name": "",
        "type": "tuple",
        "internalType": "struct WorldCupGame.GroupStanding",
        "components": [
          {
            "name": "code",
            "type": "bytes3",
            "internalType": "bytes3"
          },
          {
            "name": "points",
            "type": "uint8",
            "internalType": "uint8"
          },
          {
            "name": "played",
            "type": "uint8",
            "internalType": "uint8"
          },
          {
            "name": "goalDiff",
            "type": "int16",
            "internalType": "int16"
          },
          {
            "name": "goalsFor",
            "type": "uint16",
            "internalType": "uint16"
          }
        ]
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "getLinkToken",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "address",
        "internalType": "contract LinkTokenInterface"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "getMarketCap",
    "inputs": [
      {
        "name": "code",
        "type": "bytes3",
        "internalType": "bytes3"
      }
    ],
    "outputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "getPendingMatchIds",
    "inputs": [
      {
        "name": "requestId",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "outputs": [
      {
        "name": "",
        "type": "uint16[]",
        "internalType": "uint16[]"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "getTokenPriceInETH",
    "inputs": [
      {
        "name": "code",
        "type": "bytes3",
        "internalType": "bytes3"
      }
    ],
    "outputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "groupMatchesResolved",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "groupStageFinalized",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "bool",
        "internalType": "bool"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "hook",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "address",
        "internalType": "contract MatchHook"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "i_vrfV2PlusWrapper",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "address",
        "internalType": "contract IVRFV2PlusWrapper"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "lastScheduledMatchId",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "matchLockDuration",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "matches",
    "inputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "outputs": [
      {
        "name": "id",
        "type": "uint16",
        "internalType": "uint16"
      },
      {
        "name": "stage",
        "type": "uint8",
        "internalType": "enum WorldCupGame.Stage"
      },
      {
        "name": "teamA",
        "type": "bytes3",
        "internalType": "bytes3"
      },
      {
        "name": "teamB",
        "type": "bytes3",
        "internalType": "bytes3"
      },
      {
        "name": "outcome",
        "type": "uint8",
        "internalType": "enum BracketLib.Outcome"
      },
      {
        "name": "scoreA",
        "type": "uint8",
        "internalType": "uint8"
      },
      {
        "name": "scoreB",
        "type": "uint8",
        "internalType": "uint8"
      },
      {
        "name": "simulated",
        "type": "bool",
        "internalType": "bool"
      },
      {
        "name": "startedAt",
        "type": "uint64",
        "internalType": "uint64"
      },
      {
        "name": "resolvedAt",
        "type": "uint64",
        "internalType": "uint64"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "nextMatchId",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "owner",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "address",
        "internalType": "address"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "phase",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint8",
        "internalType": "enum WorldCupGame.Phase"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "poolManager",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "address",
        "internalType": "contract IPoolManager"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "prizePot",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "address",
        "internalType": "contract PrizePot"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "randomBuybackBps",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "rawFulfillRandomWords",
    "inputs": [
      {
        "name": "_requestId",
        "type": "uint256",
        "internalType": "uint256"
      },
      {
        "name": "_randomWords",
        "type": "uint256[]",
        "internalType": "uint256[]"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "registerTeam",
    "inputs": [
      {
        "name": "name",
        "type": "string",
        "internalType": "string"
      },
      {
        "name": "symbol",
        "type": "string",
        "internalType": "string"
      },
      {
        "name": "teamCode",
        "type": "string",
        "internalType": "string"
      },
      {
        "name": "strength",
        "type": "uint16",
        "internalType": "uint16"
      },
      {
        "name": "groupId",
        "type": "uint8",
        "internalType": "uint8"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "renounceOwnership",
    "inputs": [],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "scheduleGroupStage",
    "inputs": [],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "setBuybackSplit",
    "inputs": [
      {
        "name": "_winner",
        "type": "uint16",
        "internalType": "uint16"
      },
      {
        "name": "_spread",
        "type": "uint16",
        "internalType": "uint16"
      },
      {
        "name": "_random",
        "type": "uint16",
        "internalType": "uint16"
      },
      {
        "name": "_treasury",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "setMatchLockDuration",
    "inputs": [
      {
        "name": "_seconds",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "setStrength",
    "inputs": [
      {
        "name": "code",
        "type": "bytes3",
        "internalType": "bytes3"
      },
      {
        "name": "strength",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "setTreasury",
    "inputs": [
      {
        "name": "_treasury",
        "type": "address",
        "internalType": "address"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "setVrfCallbackGasLimit",
    "inputs": [
      {
        "name": "_gasLimit",
        "type": "uint32",
        "internalType": "uint32"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "setVrfRequestConfirmations",
    "inputs": [
      {
        "name": "_confirmations",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "spreadBuybackBps",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "startGame",
    "inputs": [],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "startMatchBatch",
    "inputs": [
      {
        "name": "matchIds",
        "type": "uint16[]",
        "internalType": "uint16[]"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "teamPools",
    "inputs": [
      {
        "name": "",
        "type": "bytes3",
        "internalType": "bytes3"
      }
    ],
    "outputs": [
      {
        "name": "currency0",
        "type": "address",
        "internalType": "Currency"
      },
      {
        "name": "currency1",
        "type": "address",
        "internalType": "Currency"
      },
      {
        "name": "fee",
        "type": "uint24",
        "internalType": "uint24"
      },
      {
        "name": "tickSpacing",
        "type": "int24",
        "internalType": "int24"
      },
      {
        "name": "hooks",
        "type": "address",
        "internalType": "contract IHooks"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "teams",
    "inputs": [
      {
        "name": "",
        "type": "bytes3",
        "internalType": "bytes3"
      }
    ],
    "outputs": [
      {
        "name": "code",
        "type": "bytes3",
        "internalType": "bytes3"
      },
      {
        "name": "strength",
        "type": "uint16",
        "internalType": "uint16"
      },
      {
        "name": "groupId",
        "type": "uint8",
        "internalType": "uint8"
      },
      {
        "name": "groupSlot",
        "type": "uint8",
        "internalType": "uint8"
      },
      {
        "name": "alive",
        "type": "bool",
        "internalType": "bool"
      },
      {
        "name": "registered",
        "type": "bool",
        "internalType": "bool"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "transferOwnership",
    "inputs": [
      {
        "name": "newOwner",
        "type": "address",
        "internalType": "address"
      }
    ],
    "outputs": [],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "treasury",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "address",
        "internalType": "address"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "treasuryBps",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "unlockCallback",
    "inputs": [
      {
        "name": "data",
        "type": "bytes",
        "internalType": "bytes"
      }
    ],
    "outputs": [
      {
        "name": "",
        "type": "bytes",
        "internalType": "bytes"
      }
    ],
    "stateMutability": "nonpayable"
  },
  {
    "type": "function",
    "name": "vrfCallbackGasLimit",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint32",
        "internalType": "uint32"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "vrfRequestConfirmations",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "vrfRequestTimestamp",
    "inputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "outputs": [
      {
        "name": "",
        "type": "uint256",
        "internalType": "uint256"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "function",
    "name": "winnerBuybackBps",
    "inputs": [],
    "outputs": [
      {
        "name": "",
        "type": "uint16",
        "internalType": "uint16"
      }
    ],
    "stateMutability": "view"
  },
  {
    "type": "event",
    "name": "BatchCancelled",
    "inputs": [
      {
        "name": "requestId",
        "type": "uint256",
        "indexed": false,
        "internalType": "uint256"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "BuybackExecuted",
    "inputs": [
      {
        "name": "code",
        "type": "bytes3",
        "indexed": true,
        "internalType": "bytes3"
      },
      {
        "name": "ethAmount",
        "type": "uint256",
        "indexed": false,
        "internalType": "uint256"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "GameStarted",
    "inputs": [
      {
        "name": "startedAt",
        "type": "uint64",
        "indexed": false,
        "internalType": "uint64"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "GroupStageFinalized",
    "inputs": [
      {
        "name": "qualifiers",
        "type": "bytes3[]",
        "indexed": false,
        "internalType": "bytes3[]"
      },
      {
        "name": "eliminated",
        "type": "bytes3[]",
        "indexed": false,
        "internalType": "bytes3[]"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "MatchResolved",
    "inputs": [
      {
        "name": "matchId",
        "type": "uint16",
        "indexed": true,
        "internalType": "uint16"
      },
      {
        "name": "stage",
        "type": "uint8",
        "indexed": true,
        "internalType": "enum WorldCupGame.Stage"
      },
      {
        "name": "teamA",
        "type": "bytes3",
        "indexed": false,
        "internalType": "bytes3"
      },
      {
        "name": "teamB",
        "type": "bytes3",
        "indexed": false,
        "internalType": "bytes3"
      },
      {
        "name": "outcome",
        "type": "uint8",
        "indexed": false,
        "internalType": "enum BracketLib.Outcome"
      },
      {
        "name": "scoreA",
        "type": "uint8",
        "indexed": false,
        "internalType": "uint8"
      },
      {
        "name": "scoreB",
        "type": "uint8",
        "indexed": false,
        "internalType": "uint8"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "MatchScheduled",
    "inputs": [
      {
        "name": "matchId",
        "type": "uint16",
        "indexed": true,
        "internalType": "uint16"
      },
      {
        "name": "stage",
        "type": "uint8",
        "indexed": true,
        "internalType": "enum WorldCupGame.Stage"
      },
      {
        "name": "teamA",
        "type": "bytes3",
        "indexed": false,
        "internalType": "bytes3"
      },
      {
        "name": "teamB",
        "type": "bytes3",
        "indexed": false,
        "internalType": "bytes3"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "MatchStarted",
    "inputs": [
      {
        "name": "matchId",
        "type": "uint16",
        "indexed": true,
        "internalType": "uint16"
      },
      {
        "name": "vrfRequestId",
        "type": "uint256",
        "indexed": false,
        "internalType": "uint256"
      },
      {
        "name": "lockedUntil",
        "type": "uint64",
        "indexed": false,
        "internalType": "uint64"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "OwnershipTransferred",
    "inputs": [
      {
        "name": "previousOwner",
        "type": "address",
        "indexed": true,
        "internalType": "address"
      },
      {
        "name": "newOwner",
        "type": "address",
        "indexed": true,
        "internalType": "address"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "ParameterUpdated",
    "inputs": [
      {
        "name": "name",
        "type": "string",
        "indexed": false,
        "internalType": "string"
      },
      {
        "name": "value",
        "type": "uint256",
        "indexed": false,
        "internalType": "uint256"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "StageScheduled",
    "inputs": [
      {
        "name": "stage",
        "type": "uint8",
        "indexed": true,
        "internalType": "enum WorldCupGame.Stage"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "TeamEliminated",
    "inputs": [
      {
        "name": "code",
        "type": "bytes3",
        "indexed": true,
        "internalType": "bytes3"
      },
      {
        "name": "matchId",
        "type": "uint16",
        "indexed": false,
        "internalType": "uint16"
      },
      {
        "name": "stage",
        "type": "uint8",
        "indexed": false,
        "internalType": "enum WorldCupGame.Stage"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "TeamRegistered",
    "inputs": [
      {
        "name": "code",
        "type": "bytes3",
        "indexed": true,
        "internalType": "bytes3"
      },
      {
        "name": "token",
        "type": "address",
        "indexed": false,
        "internalType": "address"
      },
      {
        "name": "poolId",
        "type": "bytes32",
        "indexed": false,
        "internalType": "PoolId"
      },
      {
        "name": "groupId",
        "type": "uint8",
        "indexed": false,
        "internalType": "uint8"
      },
      {
        "name": "strength",
        "type": "uint16",
        "indexed": false,
        "internalType": "uint16"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "TournamentFinished",
    "inputs": [
      {
        "name": "champion",
        "type": "bytes3",
        "indexed": true,
        "internalType": "bytes3"
      },
      {
        "name": "prizePot",
        "type": "address",
        "indexed": false,
        "internalType": "address"
      },
      {
        "name": "potBalance",
        "type": "uint256",
        "indexed": false,
        "internalType": "uint256"
      }
    ],
    "anonymous": false
  },
  {
    "type": "event",
    "name": "TreasuryTransferFailed",
    "inputs": [
      {
        "name": "treasury",
        "type": "address",
        "indexed": false,
        "internalType": "address"
      },
      {
        "name": "amount",
        "type": "uint256",
        "indexed": false,
        "internalType": "uint256"
      }
    ],
    "anonymous": false
  },
  {
    "type": "error",
    "name": "AlreadyRegistered",
    "inputs": []
  },
  {
    "type": "error",
    "name": "BatchInProgress",
    "inputs": []
  },
  {
    "type": "error",
    "name": "EmptyBatch",
    "inputs": []
  },
  {
    "type": "error",
    "name": "GameAlreadyStarted",
    "inputs": []
  },
  {
    "type": "error",
    "name": "GameIsOver",
    "inputs": []
  },
  {
    "type": "error",
    "name": "GameNotStarted",
    "inputs": []
  },
  {
    "type": "error",
    "name": "GroupStageAlreadyFinalized",
    "inputs": []
  },
  {
    "type": "error",
    "name": "GroupStageNotComplete",
    "inputs": []
  },
  {
    "type": "error",
    "name": "InvalidBps",
    "inputs": []
  },
  {
    "type": "error",
    "name": "InvalidGroup",
    "inputs": []
  },
  {
    "type": "error",
    "name": "InvalidStrength",
    "inputs": []
  },
  {
    "type": "error",
    "name": "MatchAlreadySimulated",
    "inputs": []
  },
  {
    "type": "error",
    "name": "MatchNotReady",
    "inputs": []
  },
  {
    "type": "error",
    "name": "MatchUnknown",
    "inputs": []
  },
  {
    "type": "error",
    "name": "NoBatchInProgress",
    "inputs": []
  },
  {
    "type": "error",
    "name": "OnlyPoolManager",
    "inputs": []
  },
  {
    "type": "error",
    "name": "OnlyVRFWrapperCanFulfill",
    "inputs": [
      {
        "name": "have",
        "type": "address",
        "internalType": "address"
      },
      {
        "name": "want",
        "type": "address",
        "internalType": "address"
      }
    ]
  },
  {
    "type": "error",
    "name": "OwnableInvalidOwner",
    "inputs": [
      {
        "name": "owner",
        "type": "address",
        "internalType": "address"
      }
    ]
  },
  {
    "type": "error",
    "name": "OwnableUnauthorizedAccount",
    "inputs": [
      {
        "name": "account",
        "type": "address",
        "internalType": "address"
      }
    ]
  },
  {
    "type": "error",
    "name": "TooManyTeams",
    "inputs": []
  },
  {
    "type": "error",
    "name": "UnknownTeam",
    "inputs": []
  },
  {
    "type": "error",
    "name": "UnknownVrfRequest",
    "inputs": []
  },
  {
    "type": "error",
    "name": "VrfCallbackGasLimitTooHigh",
    "inputs": [
      {
        "name": "provided",
        "type": "uint32",
        "internalType": "uint32"
      },
      {
        "name": "max",
        "type": "uint32",
        "internalType": "uint32"
      }
    ]
  },
  {
    "type": "error",
    "name": "VrfRequestConfirmationsOutOfRange",
    "inputs": [
      {
        "name": "provided",
        "type": "uint16",
        "internalType": "uint16"
      }
    ]
  },
  {
    "type": "error",
    "name": "VrfTimeoutNotReached",
    "inputs": []
  },
  {
    "type": "error",
    "name": "WrongPhase",
    "inputs": []
  }
] as const;
