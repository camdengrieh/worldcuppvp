// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {WorldCupGame} from "../src/WorldCupGame.sol";

/// @title DeployTeams2
/// @notice Registers the remaining 24 teams (groups G–L).
contract DeployTeams2 is Script {
    function _game() internal view returns (WorldCupGame) {
        return WorldCupGame(payable(vm.envAddress("WORLD_CUP_GAME")));
    }

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        // Group G
        _deploy("France", "FRA", "FRA", 2050, 6);
        _deploy("Netherlands", "NED", "NED", 1900, 6);
        _deploy("Ghana", "GHA", "GHA", 1690, 6);
        _deploy("Costa Rica", "CRC", "CRC", 1640, 6);

        // Group H
        _deploy("Germany", "GER", "GER", 1980, 7);
        _deploy("Uruguay", "URU", "URU", 1860, 7);
        _deploy("Poland", "POL", "POL", 1730, 7);
        _deploy("Nigeria", "NGA", "NGA", 1730, 7);

        // Group I
        _deploy("Spain", "ESP", "ESP", 2030, 8);
        _deploy("Colombia", "COL", "COL", 1860, 8);
        _deploy("Cameroon", "CMR", "CMR", 1700, 8);
        _deploy("New Zealand", "NZL", "NZL", 1610, 8);

        // Group J
        _deploy("Portugal", "POR", "POR", 1980, 9);
        _deploy("Mexico B", "MXB", "MXB", 1760, 9);
        _deploy("Algeria", "ALG", "ALG", 1700, 9);
        _deploy("Panama", "PAN", "PAN", 1640, 9);

        // Group K
        _deploy("Italy", "ITA", "ITA", 1900, 10);
        _deploy("Serbia", "SRB", "SRB", 1820, 10);
        _deploy("Ivory Coast", "CIV", "CIV", 1740, 10);
        _deploy("Paraguay", "PAR", "PAR", 1690, 10);

        // Group L
        _deploy("Turkiye", "TUR", "TUR", 1800, 11);
        _deploy("Austria", "AUT", "AUT", 1810, 11);
        _deploy("Peru", "PER", "PER", 1700, 11);
        _deploy("Jordan", "JOR", "JOR", 1610, 11);

        console.log("Batch 2 complete: 24 teams (groups G-L)");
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
