// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test} from "forge-std/Test.sol";
import {NavRegistry} from "../src/NavRegistry.sol";

contract NavRegistryTest is Test {
    NavRegistry registry;

    bytes32 constant NVDA = bytes32("NVDAc");
    bytes32 constant INTC = bytes32("INTCc");

    function setUp() public {
        registry = new NavRegistry();
    }

    function testPublishStoresNavTimestampAndWeight() public {
        vm.warp(1_800_000_000);
        registry.publishNav(NVDA, 185_42000000, 1_799_900_000, 2500);
        assertEq(registry.lastNav(NVDA), 185_42000000);
        assertEq(registry.lastNavAt(NVDA), 1_799_900_000);
        assertEq(registry.lastTargetWeightBps(NVDA), 2500);
        assertEq(registry.publishCount(NVDA), 1);
    }

    function testPublishEmitsEvent() public {
        vm.warp(1_800_000_000);
        vm.expectEmit(true, false, false, true, address(registry));
        emit NavRegistry.NavPublished(NVDA, 185_42000000, 1_799_900_000, 2500);
        registry.publishNav(NVDA, 185_42000000, 1_799_900_000, 2500);
    }

    function testPublishRevertsOnZeroNav() public {
        vm.warp(1_800_000_000);
        vm.expectRevert(NavRegistry.InvalidNav.selector);
        registry.publishNav(NVDA, 0, 1_799_900_000, 2500);
    }

    function testPublishRevertsOnFutureAsOf() public {
        vm.warp(1_800_000_000);
        vm.expectRevert(NavRegistry.FutureAsOf.selector);
        registry.publishNav(NVDA, 185_42000000, 1_800_000_001, 2500);
    }

    function testPublishRevertsOnWeightAbove10000() public {
        vm.warp(1_800_000_000);
        vm.expectRevert(NavRegistry.InvalidWeight.selector);
        registry.publishNav(NVDA, 185_42000000, 1_799_900_000, 10_001);
    }

    function testPublishAcceptsWeight10000() public {
        vm.warp(1_800_000_000);
        registry.publishNav(NVDA, 185_42000000, 1_799_900_000, 10_000);
        assertEq(registry.lastTargetWeightBps(NVDA), 10_000);
    }

    function testPublishAcceptsAsOfEqualToNow() public {
        vm.warp(1_800_000_000);
        registry.publishNav(NVDA, 185_42000000, 1_800_000_000, 2500);
        assertEq(registry.lastNavAt(NVDA), 1_800_000_000);
    }

    /// @notice Documented behavior: the registry records the agent's latest
    ///         published belief and does NOT enforce monotonicity on `asOf`.
    ///         A feed that freezes makes the agent republish the same (then
    ///         older) timestamp — that is exactly the staleness signal.
    ///         The guard's governing timestamp is what decides eligibility.
    function testPublishAcceptsOlderAsOfAfterNewer() public {
        vm.warp(1_800_000_000);
        registry.publishNav(NVDA, 185_42000000, 1_800_000_000, 2500);
        registry.publishNav(NVDA, 184_00000000, 1_800_000_000 - 8 days, 2500);
        assertEq(registry.lastNav(NVDA), 184_00000000);
        assertEq(registry.lastNavAt(NVDA), 1_800_000_000 - 8 days);
        assertEq(registry.lastTargetWeightBps(NVDA), 2500);
        assertEq(registry.publishCount(NVDA), 2);
    }

    function testWeightUpdatesOnRepublish() public {
        vm.warp(1_800_000_000);
        registry.publishNav(NVDA, 185_42000000, 1_799_900_000, 2500);
        registry.publishNav(NVDA, 185_42000000, 1_799_950_000, 3000);
        assertEq(registry.lastTargetWeightBps(NVDA), 3000);
        assertEq(registry.publishCount(NVDA), 2);
    }

    function testHoldingsAreIndependent() public {
        vm.warp(1_800_000_000);
        registry.publishNav(NVDA, 185_42000000, 1_799_900_000, 2500);
        registry.publishNav(INTC, 32_10000000, 1_799_950_000, 1500);
        assertEq(registry.lastNav(NVDA), 185_42000000);
        assertEq(registry.lastNav(INTC), 32_10000000);
        assertEq(registry.lastNavAt(INTC), 1_799_950_000);
        assertEq(registry.lastTargetWeightBps(INTC), 1500);
    }
}
