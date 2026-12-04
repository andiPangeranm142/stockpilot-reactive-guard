// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test} from "forge-std/Test.sol";
import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {NavRegistry} from "../src/NavRegistry.sol";
import {GuardExecutor} from "../src/GuardExecutor.sol";

/// @notice Fork tests against REAL Base Sepolia state.
///         Needs network access. RPC defaults to the public endpoint;
///         override with BASE_SEPOLIA_RPC. The fork is PINNED to block
///         67146000 (4 Dec 2026): pinning keeps the suite deterministic
///         against chain state even as the testnet moves on.
contract GuardForkTest is Test {
    address constant PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;
    address constant GUARD = address(0x6A6A6a6A6a6a6a6A6a6A6a6a6a6A6A6a6a6a6A6A);

    NavRegistry registry;
    GuardExecutor executor;

    bytes32 constant NVDA = bytes32("NVDAc");

    function setUp() public {
        string memory rpc = vm.envOr("BASE_SEPOLIA_RPC", string("https://sepolia.base.org"));
        vm.createSelectFork(rpc, 67146000); // pinned: 4 Dec 2026
        registry = new NavRegistry();
        bytes32[] memory initial = new bytes32[](1);
        initial[0] = NVDA;
        executor = new GuardExecutor(IPayable(payable(PROXY)), GUARD, initial);
    }

    /// @notice The official callback proxy really exists on Base Sepolia.
    function testForkCallbackProxyHasCode() public view {
        assertGt(PROXY.code.length, 0, "callback proxy has no code on fork");
    }

    /// @notice Registry publish + simulated callback path on the fork:
    ///         publish a fresh NAV, deliver the guard's decision the way
    ///         the proxy would, and confirm the executor's state.
    function testForkPublishAndCallbackPath() public {
        uint256 now_ = block.timestamp;
        registry.publishNav(NVDA, 185_42000000, now_ - 1 hours);
        assertEq(registry.lastNav(NVDA), 185_42000000);
        assertEq(registry.lastNavAt(NVDA), now_ - 1 hours);

        vm.prank(PROXY);
        executor.setEligibility(GUARD, NVDA, false, now_ - 1 hours, 185_42000000);
        assertTrue(executor.canIncrease(NVDA));

        // A stale publish later pauses the same holding on-chain.
        registry.publishNav(NVDA, 185_42000000, now_ - 8 days);
        vm.prank(PROXY);
        executor.setEligibility(GUARD, NVDA, true, now_ - 8 days, 185_42000000);
        assertFalse(executor.canIncrease(NVDA));
        assertTrue(executor.paused(NVDA));

        // Enforcement is real: the increase reverts while paused.
        vm.expectRevert(GuardExecutor.HoldingPaused.selector);
        executor.recordIncrease(NVDA, 2500);
    }
}
