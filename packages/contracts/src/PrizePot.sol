// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/// @title PrizePot
/// @notice Accumulates ETH from hook treasury fees + eliminated-team liquidity.
///         When the game ends, holders of the champion team's token can forfeit
///         (transfer in) their tokens to claim a proportional share — the RFV.
contract PrizePot {
    address public immutable game;
    address public immutable owner;

    address public winningToken;
    uint256 public snapshotPot;
    uint256 public snapshotSupply;
    uint256 public totalClaimed;
    bool public finalized;

    event Finalized(address indexed winningToken, uint256 pot, uint256 supply);
    event Claimed(address indexed user, uint256 tokenAmount, uint256 ethAmount);
    event Swept(address indexed to, uint256 amount);

    error OnlyGame();
    error OnlyOwner();
    error NotFinalized();
    error AlreadyFinalized();
    error ZeroAmount();

    modifier onlyGame() {
        if (msg.sender != game) revert OnlyGame();
        _;
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert OnlyOwner();
        _;
    }

    constructor(address _game, address _owner) {
        game = _game;
        owner = _owner;
    }

    /// @notice Called by WorldCupGame when the champion is determined.
    function finalize(address _winningToken) external onlyGame {
        if (finalized) revert AlreadyFinalized();
        finalized = true;
        winningToken = _winningToken;
        snapshotPot = address(this).balance;
        snapshotSupply = IERC20(_winningToken).totalSupply();
        emit Finalized(_winningToken, snapshotPot, snapshotSupply);
    }

    function claim(uint256 tokenAmount) external {
        if (!finalized) revert NotFinalized();
        if (tokenAmount == 0) revert ZeroAmount();

        IERC20(winningToken).transferFrom(msg.sender, address(this), tokenAmount);

        uint256 ethAmount = (tokenAmount * snapshotPot) / snapshotSupply;
        totalClaimed += ethAmount;

        (bool success,) = payable(msg.sender).call{value: ethAmount}("");
        require(success, "ETH transfer failed");

        emit Claimed(msg.sender, tokenAmount, ethAmount);
    }

    function previewClaim(uint256 tokenAmount) external view returns (uint256) {
        if (!finalized || snapshotSupply == 0) return 0;
        return (tokenAmount * snapshotPot) / snapshotSupply;
    }

    function sweep() external onlyOwner {
        uint256 balance = address(this).balance;
        (bool success,) = payable(owner).call{value: balance}("");
        require(success, "ETH transfer failed");
        emit Swept(owner, balance);
    }

    receive() external payable {}
}
