// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import { LendingOpsVault } from "../../../src/vault/LendingOpsVault.sol";
import { IDiamondCut } from "../../../src/interfaces/IDiamondCut.sol";
import { IFacet } from "../../../src/interfaces/IFacet.sol";


interface IDiamondInterface {
    function initialize() external;
    function transferOwnership(address) external;
}

/// @notice Operational helper used for one-off facet replacement in existing vaults.
/// @dev This script contract is not part of the resolver-driven deploy pipeline.
contract VaultUpgradeLendingOpsExec {

    address private owner;
    address private factory;
    
    constructor(address _owner, address _factory) {
        owner = _owner;
        factory = _factory;
    }

    function doUpgradeStart(address diamond) public onlyOwner {

        address[] memory newFacets = new address[](1);
        IDiamondCut.FacetCutAction[] memory actions = new IDiamondCut.FacetCutAction[](1);
        bytes4[][] memory functionSelectors = new bytes4[][](1);

        newFacets[0] = address(new LendingOpsVault());
        actions[0] = IDiamondCut.FacetCutAction.Replace;
        functionSelectors[0] = IFacet(newFacets[0]).getFunctionSelectors();

        IDiamondCut.FacetCut[] memory cuts = new IDiamondCut.FacetCut[](newFacets.length);
        for (uint256 i = 0; i < newFacets.length; i++) {
            cuts[i] = IDiamondCut.FacetCut({
                facetAddress: newFacets[i],
                action: actions[i],
                functionSelectors: functionSelectors[i]
            });
        }

        IDiamondCut(diamond).diamondCut(cuts, address(0), "");
        IDiamondInterface(diamond).transferOwnership(factory);
    }     

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner");
        _;
    }

}
