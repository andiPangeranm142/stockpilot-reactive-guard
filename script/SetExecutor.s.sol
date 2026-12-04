// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script, console} from "forge-std/Script.sol";
import {NavStalenessGuard} from "../src/NavStalenessGuard.sol";

/// @notice Wires the guard to its executor (Lasna tx, owner only).
///         Env: PRIVATE_KEY, GUARD_ADDRESS, EXECUTOR_ADDRESS.
///         Run AFTER DeployBase.
contract SetExecutor is Script {
    uint256 constant BASE_SEPOLIA = 84532;

    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address guardAddr = vm.envAddress("GUARD_ADDRESS");
        address executorAddr = vm.envAddress("EXECUTOR_ADDRESS");

        vm.startBroadcast(deployerKey);
        NavStalenessGuard(payable(guardAddr)).setExecutor(executorAddr, BASE_SEPOLIA);
        vm.stopBroadcast();

        console.log("guard.setExecutor done: ", executorAddr);
    }
}
