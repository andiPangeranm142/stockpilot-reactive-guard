// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script, console} from "forge-std/Script.sol";
import {NavRegistry} from "../src/NavRegistry.sol";

/// @notice Deploys NavRegistry on Base Sepolia. No dependencies.
///         Env: PRIVATE_KEY. Run FIRST: the guard subscribes to this
///         registry's events.
contract DeployRegistry is Script {
    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");

        vm.startBroadcast(deployerKey);
        NavRegistry registry = new NavRegistry();
        vm.stopBroadcast();

        console.log("NavRegistry (Base Sepolia): ", address(registry));
    }
}
