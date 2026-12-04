// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test} from "forge-std/Test.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {NavStalenessGuard} from "../src/NavStalenessGuard.sol";

/// @notice Replays the REAL Loop 1 publish against a guard built from the
///         CURRENT source on a Lasna fork. If the relayer ever calls react()
///         with this log and it reverts or drops it, the loop can never
///         complete — so this test proves the current code handles the exact
///         on-chain event. It runs react() as the system contract
///         (0x8888...), exactly like the relayer does.
///
///         Values are the real Loop 1 publish (4 Dec 2026):
///         registry 0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3,
///         publish tx 0x2e5a8cb4d7e01201c524d349b53e2bea7ad4a13d5db5b671de7df22abffafb9d,
///         Base block 67159898, NVDAc $186.10, asOf 1796353834, weight 2500.
///         The relayer delivered this event in reactive tx
///         0xc94fa03d39f9db88ebc42b6d102f081c4c29ee889b8c51b631cf22083aacd58c
///         (Lasna block 9902447) with opCode 2 — one indexed parameter
///         means TWO topics, i.e. LOG2. The guard deployed at the time
///         checked `opCode != 1` and silently dropped the event (0 callbacks,
///         eventsHandled stayed 0, ~0.0111 lREACT burned on the no-op call);
///         this replay uses the exact delivered LogRecord (opCode 2,
///         logIndex 16) so that mistake can never come back. The deployed
///         guard is proven separately by the live loops after each redeploy.
///         Needs network access; RPC defaults to the public Lasna endpoint.
contract DeployedGuardReplayTest is Test {
    address constant SYSTEM_ADDR = 0x8888888888888888888888888888888888888888;
    address constant REGISTRY = 0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3;

    function testReplayRealLoop1PublishOnLasnaFork() public {
        string memory rpc = vm.envOr("LASNA_RPC", string("https://lasna-rpc.rnk.dev/"));
        vm.createSelectFork(rpc, 9908400); // Lasna, 4 Dec 2026, after guard deploy
        // Fresh guard from CURRENT source, same subscription as deployed.
        uint256 topic0 = uint256(keccak256("NavPublished(bytes32,uint256,uint256,uint16)"));
        NavStalenessGuard guard = new NavStalenessGuard(84532, REGISTRY, topic0);
        guard.setExecutor(address(0xE9E9), 84532);
        vm.deal(address(guard), 0.1 ether); // lREACT for the callback request
        uint256 before = guard.eventsHandled();

        IReactive.LogRecord memory log_ = IReactive.LogRecord({
            chainId: 84532,
            contractAddress: REGISTRY,
            topic0: uint256(0x4ba720bdd5d61e7fedcac0b2240031c779d684fa70665f537a955258320ad055),
            topic1: uint256(bytes32("NVDAc")),
            topic2: 0,
            topic3: 0,
            data: abi.encode(uint256(18610000000), uint256(1796353834), uint16(2500)),
            blockNumber: 67159898,
            opCode: 2,
            blockHash: uint256(0x406f925496c27ee62b52b59f3ad3d90d2a3b48739431b85d6304644d985bc268),
            txHash: uint256(0x2e5a8cb4d7e01201c524d349b53e2bea7ad4a13d5db5b671de7df22abffafb9d),
            logIndex: 16
        });

        vm.prank(SYSTEM_ADDR);
        guard.react(log_);

        assertEq(guard.eventsHandled(), before + 1, "react() did not record the event");
        assertEq(guard.callbacksRequested(), before + 1, "react() did not request the callback");
        assertEq(guard.lastNavAt(bytes32("NVDAc")), 1796353834, "governing timestamp wrong");
        assertEq(guard.lastNav(bytes32("NVDAc")), 18610000000, "governing NAV wrong");
        assertEq(guard.targetWeightBps(bytes32("NVDAc")), 2500, "target weight wrong");
        assertEq(guard.staleEvents(), 0, "fresh NAV counted as stale");
    }
}
