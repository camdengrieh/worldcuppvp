// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {Hooks} from "@uniswap/v4-core/src/libraries/Hooks.sol";

import {TeamTokenFactory} from "../src/TeamTokenFactory.sol";
import {MatchHook} from "../src/MatchHook.sol";
import {WorldCupGame} from "../src/WorldCupGame.sol";
import {HookMiner} from "../test/helpers/HookMiner.sol";

/// @title Deploy
/// @notice WorldCupPVP deployment: TeamTokenFactory → MatchHook → WorldCupGame → wire.
contract Deploy is Script {
    // ── Base Sepolia (84532) ──
    address constant POOL_MANAGER_SEPOLIA = 0x05E73354cFDd6745C338b50BcFDfA3Aa6fA03408;
    address constant VRF_WRAPPER_SEPOLIA = 0x7a1BaC17Ccc5b313516C5E16fb24f7659aA5ebed;

    // ── Base Mainnet (8453) ──
    address constant POOL_MANAGER_MAINNET = 0x498581fF718922c3f8e6A244956aF099B2652b2b;
    address constant VRF_WRAPPER_MAINNET = 0xb0407dbe851f8318bd31404A49e658143C982F23;

    address constant CREATE2_DEPLOYER = 0x4e59b44847b379578588920cA78FbF26c0B4956C;

    function _poolManager() internal view returns (address pm) {
        if (block.chainid == 8453) pm = POOL_MANAGER_MAINNET;
        else if (block.chainid == 84532) pm = POOL_MANAGER_SEPOLIA;
        else revert("Deploy: unsupported chain");
        require(pm != address(0), "Deploy: PoolManager not configured for this chain");
    }

    function _vrfWrapper() internal view returns (address w) {
        if (block.chainid == 8453) w = VRF_WRAPPER_MAINNET;
        else if (block.chainid == 84532) w = VRF_WRAPPER_SEPOLIA;
        else revert("Deploy: unsupported chain");
        require(w != address(0), "Deploy: VRF wrapper not configured for this chain");
    }

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        address treasury = vm.envOr("TREASURY", deployer);

        address POOL_MANAGER = _poolManager();
        address VRF_WRAPPER = _vrfWrapper();

        console.log("ChainId:", block.chainid);
        console.log("Deployer:", deployer);
        console.log("Treasury:", treasury);
        console.log("PoolManager:", POOL_MANAGER);

        uint160 hookFlags = uint160(
            Hooks.AFTER_INITIALIZE_FLAG
            | Hooks.BEFORE_ADD_LIQUIDITY_FLAG
            | Hooks.BEFORE_REMOVE_LIQUIDITY_FLAG
            | Hooks.BEFORE_SWAP_FLAG
            | Hooks.AFTER_SWAP_FLAG
            | Hooks.BEFORE_SWAP_RETURNS_DELTA_FLAG
            | Hooks.AFTER_SWAP_RETURNS_DELTA_FLAG
        );

        // Increment this when re-deploying so the CREATE2 salt search starts fresh.
        uint256 deployNonce = 0;

        (address hookAddress, bytes32 salt) = HookMiner.find(
            CREATE2_DEPLOYER,
            hookFlags,
            type(MatchHook).creationCode,
            abi.encode(IPoolManager(POOL_MANAGER), deployer, deployNonce)
        );
        console.log("Mined hook address:", hookAddress);

        vm.startBroadcast(deployerPrivateKey);

        TeamTokenFactory factory = new TeamTokenFactory();
        console.log("TeamTokenFactory:", address(factory));

        MatchHook hook = new MatchHook{salt: salt}(
            IPoolManager(POOL_MANAGER),
            deployer,
            deployNonce
        );
        require(address(hook) == hookAddress, "Hook address mismatch");
        console.log("MatchHook:", address(hook));

        WorldCupGame game = new WorldCupGame(
            IPoolManager(POOL_MANAGER),
            factory,
            hook,
            treasury,
            VRF_WRAPPER
        );
        console.log("WorldCupGame:", address(game));
        console.log("PrizePot:", address(game.prizePot()));

        // Fund the game for direct-funded VRF requests (Chainlink V2.5).
        (bool funded,) = address(game).call{value: 0.05 ether}("");
        require(funded, "VRF funding failed");
        console.log("VRF reserve funded: 0.05 ETH");

        factory.setGame(address(game));
        hook.setGame(address(game));

        hook.setTreasuryRecipient(address(game.prizePot()));
        hook.setProtocolFeeRecipient(treasury);

        console.log("");
        console.log("=== Deployment Complete ===");
        console.log("Factory: ", address(factory));
        console.log("Hook:    ", address(hook));
        console.log("Game:    ", address(game));
        console.log("PrizePot:", address(game.prizePot()));
        console.log("Treasury:", treasury);

        vm.stopBroadcast();
    }
}
