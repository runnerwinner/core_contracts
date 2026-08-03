// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Script.sol";
import {stdJson} from "forge-std/StdJson.sol";

import { Utils } from "../../src/libraries/Utils.sol";
import { Resolver } from "../../src/Resolver.sol";
import { ModelHelper } from "../../src/model/Helper.sol";
import { AdaptiveSupply } from "../../src/controllers/supply/AdaptiveSupply.sol";
import { RewardsCalculator } from "../../src/controllers/supply/RewardsCalculator.sol";
import { TokenFactory } from "../../src/factory/TokenFactory.sol";
import { ExchangeHelper } from "../../src/ExchangeHelper.sol";


struct ContractInfo {
    string name;
    address addr;
}

contract DeploySatellite is Script {
    using stdJson for string;
    // Get environment variables.
    uint256 privateKey = vm.envUint("PRIVATE_KEY");
    address deployer = vm.envAddress("DEPLOYER");
    bool isChainFork = vm.envBool("DEPLOY_FLAG_FORK");     

    ContractInfo[] private expectedAddressesInResolver;

    Resolver private resolver;
    ModelHelper private modelHelper;
    AdaptiveSupply private adaptiveSupply;
    RewardsCalculator private rewardsCalculator;
    TokenFactory private tokenFactory;
    ExchangeHelper private exchangeHelper;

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
        console2.log("Resolver Address:", resolverAddress);

        // Resolver
        resolver = Resolver(resolverAddress);
        address WMON = resolver.getAddress(Utils.stringToBytes32("WMON"));
        require(WMON != address(0), "WMON not found in Resolver");
        console2.log("WMON Address:", WMON);

        // Model Helper
        modelHelper = new ModelHelper();

        expectedAddressesInResolver.push(
            ContractInfo("ModelHelper", address(modelHelper))
        );
        // Adaptive Supply
        adaptiveSupply = new AdaptiveSupply();

        rewardsCalculator = new RewardsCalculator();
        
        expectedAddressesInResolver.push(
            ContractInfo("AdaptiveSupply", address(adaptiveSupply))
        );

        expectedAddressesInResolver.push(
            ContractInfo("RewardsCalculator", address(rewardsCalculator))
        );

        // Token Factory
        tokenFactory = new TokenFactory(address(resolver));

        expectedAddressesInResolver.push(
            ContractInfo("TokenFactory", address(tokenFactory))
        );

        // Exchange Helper
        exchangeHelper = new ExchangeHelper(
            factoryAddress,
            WMON
        );

        expectedAddressesInResolver.push(
            ContractInfo("ExchangeHelper", address(exchangeHelper))
        );

        console.log("  ExchangeHelper address: ", address(exchangeHelper));

        configureResolver();

        console.log("  ModelHelper address: ", address(modelHelper));
        console.log("  AdaptiveSupply address: ", address(adaptiveSupply));
        console.log("  RewardsCalculator address: ", address(rewardsCalculator));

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