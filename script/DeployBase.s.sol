// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script, console} from "forge-std/Script.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {GuardExecutor} from "../src/GuardExecutor.sol";

/// @notice Deploys GuardExecutor on Base Sepolia.
///         Env: PRIVATE_KEY, GUARD_ADDRESS (NavStalenessGuard on Lasna).
///         Run AFTER DeployGuard: the executor authenticates callbacks
///         from the guard's address. NavRegistry is deployed separately
///         by DeployRegistry (it has no dependencies).
contract DeployBase is Script {
    address constant CALLBACK_PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;

    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address guard = vm.envAddress("GUARD_ADDRESS");

        bytes32[] memory holdings = new bytes32[](2);
        holdings[0] = bytes32("NVDAc");
        holdings[1] = bytes32("INTCc");

        vm.startBroadcast(deployerKey);
        GuardExecutor executor = new GuardExecutor(IPayable(payable(CALLBACK_PROXY)), guard, holdings);
        vm.stopBroadcast();

        console.log("GuardExecutor (Base Sepolia): ", address(executor));
        console.log("Callback sender (guard):      ", guard);
    }
}
