// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

library LibDiamondInitStorage {
    bytes32 internal constant STORAGE_SLOT = keccak256("noma.money.diamond.init.storage");

    struct Layout {
        bool initialized;
    }

    function layout() internal pure returns (Layout storage l) {
        bytes32 slot = STORAGE_SLOT;
        assembly {
            l.slot := slot
        }
    }
}
