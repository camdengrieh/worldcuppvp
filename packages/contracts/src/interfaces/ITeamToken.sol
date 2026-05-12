// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title ITeamToken
/// @notice Interface for team ERC20 tokens used in the World Cup game.
interface ITeamToken {
    function teamCode() external view returns (string memory);
    function eliminated() external view returns (bool);
    function setEliminated() external;
}
