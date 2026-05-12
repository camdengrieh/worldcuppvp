// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Test} from "forge-std/Test.sol";
import {BracketLib} from "../src/libraries/BracketLib.sol";

contract BracketLibWrapper {
    function sampleOutcome(uint256 sA, uint256 sB, uint256 seed, bool allowDraw)
        external
        pure
        returns (BracketLib.Outcome, uint8, uint8)
    {
        return BracketLib.sampleOutcome(sA, sB, seed, allowDraw);
    }
}

contract BracketLibTest is Test {
    using BracketLib for *;

    BracketLibWrapper wrapper;

    function setUp() public {
        wrapper = new BracketLibWrapper();
    }

    /// @notice Bradley-Terry should make the stronger team win more often than the weaker one,
    ///         but not always — sample 1000 seeds and check the empirical win-rate is within
    ///         tolerance of the analytical probability.
    function test_SampleOutcome_KnockoutMatchesBradleyTerry() public pure {
        uint256 sA = 2000;
        uint256 sB = 1500;
        uint256 expectedPctA = (sA * 100) / (sA + sB); // ≈ 57
        uint256 winsA;
        uint256 winsB;

        for (uint256 i = 0; i < 1000; i++) {
            uint256 seed = uint256(keccak256(abi.encode(i, "knockout")));
            (BracketLib.Outcome outcome,,) = BracketLib.sampleOutcome(sA, sB, seed, false);
            if (outcome == BracketLib.Outcome.WIN_A) winsA++;
            else if (outcome == BracketLib.Outcome.WIN_B) winsB++;
        }

        // Knockouts must never draw.
        assertEq(winsA + winsB, 1000, "knockout produced a draw");

        uint256 empirical = (winsA * 100) / 1000;
        // Within ±5 percentage points of the analytical probability.
        assertApproxEqAbs(empirical, expectedPctA, 5);
    }

    function test_SampleOutcome_GroupAllowsDraws() public pure {
        uint256 sA = 1800;
        uint256 sB = 1800;
        uint256 draws;
        for (uint256 i = 0; i < 1000; i++) {
            uint256 seed = uint256(keccak256(abi.encode(i, "group-even")));
            (BracketLib.Outcome outcome,,) = BracketLib.sampleOutcome(sA, sB, seed, true);
            if (outcome == BracketLib.Outcome.DRAW) draws++;
        }
        // Even-strength teams should draw close to MAX_DRAW_BPS = 35%.
        uint256 pct = (draws * 100) / 1000;
        assertGe(pct, 25);
        assertLe(pct, 45);
    }

    function test_SampleOutcome_LargeGapShrinksDrawProb() public pure {
        uint256 sA = 2200;
        uint256 sB = 1400;
        uint256 draws;
        for (uint256 i = 0; i < 1000; i++) {
            uint256 seed = uint256(keccak256(abi.encode(i, "group-mismatch")));
            (BracketLib.Outcome outcome,,) = BracketLib.sampleOutcome(sA, sB, seed, true);
            if (outcome == BracketLib.Outcome.DRAW) draws++;
        }
        uint256 pct = (draws * 100) / 1000;
        // Floor on draw prob is 5%; with 800 gap we should hit MIN_DRAW_BPS = 5%.
        assertLe(pct, 12);
    }

    function test_SampleOutcome_KnockoutScores_LoserAlwaysLess() public pure {
        uint256 sA = 1900;
        uint256 sB = 1750;
        for (uint256 i = 0; i < 200; i++) {
            uint256 seed = uint256(keccak256(abi.encode(i, "ko-score")));
            (BracketLib.Outcome outcome, uint8 scoreA, uint8 scoreB) =
                BracketLib.sampleOutcome(sA, sB, seed, false);
            if (outcome == BracketLib.Outcome.WIN_A) assertGt(scoreA, scoreB);
            else assertGt(scoreB, scoreA);
        }
    }

    function test_SampleOutcome_ZeroStrengthReverts() public {
        vm.expectRevert(bytes("BracketLib: zero strength"));
        wrapper.sampleOutcome(0, 1000, 1, true);
    }

    function test_GroupRoundRobin_ProducesValidPairs() public pure {
        uint8[2][6] memory pairs = BracketLib.groupRoundRobin();
        // Every team plays exactly 3 matches (4 teams × 3 opponents / 2 = 6 matches).
        uint8[4] memory played;
        for (uint8 i = 0; i < 6; i++) {
            assertLt(pairs[i][0], 4);
            assertLt(pairs[i][1], 4);
            assertTrue(pairs[i][0] != pairs[i][1]);
            played[pairs[i][0]]++;
            played[pairs[i][1]]++;
        }
        for (uint8 i = 0; i < 4; i++) assertEq(played[i], 3);
    }

    function test_RankHigher_PointsFirst() public pure {
        assertTrue(BracketLib.rankHigher(9, int16(5), 8, 6, int16(20), 30));
        assertFalse(BracketLib.rankHigher(6, int16(20), 30, 9, int16(5), 8));
    }

    function test_RankHigher_GoalDiffBreaksPoints() public pure {
        assertTrue(BracketLib.rankHigher(7, int16(5), 8, 7, int16(2), 10));
    }

    function test_R32Opponent() public pure {
        assertEq(BracketLib.r32Opponent(0), 31);
        assertEq(BracketLib.r32Opponent(15), 16);
        assertEq(BracketLib.r32Opponent(31), 0);
    }
}
