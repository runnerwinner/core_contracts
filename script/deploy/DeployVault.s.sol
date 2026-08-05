// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Script.sol";
import {stdJson} from "forge-std/StdJson.sol";
import {WETH} from "solmate/tokens/WETH.sol";
import { Resolver } from "../../src/Resolver.sol";

import { NomaFactory } from  "../../src/factory/NomaFactory.sol";
import { 
    ProtocolAddresses,
    VaultDeployParams, 
    PresaleUserParams, 
    VaultDescription, 
    ProtocolParameters,
    ExistingDeployData
} from "../../src/types/Types.sol";
import { IDOHelper } from "../../test/IDO_Helper/IDOHelper.sol";
import { BaseVault } from  "../../src/vault/BaseVault.sol";
import { Migration } from "../../src/bootstrap/Migration.sol";

interface IPresaleContract {
    function setMigrationContract(address _migrationContract) external ;

}

contract DeployVault is Script {
    using stdJson for string;

    // Get environment variables.
    uint256 privateKey = vm.envUint("PRIVATE_KEY");
    address deployer = vm.envAddress("DEPLOYER");
    bool isMainnet = vm.envBool("DEPLOY_FLAG_MAINNET"); 
    bool isChainFork = vm.envBool("DEPLOY_FLAG_FORK"); 
    bool deployTests = vm.envBool("DEPLOY_TEST"); 

    // Constants
    address WMON_monad_mainnet = 0x3bd359C1119dA7Da1D913D1C4D2B7c461115433A;
    address WMON_monad_testnet = 0x760AfE86e5de5fa0Ee542fc7B7B713e1c5425701;
    address WMON = isMainnet ? WMON_monad_mainnet : WMON_monad_testnet;

    address private nomaFactoryAddress;
    address private modelHelper;

    IDOHelper private idoManager;

    function run() public {  
        vm.startBroadcast(privateKey);

        // Define the file path
        string memory root = vm.projectRoot();
        string memory path = string.concat(root, "/deploy_helper/out/out_dummy.json");

        // Read the JSON file
        string memory json = vm.readFile(path);
        string memory networkId = vm.toString(block.chainid);

        address factoryAddress = json.readAddress(string.concat(".", networkId, ".Factory"));
        address modelHelperAddress = json.readAddress(string.concat(".", networkId, ".ModelHelper"));
        address resolverAddress = json.readAddress(string.concat(".", networkId, ".Resolver"));
        
        // Log parsed addresses for verification
        console2.log("Model Helper Address:", modelHelperAddress);
        console2.log("Factory Address:", factoryAddress);

        // Extract addresses from JSON
        modelHelper = modelHelperAddress;
        nomaFactoryAddress = factoryAddress;

        Resolver resolver = Resolver(resolverAddress);
        address resolverWMON = resolver.getAddress(bytes32("WMON"));

        if (resolverWMON != address(0)) {
            WMON = resolverWMON;
            console2.log("WMON from Resolver:", WMON);
        } else if (WMON.code.length == 0) {
            WMON = address(new WETH());
            console2.log("Local WMON deployed:", WMON);

            bytes32[] memory names = new bytes32[](2);
            address[] memory addrs = new address[](2);
            names[0] = bytes32("WETH");
            addrs[0] = WMON;
            names[1] = bytes32("WMON");
            addrs[1] = WMON;

            if (!resolver.areAddressesImported(names, addrs)) {
                resolver.importAddresses(names, addrs);
            }
        } else {
            console2.log("WMON from configured network constant:", WMON);
        }

        NomaFactory nomaFactory = NomaFactory(nomaFactoryAddress);

        bool useUniswap = true;
        bool isFreshDeploy = true;

        VaultDeployParams memory vaultDeployParams = 
        VaultDeployParams(
            "NOMA TOKEN",
            "NOMA",
            18,
            14000000000000000000000000,
            1400000000000000000000000000,
            25000000000000000,
            1,
            WMON,
            useUniswap ? 3000 : 2500,   
            0,                          // 0 = no presale
            isFreshDeploy,              // isFreshDeploy
            useUniswap                  // useUniswap 
        );

        PresaleUserParams memory presaleParams =
        PresaleUserParams(
            3000000000000000000000,     // softCap
            86400 * 3                   // duration (seconds)
        );

        (address vault, address pool, address proxy) = 
        nomaFactory
        .deployVault(
            presaleParams,
            vaultDeployParams,
            ExistingDeployData({
                pool: address(0),
                token0: address(0)
            })            
        );

        if (deployTests) {
            nomaFactory.configureVault(vault, 0);

            idoManager = new IDOHelper(pool, vault, modelHelper, proxy, WMON);
            console.log("IDOHelper address: ", address(idoManager));
        }

        console.log("Vault address: ", vault);
        console.log("Pool address: ", pool);
        console.log("Proxy address: ", proxy);
    }

    
}