// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title TeamLib
/// @notice Utility for converting between 3-letter FIFA team codes (string) and bytes3.
library TeamLib {
    /// @notice Pack a 3-character string into bytes3 (e.g., "BRA" → 0x425241).
    function toBytes3(string memory code) internal pure returns (bytes3) {
        bytes memory b = bytes(code);
        require(b.length == 3, "TeamLib: code must be 3 chars");
        return bytes3(b[0]) | (bytes3(b[1]) >> 8) | (bytes3(b[2]) >> 16);
    }

    /// @notice Unpack bytes3 into a 3-character string.
    function toString(bytes3 code) internal pure returns (string memory) {
        bytes memory b = new bytes(3);
        b[0] = code[0];
        b[1] = code[1];
        b[2] = code[2];
        return string(b);
    }
}
