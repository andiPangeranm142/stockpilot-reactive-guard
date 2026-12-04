// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {Test} from "forge-std/Test.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {ISystemContract} from "@reactive/src/interfaces/ISystemContract.sol";
import {NavStalenessGuard} from "../src/NavStalenessGuard.sol";

/// @notice Test double for the Reactive system contract: records every
///         callback request (recipient + decoded payload) so tests can assert
///         exactly what the guard asked the network to deliver.
contract MockSystem {
    address public lastRecipient;
    uint256 public lastChainId;
    uint64 public lastGasLimit;
    uint256 public callbackCount;

    address public lastReactive;
    bytes32 public lastHolding;
    bool public lastStale;
    uint256 public lastAsOf;
    uint256 public lastNav;

    function subscribe(uint256, address, uint256, uint256, uint256, uint256) external {}

    function requestCallbackV_1_0(ISystemContract.CallbackConfiguration_V_1_0 calldata config) external {
        lastRecipient = config.recipient;
        lastChainId = config.chainId;
        lastGasLimit = config.gasLimit;
        callbackCount++;
        (address reactive_, bytes32 holding_, bool stale_, uint256 asOf_, uint256 nav_) =
            abi.decode(config.payload[4:], (address, bytes32, bool, uint256, uint256));
        lastReactive = reactive_;
        lastHolding = holding_;
        lastStale = stale_;
        lastAsOf = asOf_;
        lastNav = nav_;
    }
}

contract NavStalenessGuardTest is Test {
    address constant SYSTEM_ADDR = 0x8888888888888888888888888888888888888888;
    uint256 constant BASE_SEPOLIA = 84532;

    MockSystem mockSystem;
    NavStalenessGuard guard;
    address registry = address(0x1234567890123456789012345678901234567890);
    address executor = address(0xE9E9);

    bytes32 constant NVDA = bytes32("NVDAc");
    bytes32 constant INTC = bytes32("INTCc");
    uint256 constant NOW = 1_800_000_000;
    uint256 topic0;

    function setUp() public {
        MockSystem mockImpl = new MockSystem();
        // Etch the mock's code at the system address. The code then runs
        // against the SYSTEM address's storage, so the test must talk to
        // the mock THROUGH that address afterwards.
        vm.etch(SYSTEM_ADDR, address(mockImpl).code);
        mockSystem = MockSystem(SYSTEM_ADDR);
        topic0 = uint256(keccak256("NavPublished(bytes32,uint256,uint256)"));
        guard = new NavStalenessGuard(BASE_SEPOLIA, registry, topic0);
        guard.setExecutor(executor, BASE_SEPOLIA);
        vm.warp(NOW);
    }

    function _log(bytes32 holding, uint256 nav, uint256 asOf) internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: BASE_SEPOLIA,
            contractAddress: registry,
            topic0: topic0,
            topic1: uint256(holding),
            topic2: 0,
            topic3: 0,
            data: abi.encode(nav, asOf),
            blockNumber: 1,
            opCode: 1,
            blockHash: 0,
            txHash: uint256(keccak256(abi.encode(holding, asOf))),
            logIndex: 0
        });
    }

    function _react(IReactive.LogRecord memory log_) internal {
        vm.prank(SYSTEM_ADDR);
        guard.react(log_);
    }

    function testFreshNavRequestsCallbackWithStaleFalse() public {
        _react(_log(NVDA, 185_42000000, NOW - 1 hours));
        assertEq(guard.eventsHandled(), 1);
        assertEq(guard.callbacksRequested(), 1);
        assertEq(guard.staleEvents(), 0);
        assertEq(mockSystem.callbackCount(), 1);
        assertEq(mockSystem.lastHolding(), NVDA);
        assertFalse(mockSystem.lastStale());
        assertEq(mockSystem.lastAsOf(), NOW - 1 hours);
        assertEq(mockSystem.lastNav(), 185_42000000);
        assertEq(mockSystem.lastRecipient(), executor);
        assertEq(mockSystem.lastChainId(), BASE_SEPOLIA);
        // The reserved first payload argument is address(0): the network
        // overwrites it with this contract's address on delivery.
        assertEq(mockSystem.lastReactive(), address(0));
    }

    function testStaleNavRequestsCallbackWithStaleTrue() public {
        _react(_log(NVDA, 185_42000000, NOW - 8 days));
        assertEq(guard.staleEvents(), 1);
        assertEq(guard.callbacksRequested(), 1);
        assertTrue(mockSystem.lastStale());
    }

    /// @notice Boundary, matching StockPilot's agent rule: exactly 7 days
    ///         old is FRESH; 7 days plus one second is STALE.
    function testExactlySevenDaysIsFresh() public {
        _react(_log(NVDA, 185_42000000, NOW - 7 days));
        assertEq(guard.staleEvents(), 0);
        assertFalse(mockSystem.lastStale());
    }

    function testSevenDaysPlusOneSecondIsStale() public {
        _react(_log(NVDA, 185_42000000, NOW - 7 days - 1));
        assertEq(guard.staleEvents(), 1);
        assertTrue(mockSystem.lastStale());
    }

    /// @notice High-water mark: lastNavAt only moves forward.
    function testHighWaterMarkNeverRewinds() public {
        _react(_log(NVDA, 185_42000000, NOW));
        _react(_log(NVDA, 184_00000000, NOW - 8 days));
        assertEq(guard.lastNavAt(NVDA), NOW);
        assertEq(guard.lastNav(NVDA), 185_42000000);
    }

    /// @notice Fail-safe: a stale event still pauses the holding even when
    ///         its asOf is older than the high-water mark. When in doubt,
    ///         pause — the next fresh publish unpauses.
    function testStaleEventStillPausesDespiteOlderAsOf() public {
        _react(_log(NVDA, 185_42000000, NOW));
        assertFalse(mockSystem.lastStale());
        _react(_log(NVDA, 184_00000000, NOW - 8 days));
        assertTrue(mockSystem.lastStale());
        assertEq(guard.callbacksRequested(), 2);
    }

    function testFreshPublishAfterStaleUnpauses() public {
        _react(_log(NVDA, 185_42000000, NOW - 8 days));
        assertTrue(mockSystem.lastStale());
        _react(_log(NVDA, 186_00000000, NOW));
        assertFalse(mockSystem.lastStale());
        assertEq(guard.lastNavAt(NVDA), NOW);
    }

    function testHoldingsAreIndependent() public {
        _react(_log(NVDA, 185_42000000, NOW - 8 days));
        _react(_log(INTC, 32_10000000, NOW - 1 hours));
        assertEq(guard.eventsHandled(), 2);
        assertEq(guard.staleEvents(), 1);
        assertEq(guard.lastNavAt(INTC), NOW - 1 hours);
    }

    function testReactRejectsNonSystemCaller() public {
        vm.expectRevert();
        guard.react(_log(NVDA, 185_42000000, NOW));
    }

    function testReactIgnoresWrongTopic() public {
        IReactive.LogRecord memory log_ = _log(NVDA, 185_42000000, NOW);
        log_.topic0 = uint256(keccak256("SomethingElse()"));
        _react(log_);
        assertEq(guard.eventsHandled(), 0);
    }

    function testReactIgnoresWrongContract() public {
        IReactive.LogRecord memory log_ = _log(NVDA, 185_42000000, NOW);
        log_.contractAddress = address(0xDEAD);
        _react(log_);
        assertEq(guard.eventsHandled(), 0);
    }

    function testReactIgnoresWrongChain() public {
        IReactive.LogRecord memory log_ = _log(NVDA, 185_42000000, NOW);
        log_.chainId = 1;
        _react(log_);
        assertEq(guard.eventsHandled(), 0);
    }

    function testReactIgnoresWrongOpCode() public {
        IReactive.LogRecord memory log_ = _log(NVDA, 185_42000000, NOW);
        log_.opCode = 2; // NavPublished is a LOG1
        _react(log_);
        assertEq(guard.eventsHandled(), 0);
    }

    function testReactSkipsCallbackWhenPausedButStillRecords() public {
        guard.setPaused(true);
        _react(_log(NVDA, 185_42000000, NOW - 8 days));
        assertEq(guard.eventsHandled(), 1);
        assertEq(guard.staleEvents(), 1);
        assertEq(guard.callbacksRequested(), 0);
        assertEq(mockSystem.callbackCount(), 0);
        // State was still recorded.
        assertEq(guard.lastNavAt(NVDA), NOW - 8 days);
    }

    function testReactSkipsCallbackWithoutExecutor() public {
        NavStalenessGuard fresh = new NavStalenessGuard(BASE_SEPOLIA, registry, topic0);
        vm.prank(SYSTEM_ADDR);
        fresh.react(_log(NVDA, 185_42000000, NOW));
        assertEq(fresh.eventsHandled(), 1);
        assertEq(fresh.callbacksRequested(), 0);
    }

    function testOnlyOwnerCanConfigure() public {
        address user = address(0xBEEF);
        vm.prank(user);
        vm.expectRevert(NavStalenessGuard.OnlyOwner.selector);
        guard.setExecutor(address(0x1), BASE_SEPOLIA);
        vm.prank(user);
        vm.expectRevert(NavStalenessGuard.OnlyOwner.selector);
        guard.setPaused(true);
        vm.prank(user);
        vm.expectRevert(NavStalenessGuard.OnlyOwner.selector);
        guard.setCallbackGasLimit(100_000);
    }

    function testStaleAfterConstantIsSevenDays() public {
        assertEq(guard.STALE_AFTER(), 7 days);
    }
}
