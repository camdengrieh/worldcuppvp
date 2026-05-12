// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {WorldCupGame} from "../src/WorldCupGame.sol";

/// @title DeployTeams1
/// @notice Registers the first 24 teams (groups A–F) of the FIFA 2026 World Cup
///         configuration with seeded strength ratings (Elo-style integers).
///         Owner can update strengths via `setStrength()` before `startGame()`.
contract DeployTeams1 is Script {
    function _game() internal view returns (WorldCupGame) {
        return WorldCupGame(payable(vm.envAddress("WORLD_CUP_GAME")));
    }

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        // Group A
        _deploy("Mexico", "MEX", "MEX", 1860, 0);
        _deploy("Canada", "CAN", "CAN", 1740, 0);
        _deploy("Norway", "NOR", "NOR", 1820, 0);
        _deploy("Egypt", "EGY", "EGY", 1690, 0);

        // Group B
        _deploy("United States", "USA", "USA", 1810, 1);
        _deploy("Japan", "JPN", "JPN", 1880, 1);
        _deploy("Denmark", "DEN", "DEN", 1820, 1);
        _deploy("Australia", "AUS", "AUS", 1700, 1);

        // Group C
        _deploy("Canada Host", "HOC", "CHO", 1745, 2);
        _deploy("Croatia", "CRO", "CRO", 1830, 2);
        _deploy("Senegal", "SEN", "SEN", 1730, 2);
        _deploy("Iran", "IRN", "IRN", 1700, 2);

        // Group D
        _deploy("England", "ENG", "ENG", 2000, 3);
        _deploy("Sweden", "SWE", "SWE", 1750, 3);
        _deploy("Ecuador", "ECU", "ECU", 1740, 3);
        _deploy("Qatar", "QAT", "QAT", 1620, 3);

        // Group E
        _deploy("Argentina", "ARG", "ARG", 2080, 4);
        _deploy("Belgium", "BEL", "BEL", 1900, 4);
        _deploy("Morocco", "MAR", "MAR", 1810, 4);
        _deploy("Saudi Arabia", "KSA", "KSA", 1620, 4);

        // Group F
        _deploy("Brazil", "BRA", "BRA", 2070, 5);
        _deploy("Switzerland", "SUI", "SUI", 1820, 5);
        _deploy("South Korea", "KOR", "KOR", 1780, 5);
        _deploy("Tunisia", "TUN", "TUN", 1670, 5);

        console.log("Batch 1 complete: 24 teams (groups A-F)");
        vm.stopBroadcast();
    }

    function _deploy(string memory name, string memory symbol, string memory code, uint16 strength, uint8 groupId) internal {
        _game().registerTeam(
            string.concat(name, " WC26"),
            symbol,
            code,
            strength,
            groupId
        );
    }
}
