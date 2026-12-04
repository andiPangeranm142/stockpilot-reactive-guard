// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Script, console} from "forge-std/Script.sol";
import {NavStalenessGuard} from "../src/NavStalenessGuard.sol";

/// @notice Deploys the reactive contract on Reactive Lasna.
///         Env: PRIVATE_KEY, ORIGIN_REGISTRY (NavRegistry on Base Sepolia),
///         FUND_LREACT_WEI (optional, default 0.1 ether — funds react() calls).
contract DeployGuard is Script {
    uint256 constant BASE_SEPOLIA = 84532;

    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address originRegistry = vm.envAddress("ORIGIN_REGISTRY");
        uint256 fund = vm.envOr("FUND_LREACT_WEI", uint256(0.1 ether));
        uint256 topic0 = uint256(keccak256("NavPublished(bytes32,uint256,uint256,uint16)"));

        vm.startBroadcast(deployerKey);
        NavStalenessGuard guard = new NavStalenessGuard{value: fund}(BASE_SEPOLIA, originRegistry, topic0);
        vm.stopBroadcast();

        console.log("NavStalenessGuard (Lasna): ", address(guard));
        console.log("Funded with lREACT:  ", fund);
    }
}
