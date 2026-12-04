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
    uint16 public lastWeight;

    function subscribe(uint256, address, uint256, uint256, uint256, uint256) external {}

    function requestCallbackV_1_0(ISystemContract.CallbackConfiguration_V_1_0 calldata config) external {
        lastRecipient = config.recipient;
        lastChainId = config.chainId;
        lastGasLimit = config.gasLimit;
        callbackCount++;
        (address reactive_, bytes32 holding_, bool stale_, uint256 asOf_, uint256 nav_, uint16 weight_) =
            abi.decode(config.payload[4:], (address, bytes32, bool, uint256, uint256, uint16));
        lastReactive = reactive_;
        lastHolding = holding_;
        lastStale = stale_;
        lastAsOf = asOf_;
        lastNav = nav_;
        lastWeight = weight_;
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
    uint256 constant T0 = 1_800_000_000;
    uint256 constant NAV_X = 185_42000000;
    uint256 constant NAV_Y = 186_00000000;
    uint16 constant WEIGHT = 2500;
    uint256 topic0;

    function setUp() public {
        MockSystem mockImpl = new MockSystem();
        // Etch the mock's code at the system address. The code then runs
        // against the SYSTEM address's storage, so the test must talk to
        // the mock THROUGH that address afterwards.
        vm.etch(SYSTEM_ADDR, address(mockImpl).code);
        mockSystem = MockSystem(SYSTEM_ADDR);
        topic0 = uint256(keccak256("NavPublished(bytes32,uint256,uint256,uint16)"));
        guard = new NavStalenessGuard(BASE_SEPOLIA, registry, topic0);
        guard.setExecutor(executor, BASE_SEPOLIA);
        vm.warp(NOW);
    }

    function _log(bytes32 holding, uint256 nav, uint256 asOf, uint16 weight) internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: BASE_SEPOLIA,
            contractAddress: registry,
            topic0: topic0,
            topic1: uint256(holding),
            topic2: 0,
            topic3: 0,
            data: abi.encode(nav, asOf, weight),
            blockNumber: 1,
            opCode: 2, // NavPublished has 1 indexed param -> 2 topics -> LOG2 (see src note)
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
        _react(_log(NVDA, NAV_X, NOW - 1 hours, WEIGHT));
        assertEq(guard.eventsHandled(), 1);
        assertEq(guard.callbacksRequested(), 1);
        assertEq(guard.staleEvents(), 0);
        assertEq(mockSystem.callbackCount(), 1);
        assertEq(mockSystem.lastHolding(), NVDA);
        assertFalse(mockSystem.lastStale());
        assertEq(mockSystem.lastAsOf(), NOW - 1 hours);
        assertEq(mockSystem.lastNav(), NAV_X);
        assertEq(mockSystem.lastWeight(), WEIGHT);
        assertEq(guard.targetWeightBps(NVDA), WEIGHT);
        assertEq(mockSystem.lastRecipient(), executor);
        assertEq(mockSystem.lastChainId(), BASE_SEPOLIA);
        // The reserved first payload argument is address(0): the network
        // overwrites it with this contract's address on delivery.
        assertEq(mockSystem.lastReactive(), address(0));
    }

    function testStaleNavRequestsCallbackWithStaleTrue() public {
        _react(_log(NVDA, NAV_X, NOW - 8 days, WEIGHT));
        assertEq(guard.staleEvents(), 1);
        assertEq(guard.callbacksRequested(), 1);
        assertTrue(mockSystem.lastStale());
        assertEq(mockSystem.lastWeight(), WEIGHT);
    }

    /// @notice Boundary, matching StockPilot's agent rule: exactly 7 days
    ///         old is FRESH; 7 days plus one second is STALE.
    function testExactlySevenDaysIsFresh() public {
        _react(_log(NVDA, NAV_X, NOW - 7 days, WEIGHT));
        assertEq(guard.staleEvents(), 0);
        assertFalse(mockSystem.lastStale());
    }

    function testSevenDaysPlusOneSecondIsStale() public {
        _react(_log(NVDA, NAV_X, NOW - 7 days - 1, WEIGHT));
        assertEq(guard.staleEvents(), 1);
        assertTrue(mockSystem.lastStale());
    }

    /// @notice ANTI-REFRESH (Garcia's rule, verbatim): "If tomorrow's run
    ///         reads the same NAV again, the original timestamp still
    ///         governs. Reading an old price twice wouldn't buy it another
    ///         week of eligibility."
    ///         Publish NAV X at T0, re-publish the SAME NAV X at T0+6d:
    ///         the governing timestamp stays T0, and the holding still
    ///         goes stale at T0+7d.
    function testSameValueRepublishDoesNotRefreshEligibility() public {
        vm.warp(T0);
        _react(_log(NVDA, NAV_X, T0, WEIGHT));
        assertFalse(mockSystem.lastStale());
        assertEq(guard.lastNavAt(NVDA), T0);

        vm.warp(T0 + 6 days);
        _react(_log(NVDA, NAV_X, T0 + 6 days, WEIGHT));
        assertEq(guard.lastNavAt(NVDA), T0); // still the original timestamp
        assertEq(guard.lastNav(NVDA), NAV_X);
        assertFalse(mockSystem.lastStale()); // 6 days old: still fresh
        // The callback carries the GOVERNING timestamp, not the event's.
        assertEq(mockSystem.lastAsOf(), T0);

        // One day later the same NAV is stale: eligibility was never refreshed.
        vm.warp(T0 + 7 days + 1);
        _react(_log(NVDA, NAV_X, T0 + 7 days + 1, WEIGHT));
        assertEq(guard.lastNavAt(NVDA), T0);
        assertTrue(mockSystem.lastStale());
        assertEq(guard.staleEvents(), 1);
    }

    /// @notice A CHANGED NAV moves the governing timestamp to its own asOf.
    function testChangedValueMovesGoverningTimestamp() public {
        _react(_log(NVDA, NAV_X, T0, WEIGHT));
        assertEq(guard.lastNavAt(NVDA), T0);
        _react(_log(NVDA, NAV_Y, T0 + 6 days, WEIGHT));
        assertEq(guard.lastNavAt(NVDA), T0 + 6 days);
        assertEq(guard.lastNav(NVDA), NAV_Y);
    }

    /// @notice A changed NAV with an OLDER asOf still moves the governing
    ///         timestamp to that older asOf: the freshest verified NAV is
    ///         what governs, even when its timestamp is older. The stale
    ///         evaluation pauses the holding.
    function testChangedNavWithOlderAsOfMovesGoverningAndPauses() public {
        _react(_log(NVDA, NAV_X, NOW, WEIGHT));
        assertFalse(mockSystem.lastStale());
        _react(_log(NVDA, NAV_Y, NOW - 8 days, WEIGHT));
        assertTrue(mockSystem.lastStale());
        assertEq(guard.lastNavAt(NVDA), NOW - 8 days);
        assertEq(guard.lastNav(NVDA), NAV_Y);
        assertEq(guard.callbacksRequested(), 2);
    }

    /// @notice The target weight is always the latest published one — even
    ///         when the NAV value is unchanged and the timestamp does not move.
    function testWeightUpdatesOnSameValueRepublish() public {
        _react(_log(NVDA, NAV_X, T0, 2500));
        assertEq(guard.targetWeightBps(NVDA), 2500);
        _react(_log(NVDA, NAV_X, T0 + 6 days, 3000));
        assertEq(guard.lastNavAt(NVDA), T0); // timestamp did not move
        assertEq(guard.targetWeightBps(NVDA), 3000); // ...but the weight did
        assertEq(mockSystem.lastWeight(), 3000);
        assertEq(mockSystem.lastAsOf(), T0); // callback carries governing asOf
    }

    function testFreshPublishAfterStaleUnpauses() public {
        _react(_log(NVDA, NAV_X, NOW - 8 days, WEIGHT));
        assertTrue(mockSystem.lastStale());
        _react(_log(NVDA, NAV_Y, NOW, WEIGHT));
        assertFalse(mockSystem.lastStale());
        assertEq(guard.lastNavAt(NVDA), NOW);
    }

    function testHoldingsAreIndependent() public {
        _react(_log(NVDA, NAV_X, NOW - 8 days, WEIGHT));
        _react(_log(INTC, 32_10000000, NOW - 1 hours, 1500));
        assertEq(guard.eventsHandled(), 2);
        assertEq(guard.staleEvents(), 1);
        assertEq(guard.lastNavAt(INTC), NOW - 1 hours);
        assertEq(guard.targetWeightBps(INTC), 1500);
    }

    function testReactRejectsNonSystemCaller() public {
        vm.expectRevert();
        guard.react(_log(NVDA, NAV_X, NOW, WEIGHT));
    }

    function testReactIgnoresWrongTopic() public {
        IReactive.LogRecord memory log_ = _log(NVDA, NAV_X, NOW, WEIGHT);
        log_.topic0 = uint256(keccak256("SomethingElse()"));
        _react(log_);
        assertEq(guard.eventsHandled(), 0);
    }

    function testReactIgnoresWrongContract() public {
        IReactive.LogRecord memory log_ = _log(NVDA, NAV_X, NOW, WEIGHT);
        log_.contractAddress = address(0xDEAD);
        _react(log_);
        assertEq(guard.eventsHandled(), 0);
    }

    function testReactIgnoresWrongChain() public {
        IReactive.LogRecord memory log_ = _log(NVDA, NAV_X, NOW, WEIGHT);
        log_.chainId = 1;
        _react(log_);
        assertEq(guard.eventsHandled(), 0);
    }

    function testReactIgnoresWrongOpCode() public {
        IReactive.LogRecord memory log_ = _log(NVDA, NAV_X, NOW, WEIGHT);
        log_.opCode = 1; // NavPublished is a LOG2; opCode 1 must be ignored.
        _react(log_);
        assertEq(guard.eventsHandled(), 0);
    }

    function testReactSkipsCallbackWhenPausedButStillRecords() public {
        guard.setPaused(true);
        _react(_log(NVDA, NAV_X, NOW - 8 days, WEIGHT));
        assertEq(guard.eventsHandled(), 1);
        assertEq(guard.staleEvents(), 1);
        assertEq(guard.callbacksRequested(), 0);
        assertEq(mockSystem.callbackCount(), 0);
        // State was still recorded.
        assertEq(guard.lastNavAt(NVDA), NOW - 8 days);
        assertEq(guard.targetWeightBps(NVDA), WEIGHT);
    }

    function testReactSkipsCallbackWithoutExecutor() public {
        NavStalenessGuard fresh = new NavStalenessGuard(BASE_SEPOLIA, registry, topic0);
        vm.prank(SYSTEM_ADDR);
        fresh.react(_log(NVDA, NAV_X, NOW, WEIGHT));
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
