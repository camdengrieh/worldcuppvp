// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title BracketLib
/// @notice Pure helpers for World Cup match resolution: sampling outcomes from team
///         strength ratings via Chainlink VRF seeds, round-robin pair generation,
///         and group-standing tiebreakers. Kept stateless so WorldCupGame stays
///         under the EIP-170 contract size limit.
library BracketLib {
    enum Outcome {
        PENDING,
        WIN_A,
        WIN_B,
        DRAW
    }

    /// @dev Probability denominator for the win/draw split (basis points × 100).
    uint256 internal constant SCALE = 1_000_000;

    /// @dev Maximum draw share when teams are perfectly matched (35%).
    uint256 internal constant MAX_DRAW_BPS = 350_000;

    /// @dev Floor on draw probability — kept above zero so even mismatches have
    ///      some chance of a stalemate.
    uint256 internal constant MIN_DRAW_BPS = 50_000;

    /// @dev Strength delta at which draw probability falls to its floor (≈ 600 Elo).
    uint256 internal constant DRAW_DECAY_DELTA = 600;

    /// @notice Sample a match outcome from a VRF seed.
    /// @param sA Team A strength (Elo-style integer, must be > 0)
    /// @param sB Team B strength (must be > 0)
    /// @param seed Random word from Chainlink VRF
    /// @param allowDraw True for group-stage matches, false for knockouts.
    /// @return outcome WIN_A | WIN_B | DRAW (never PENDING).
    /// @return scoreA Display-only goal count.
    /// @return scoreB Display-only goal count.
    function sampleOutcome(
        uint256 sA,
        uint256 sB,
        uint256 seed,
        bool allowDraw
    ) internal pure returns (Outcome outcome, uint8 scoreA, uint8 scoreB) {
        require(sA > 0 && sB > 0, "BracketLib: zero strength");

        // Bradley-Terry: probA = sA / (sA + sB), scaled.
        uint256 total = sA + sB;
        uint256 probA = (sA * SCALE) / total;

        // For knockouts the result is binary — no draw.
        if (!allowDraw) {
            uint256 rollKO = seed % SCALE;
            outcome = rollKO < probA ? Outcome.WIN_A : Outcome.WIN_B;
            (scoreA, scoreB) = _sampleKnockoutScore(outcome, sA, sB, seed);
            return (outcome, scoreA, scoreB);
        }

        // Draw probability shrinks as the strength gap widens.
        uint256 delta = sA > sB ? sA - sB : sB - sA;
        uint256 drawBps;
        if (delta >= DRAW_DECAY_DELTA) {
            drawBps = MIN_DRAW_BPS;
        } else {
            uint256 fall = ((MAX_DRAW_BPS - MIN_DRAW_BPS) * delta) / DRAW_DECAY_DELTA;
            drawBps = MAX_DRAW_BPS - fall;
        }

        // Split the non-draw mass (1 - drawBps) by Bradley-Terry between A and B.
        uint256 nonDraw = SCALE - drawBps;
        uint256 thresholdA = (probA * nonDraw) / SCALE;
        uint256 thresholdAOrDraw = thresholdA + drawBps;

        uint256 roll = seed % SCALE;
        if (roll < thresholdA) {
            outcome = Outcome.WIN_A;
        } else if (roll < thresholdAOrDraw) {
            outcome = Outcome.DRAW;
        } else {
            outcome = Outcome.WIN_B;
        }

        (scoreA, scoreB) = _sampleGroupScore(outcome, sA, sB, seed);
    }

    /// @dev Display-only goal counts for knockout matches.
    ///      Winner gets 1..4 goals, loser gets 0..(winner-1).
    function _sampleKnockoutScore(
        Outcome outcome,
        uint256 sA,
        uint256 sB,
        uint256 seed
    ) private pure returns (uint8 scoreA, uint8 scoreB) {
        uint256 winnerRoll = uint256(keccak256(abi.encode(seed, uint256(1)))) % 4; // 0..3
        uint256 loserRoll = uint256(keccak256(abi.encode(seed, uint256(2))));
        uint8 winnerGoals = uint8(winnerRoll + 1); // 1..4

        // Loser goals: weighted toward 0 — only sometimes 1 or 2 if loser was strong.
        uint256 closeness = (sA < sB ? sA : sB) * 100 / (sA > sB ? sA : sB); // 0..100
        uint256 loserMax = closeness > 70 ? 2 : (closeness > 40 ? 1 : 0);
        uint8 loserGoals = uint8(loserRoll % (loserMax + 1));
        if (loserGoals >= winnerGoals) loserGoals = winnerGoals - 1; // safety: loser < winner

        if (outcome == Outcome.WIN_A) {
            scoreA = winnerGoals;
            scoreB = loserGoals;
        } else {
            scoreA = loserGoals;
            scoreB = winnerGoals;
        }
    }

    /// @dev Display-only goal counts for group-stage matches (draws allowed).
    function _sampleGroupScore(
        Outcome outcome,
        uint256 sA,
        uint256 sB,
        uint256 seed
    ) private pure returns (uint8 scoreA, uint8 scoreB) {
        uint256 rA = uint256(keccak256(abi.encode(seed, uint256(3)))) % 4; // 0..3
        uint256 rB = uint256(keccak256(abi.encode(seed, uint256(4)))) % 4; // 0..3

        if (outcome == Outcome.DRAW) {
            // Both teams score the same — pick a low number weighted by relative strength.
            uint256 base = (sA + sB) > 4000 ? 1 : 0; // strong matches tend higher
            uint8 drawGoals = uint8(((rA + rB) / 2) % 3 + base); // 0..3
            return (drawGoals, drawGoals);
        }

        uint8 a = uint8(rA);
        uint8 b = uint8(rB);
        // Ensure the recorded winner has strictly more goals than the loser.
        if (outcome == Outcome.WIN_A) {
            if (a <= b) a = b + 1;
            return (a, b);
        } else {
            if (b <= a) b = a + 1;
            return (a, b);
        }
    }

    // ────────────────────────────────────────────────────────────────────
    // Round-robin pair generator
    // ────────────────────────────────────────────────────────────────────

    /// @notice The 6 round-robin pairs for a group of 4 teams.
    /// @dev Returns local indices (0..3) within the group. Pairing schedule:
    ///      MD1: (0,1) (2,3) — MD2: (0,2) (1,3) — MD3: (0,3) (1,2)
    function groupRoundRobin() internal pure returns (uint8[2][6] memory pairs) {
        pairs[0] = [uint8(0), 1];
        pairs[1] = [uint8(2), 3];
        pairs[2] = [uint8(0), 2];
        pairs[3] = [uint8(1), 3];
        pairs[4] = [uint8(0), 3];
        pairs[5] = [uint8(1), 2];
    }

    // ────────────────────────────────────────────────────────────────────
    // Standing comparators
    // ────────────────────────────────────────────────────────────────────

    /// @notice Compare two standings; returns true if `a` ranks higher than `b`.
    /// @dev Order: points desc, goal difference desc, goals for desc, otherwise stable.
    function rankHigher(
        uint8 ptsA, int16 gdA, uint16 gfA,
        uint8 ptsB, int16 gdB, uint16 gfB
    ) internal pure returns (bool) {
        if (ptsA != ptsB) return ptsA > ptsB;
        if (gdA != gdB) return gdA > gdB;
        return gfA > gfB;
    }

    // ────────────────────────────────────────────────────────────────────
    // R32 bracket seeding (simplified)
    // ────────────────────────────────────────────────────────────────────

    /// @notice Map a qualifier to a deterministic R32 slot (0..31).
    /// @dev Position 0 = group winner, 1 = runner-up, 2 = 3rd (best-8 only advance).
    ///      Layout:
    ///        slots  0..11 : 12 group winners
    ///        slots 12..23 : 12 runners-up
    ///        slots 24..31 :  8 best 3rd-placed (ordered by groupId of origin)
    ///      Pairings: slot i plays slot (31 - i), keeping winners vs 3rds and
    ///      runners-up against each other — a sensible v1 approximation of the
    ///      official 2026 bracket. Owner can switch to the published layout
    ///      later via a `setBracketSlot` admin path on the game contract.
    function r32SlotFor(uint8 groupId, uint8 position, uint8 thirdsRank)
        internal
        pure
        returns (uint8)
    {
        if (position == 0) return groupId;            // 0..11
        if (position == 1) return 12 + groupId;       // 12..23
        return 24 + thirdsRank;                       // 24..31 (best-of-8 thirds)
    }

    /// @notice The R32 opponent slot for a given slot (slot i ↔ 31 - i).
    function r32Opponent(uint8 slot) internal pure returns (uint8) {
        return 31 - slot;
    }
}
