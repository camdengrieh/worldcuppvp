// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ITeamToken} from "./interfaces/ITeamToken.sol";

/// @title TeamToken
/// @notice ERC20 representing a national team in the WorldCupPVP game.
/// @dev Fixed 1B supply minted entirely to the specified address (the game contract).
contract TeamToken is ERC20, ITeamToken {
    uint256 public constant TOTAL_SUPPLY = 1_000_000_000e18;

    string public teamCode;
    bool public eliminated;

    address public immutable game;

    error OnlyGame();

    modifier onlyGame() {
        if (msg.sender != game) revert OnlyGame();
        _;
    }

    constructor(
        string memory _name,
        string memory _symbol,
        string memory _teamCode,
        address _mintTo,
        address _game
    ) ERC20(_name, _symbol) {
        teamCode = _teamCode;
        game = _game;
        _mint(_mintTo, TOTAL_SUPPLY);
    }

    /// @notice Flagged when the team is knocked out and its liquidity removed.
    function setEliminated() external onlyGame {
        eliminated = true;
    }
}
