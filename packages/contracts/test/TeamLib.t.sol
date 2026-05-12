// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Test} from "forge-std/Test.sol";
import {TeamLib} from "../src/libraries/TeamLib.sol";

/// @dev Wrapper to call library internal functions via an external call so
///      `vm.expectRevert` resolves at the expected depth.
contract TeamLibWrapper {
    function toBytes3(string memory code) external pure returns (bytes3) {
        return TeamLib.toBytes3(code);
    }
}

contract TeamLibTest is Test {
    TeamLibWrapper wrapper;

    function setUp() public {
        wrapper = new TeamLibWrapper();
    }

    function test_RoundTrip() public pure {
        bytes3 code = TeamLib.toBytes3("BRA");
        assertEq(uint24(code), 0x425241);
        assertEq(TeamLib.toString(code), "BRA");
    }

    function test_RejectsTooShortCode() public {
        vm.expectRevert(bytes("TeamLib: code must be 3 chars"));
        wrapper.toBytes3("BR");
    }

    function test_RejectsTooLongCode() public {
        vm.expectRevert(bytes("TeamLib: code must be 3 chars"));
        wrapper.toBytes3("BRAZIL");
    }

    function test_DifferentCodesProduceDifferentBytes() public pure {
        assertTrue(TeamLib.toBytes3("BRA") != TeamLib.toBytes3("ARG"));
        assertTrue(TeamLib.toBytes3("USA") != TeamLib.toBytes3("ENG"));
    }
}
