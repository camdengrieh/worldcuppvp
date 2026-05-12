// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title HookMiner
/// @notice Utility to find a CREATE2 salt that produces a hook address with the correct permission bits
library HookMiner {
    /// @notice The mask covering all 14 hook permission bits
    uint160 internal constant ALL_HOOK_MASK = uint160((1 << 14) - 1);

    /// @notice Find a salt that produces an address with EXACTLY the required permission flags
    /// @param deployer The address that will deploy the hook via CREATE2
    /// @param flags The required permission flags (bits that must be set, all others must be unset)
    /// @param creationCode The creation code of the hook contract
    /// @param constructorArgs The ABI-encoded constructor arguments
    /// @return hookAddress The address that will be deployed to
    /// @return salt The salt to use for CREATE2
    function find(
        address deployer,
        uint160 flags,
        bytes memory creationCode,
        bytes memory constructorArgs
    ) internal pure returns (address hookAddress, bytes32 salt) {
        bytes memory initCode = abi.encodePacked(creationCode, constructorArgs);
        bytes32 initCodeHash = keccak256(initCode);

        for (uint256 i = 0; i < 500_000; i++) {
            salt = bytes32(i);
            hookAddress = _computeAddress(deployer, salt, initCodeHash);
            // Address permission bits must EXACTLY match the flags
            if (uint160(hookAddress) & ALL_HOOK_MASK == flags) {
                return (hookAddress, salt);
            }
        }

        revert("HookMiner: could not find salt");
    }

    /// @notice Compute the CREATE2 address
    function _computeAddress(
        address deployer,
        bytes32 salt,
        bytes32 initCodeHash
    ) internal pure returns (address) {
        return address(
            uint160(
                uint256(
                    keccak256(
                        abi.encodePacked(bytes1(0xff), deployer, salt, initCodeHash)
                    )
                )
            )
        );
    }
}
