// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test} from "forge-std/Test.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {GuardExecutor} from "../src/GuardExecutor.sol";

contract GuardExecutorTest is Test {
    address constant PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;
    address constant GUARD = address(0x6A6A6a6A6a6a6a6A6a6A6a6a6a6A6A6a6a6a6A6A);

    GuardExecutor executor;

    bytes32 constant NVDA = bytes32("NVDAc");
    bytes32 constant INTC = bytes32("INTCc");
    uint256 constant NOW = 1_800_000_000;

    function setUp() public {
        bytes32[] memory initial = new bytes32[](2);
        initial[0] = NVDA;
        initial[1] = INTC;
        executor = new GuardExecutor(IPayable(payable(PROXY)), GUARD, initial);
        vm.warp(NOW);
    }

    function _callback(bytes32 holding, bool stale, uint256 asOf, uint256 nav, uint16 weight) internal {
        vm.prank(PROXY);
        executor.setEligibility(GUARD, holding, stale, asOf, nav, weight);
    }

    function testInitialHoldingsTracked() public view {
        assertEq(executor.trackedCount(), 2);
        assertEq(executor.trackedHoldings(0), NVDA);
        assertEq(executor.trackedHoldings(1), INTC);
    }

    function testFreshCallbackUnpausesAndStoresWeight() public {
        _callback(NVDA, false, NOW - 1 hours, 185_42000000, 2500);
        assertFalse(executor.paused(NVDA));
        assertTrue(executor.canIncrease(NVDA));
        assertEq(executor.lastNavAt(NVDA), NOW - 1 hours);
        assertEq(executor.lastNav(NVDA), 185_42000000);
        assertEq(executor.targetWeightBps(NVDA), 2500);
    }

    function testStaleCallbackPauses() public {
        _callback(NVDA, true, NOW - 8 days, 185_42000000, 2500);
        assertTrue(executor.paused(NVDA));
        assertFalse(executor.canIncrease(NVDA));
        assertEq(executor.targetWeightBps(NVDA), 2500);
    }

    function testPauseThenRecovery() public {
        _callback(NVDA, true, NOW - 8 days, 185_42000000, 2500);
        assertTrue(executor.paused(NVDA));
        _callback(NVDA, false, NOW, 186_00000000, 2500);
        assertFalse(executor.paused(NVDA));
        assertTrue(executor.canIncrease(NVDA));
        assertEq(executor.lastNavAt(NVDA), NOW);
    }

    /// @notice Anti-refresh, mirroring the guard: a changed NAV with an
    ///         older asOf moves the governing timestamp to that older asOf
    ///         (the freshest verified NAV governs), and the stale pause
    ///         still applies.
    function testChangedNavWithOlderAsOfMovesGoverning() public {
        _callback(NVDA, false, NOW, 185_42000000, 2500);
        _callback(NVDA, true, NOW - 8 days, 184_00000000, 2500);
        assertTrue(executor.paused(NVDA)); // fail-safe pause still applied
        assertEq(executor.lastNavAt(NVDA), NOW - 8 days); // ...and the mark moved
        assertEq(executor.lastNav(NVDA), 184_00000000);
    }

    /// @notice Anti-refresh, mirroring the guard: a same-value callback
    ///         keeps the original governing timestamp, while the target
    ///         weight still updates to the latest published one.
    function testSameValueCallbackKeepsGoverningTimestamp() public {
        _callback(NVDA, false, NOW, 185_42000000, 2500);
        _callback(NVDA, false, NOW + 1 days, 185_42000000, 3000);
        assertEq(executor.lastNavAt(NVDA), NOW); // timestamp did not move
        assertEq(executor.lastNav(NVDA), 185_42000000);
        assertEq(executor.targetWeightBps(NVDA), 3000); // ...but the weight did
        assertFalse(executor.paused(NVDA));
    }

    function testWeightUpdatesOnEveryCallback() public {
        _callback(NVDA, false, NOW - 1 hours, 185_42000000, 2500);
        assertEq(executor.targetWeightBps(NVDA), 2500);
        _callback(NVDA, false, NOW, 186_00000000, 3000);
        assertEq(executor.targetWeightBps(NVDA), 3000);
    }

    function testSetEligibilityRevertsFromNonProxy() public {
        vm.expectRevert();
        executor.setEligibility(GUARD, NVDA, false, NOW, 185_42000000, 2500);
    }

    function testSetEligibilityRevertsFromWrongSender() public {
        vm.prank(PROXY);
        vm.expectRevert();
        executor.setEligibility(address(0xDEAD), NVDA, false, NOW, 185_42000000, 2500);
    }

    function testRecordIncreaseWorksWhenFresh() public {
        _callback(NVDA, false, NOW - 1 hours, 185_42000000, 2500);
        executor.recordIncrease(NVDA, 2500);
        assertEq(executor.targetWeightBps(NVDA), 2500);
    }

    function testRecordIncreaseRevertsWhenPaused() public {
        _callback(NVDA, true, NOW - 8 days, 185_42000000, 2500);
        vm.expectRevert(GuardExecutor.HoldingPaused.selector);
        executor.recordIncrease(NVDA, 2500);
        assertEq(executor.targetWeightBps(NVDA), 2500); // callback weight stays
    }

    function testRecordIncreaseRevertsAbove10000Bps() public {
        vm.expectRevert(GuardExecutor.InvalidWeight.selector);
        executor.recordIncrease(NVDA, 10_001);
    }

    function testRecordIncreaseAccepts10000Bps() public {
        executor.recordIncrease(NVDA, 10_000);
        assertEq(executor.targetWeightBps(NVDA), 10_000);
    }

    function testRecordIncreaseOnlyOwner() public {
        vm.prank(address(0xBEEF));
        vm.expectRevert(GuardExecutor.OnlyOwner.selector);
        executor.recordIncrease(NVDA, 2500);
    }

    function testAddHoldingAndDuplicateReverts() public {
        bytes32 tsla = bytes32("TSLAc");
        executor.addHolding(tsla);
        assertEq(executor.trackedCount(), 3);
        assertEq(executor.trackedHoldings(2), tsla);
        vm.expectRevert(GuardExecutor.AlreadyTracked.selector);
        executor.addHolding(tsla);
    }

    function testAddHoldingOnlyOwner() public {
        vm.prank(address(0xBEEF));
        vm.expectRevert(GuardExecutor.OnlyOwner.selector);
        executor.addHolding(bytes32("TSLAc"));
    }

    function testUntrackedHoldingDefaultsToEligible() public view {
        assertTrue(executor.canIncrease(bytes32("XXXXc")));
        assertFalse(executor.paused(bytes32("XXXXc")));
    }
}
