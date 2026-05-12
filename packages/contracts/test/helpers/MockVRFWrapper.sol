// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title MockVRFWrapper
/// @notice Minimal mock of the Chainlink VRF V2.5 Wrapper for unit testing
/// @dev Implements the IVRFV2PlusWrapper interface methods used by VRFV2PlusWrapperConsumerBase
contract MockVRFWrapper {
    uint256 public lastRequestId;
    uint256 private _nextRequestId = 1;

    // Mock LINK token (unused for native payment, but required by constructor)
    address public link;
    address public linkNativeFeed;

    constructor() {
        // Deploy a minimal mock LINK token
        link = address(new MockLinkToken());
        linkNativeFeed = address(0);
    }

    function calculateRequestPrice(uint32, uint32) external pure returns (uint256) {
        return 0;
    }

    function calculateRequestPriceNative(uint32, uint32) external pure returns (uint256) {
        return 0.001 ether;
    }

    function estimateRequestPrice(uint32, uint32, uint256) external pure returns (uint256) {
        return 0;
    }

    function estimateRequestPriceNative(uint32, uint32, uint256) external pure returns (uint256) {
        return 0.001 ether;
    }

    function requestRandomWordsInNative(
        uint32,
        uint16,
        uint32,
        bytes calldata
    ) external payable returns (uint256 requestId) {
        requestId = _nextRequestId++;
        lastRequestId = requestId;
    }

    /// @notice Test helper: simulate VRF callback with specific random words
    function fulfillRandomWords(address consumer, uint256 requestId, uint256[] memory randomWords) external {
        (bool success, bytes memory ret) = consumer.call(
            abi.encodeWithSignature("rawFulfillRandomWords(uint256,uint256[])", requestId, randomWords)
        );
        if (!success) {
            // Bubble up the revert reason
            assembly {
                revert(add(ret, 32), mload(ret))
            }
        }
    }
}

/// @notice Minimal ERC20-like contract to satisfy the LINK token interface in the VRF base constructor
contract MockLinkToken {
    function transferAndCall(address, uint256, bytes calldata) external pure returns (bool) {
        return true;
    }

    function balanceOf(address) external pure returns (uint256) {
        return 0;
    }

    function allowance(address, address) external pure returns (uint256) {
        return 0;
    }

    function approve(address, uint256) external pure returns (bool) {
        return true;
    }

    function transfer(address, uint256) external pure returns (bool) {
        return true;
    }

    function transferFrom(address, address, uint256) external pure returns (bool) {
        return true;
    }
}
