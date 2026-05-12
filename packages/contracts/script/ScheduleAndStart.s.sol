// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {WorldCupGame} from "../src/WorldCupGame.sol";

contract ScheduleAndStart is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address game = vm.envAddress("WORLD_CUP_GAME");

        vm.startBroadcast(deployerPrivateKey);
        WorldCupGame(payable(game)).scheduleGroupStage();
        WorldCupGame(payable(game)).startGame();
        console.log("Group stage scheduled and game started");
        vm.stopBroadcast();
    }
}
