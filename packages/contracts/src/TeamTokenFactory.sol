// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {TeamToken} from "./TeamToken.sol";
import {TeamLib} from "./libraries/TeamLib.sol";

/// @title TeamTokenFactory
/// @notice Factory for deploying TeamToken contracts.
contract TeamTokenFactory is Ownable {
    using TeamLib for string;

    mapping(bytes3 => address) public teamTokens;
    address[] public allTokens;
    address public game;

    error AlreadyDeployed();
    error NotAuthorized();

    event TeamTokenDeployed(bytes3 indexed code, address token);

    constructor() Ownable(msg.sender) {}

    function setGame(address _game) external onlyOwner {
        game = _game;
    }

    /// @notice Deploy a new team token. Callable by the game contract or the factory owner.
    function deployTeam(
        string calldata name,
        string calldata symbol,
        string calldata _teamCode,
        address mintTo
    ) external returns (address token) {
        if (msg.sender != game && msg.sender != owner()) revert NotAuthorized();

        bytes3 code = TeamLib.toBytes3(_teamCode);
        if (teamTokens[code] != address(0)) revert AlreadyDeployed();

        TeamToken tt = new TeamToken(name, symbol, _teamCode, mintTo, game);
        token = address(tt);

        teamTokens[code] = token;
        allTokens.push(token);

        emit TeamTokenDeployed(code, token);
    }

    function getToken(bytes3 code) external view returns (address) {
        return teamTokens[code];
    }

    function totalTokens() external view returns (uint256) {
        return allTokens.length;
    }
}
