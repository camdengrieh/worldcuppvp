// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {TeamSwapRouter} from "../src/TeamSwapRouter.sol";
import {WorldCupGame} from "../src/WorldCupGame.sol";

contract DeployRouter is Script {
    address constant POOL_MANAGER_SEPOLIA = 0x05E73354cFDd6745C338b50BcFDfA3Aa6fA03408;
    address constant POOL_MANAGER_MAINNET = 0x498581fF718922c3f8e6A244956aF099B2652b2b;

    function _poolManager() internal view returns (address pm) {
        if (block.chainid == 8453) pm = POOL_MANAGER_MAINNET;
        else if (block.chainid == 84532) pm = POOL_MANAGER_SEPOLIA;
        else revert("DeployRouter: unsupported chain");
        require(pm != address(0), "DeployRouter: PoolManager not configured for this chain");
    }

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address game = vm.envAddress("WORLD_CUP_GAME");
        address POOL_MANAGER = _poolManager();

        vm.startBroadcast(deployerPrivateKey);
        TeamSwapRouter router = new TeamSwapRouter(IPoolManager(POOL_MANAGER), WorldCupGame(payable(game)));
        console.log("TeamSwapRouter:", address(router));
        vm.stopBroadcast();
    }
}
