

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Script.sol";
import { stdJson } from "forge-std/StdJson.sol";
import { Utils } from "../../src/libraries/Utils.sol";
import { Resolver } from "../../src/Resolver.sol";
import { EtchVault } from "../../src/vault/deploy/EtchVault.sol";

struct ContractInfo {
    string name;
    address addr;
}

contract ConfigureFactory is Script {
    using stdJson for string;
    // Get environment variables.
    uint256 privateKey = vm.envUint("PRIVATE_KEY");
    address deployer = vm.envAddress("DEPLOYER");
    bool isMainnet = vm.envBool("DEPLOY_FLAG_MAINNET"); 
    bool isChainFork = vm.envBool("DEPLOY_FLAG_FORK");     

    ContractInfo[] private expectedAddressesInResolver;

    EtchVault private etchVault;
    Resolver private resolver;

    function run() public {  
        vm.startBroadcast(privateKey);

        // Define the file path
        string memory root = vm.projectRoot();
        string memory path = string.concat(root, "/deploy_helper/out/out_dummy.json");

        // Read the JSON file
        string memory json = vm.readFile(path);
        string memory networkId = vm.toString(block.chainid);

        address factoryAddress = json.readAddress(string.concat(".", networkId, ".Factory"));
        address resolverAddress = json.readAddress(string.concat(".", networkId, ".Resolver"));
        
        // Log parsed addresses for verification
        console2.log("Factory Address:", factoryAddress);
        
        etchVault = new EtchVault(factoryAddress, resolverAddress);

        resolver = Resolver(resolverAddress);
        
        expectedAddressesInResolver.push(
            ContractInfo("EtchVault", address(etchVault))
        );
        
        expectedAddressesInResolver.push(
            ContractInfo("RootAuthority", deployer)
        );

        // Configure resolver
        configureResolver();

        vm.stopBroadcast();
    }

    function configureResolver() internal {
        bytes32[] memory names = new bytes32[](expectedAddressesInResolver.length);
        address[] memory addresses = new address[](expectedAddressesInResolver.length);

        for (uint256 i = 0; i < expectedAddressesInResolver.length; i++) {
            names[i] = Utils.stringToBytes32(expectedAddressesInResolver[i].name);
            addresses[i] = expectedAddressesInResolver[i].addr;
        }

        bool areAddressesInResolver = resolver.areAddressesImported(names, addresses);

        if (!areAddressesInResolver) {
            resolver.importAddresses(names, addresses);
        }

        areAddressesInResolver = resolver.areAddressesImported(names, addresses);
        console.log("Addresses are imported in resolver: %s", areAddressesInResolver);
        
    }    

}