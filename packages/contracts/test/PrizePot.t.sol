// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Test} from "forge-std/Test.sol";
import {PrizePot} from "../src/PrizePot.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract MockToken is ERC20 {
    constructor() ERC20("Winner", "WIN") {
        _mint(msg.sender, 1_000_000_000e18);
    }
}

contract PrizePotTest is Test {
    PrizePot public pot;
    MockToken public token;
    address public game = address(this);
    address public potOwner = address(0xAD1);
    address public alice = address(0xA11CE);

    uint256 constant TOTAL_SUPPLY = 1_000_000_000e18;
    uint256 constant POT_ETH = 100 ether;

    function setUp() public {
        pot = new PrizePot(game, potOwner);
        token = new MockToken();
        vm.deal(address(pot), POT_ETH);
        token.transfer(alice, 100_000_000e18);
    }

    function test_Finalize() public {
        pot.finalize(address(token));
        assertTrue(pot.finalized());
        assertEq(pot.snapshotPot(), POT_ETH);
        assertEq(pot.snapshotSupply(), TOTAL_SUPPLY);
    }

    function test_Finalize_OnlyGame() public {
        vm.prank(alice);
        vm.expectRevert(PrizePot.OnlyGame.selector);
        pot.finalize(address(token));
    }

    function test_Claim_ProportionalPayout() public {
        pot.finalize(address(token));
        uint256 aliceTokens = token.balanceOf(alice);

        vm.startPrank(alice);
        token.approve(address(pot), aliceTokens);
        uint256 balBefore = alice.balance;
        pot.claim(aliceTokens);
        vm.stopPrank();

        uint256 expected = (aliceTokens * POT_ETH) / TOTAL_SUPPLY;
        assertEq(alice.balance - balBefore, expected);
    }

    function test_Sweep_OnlyOwner() public {
        vm.prank(alice);
        vm.expectRevert(PrizePot.OnlyOwner.selector);
        pot.sweep();

        vm.prank(potOwner);
        pot.sweep();
        assertEq(address(pot).balance, 0);
    }
}
