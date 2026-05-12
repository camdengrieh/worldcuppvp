// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {PredictionMarket} from "../src/PredictionMarket.sol";
import {WorldCupGame} from "../src/WorldCupGame.sol";

contract DeployPredictionMarket is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address game = vm.envAddress("WORLD_CUP_GAME");

        vm.startBroadcast(deployerPrivateKey);
        address prizePot = address(WorldCupGame(payable(game)).prizePot());
        PredictionMarket pm = new PredictionMarket(game, payable(prizePot));
        console.log("PredictionMarket:", address(pm));
        vm.stopBroadcast();
    }
}
