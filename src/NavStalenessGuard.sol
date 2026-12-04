// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {ISystemContract} from "@reactive/src/interfaces/ISystemContract.sol";
import {IReactive} from "@reactive/src/interfaces/IReactive.sol";
import {AbstractReactive} from "@reactive/src/base/AbstractReactive.sol";

/// @title NavStalenessGuard — the reactive brain of StockPilot Reactive Guard.
/// @notice Lives on Reactive Lasna. Subscribes to `NavPublished` events
///         emitted by NavRegistry on Base Sepolia. For every publish it
///         checks StockPilot's own rule — a NAV older than 7 days is stale —
///         and requests a callback to GuardExecutor on Base Sepolia, which
///         pauses (or unpauses) allocation increases for that holding.
///
///         Two rules govern state here:
///         1. `lastNavAt` is a high-water mark: it only ever moves forward,
///            to the newest `asOf` seen. An older `asOf` published later
///            never rewinds it.
///         2. Every event is still evaluated on its own `asOf`, fail-safe:
///            a stale evaluation pauses the holding even if its `asOf` is
///            older than the high-water mark. When in doubt, pause. A fresh
///            publish afterwards unpauses it.
///
///         Boundary: exactly 7 days old is FRESH; 7 days plus one second
///         is STALE. This matches StockPilot's agent rule (README: "NAV
///         older than 7 days (staleness limit)").
contract NavStalenessGuard is AbstractReactive {
    /// @notice A NAV is stale once it is more than 7 days old.
    uint256 public constant STALE_AFTER = 7 days;

    /// @notice keccak256("NavPublished(bytes32,uint256,uint256)")
    uint256 public immutable navTopic0;

    uint256 public immutable originChainId;
    address public immutable originRegistry;

    address public owner;
    address public executor; // GuardExecutor on the destination chain.
    uint256 public destinationChainId;

    /// @notice Gas limit requested for the destination callback. Minimum
    ///         enforced by the network is 100,000; 500,000 leaves ample
    ///         room for the executor's storage writes.
    uint64 public callbackGasLimit = 500_000;

    bool public paused;

    /// @notice holding -> newest NAV timestamp ever seen (high-water mark).
    mapping(bytes32 => uint256) public lastNavAt;
    /// @notice holding -> NAV at the high-water mark.
    mapping(bytes32 => uint256) public lastNav;

    uint256 public eventsHandled;
    uint256 public callbacksRequested;
    uint256 public staleEvents;

    event NavEvaluated(bytes32 indexed holding, bool stale, uint256 asOf, uint256 nav, uint256 originTxHash);
    event CallbackRequested(bytes32 indexed holding, bool stale);
    event ExecutorUpdated(address indexed executor, uint256 indexed destinationChainId);
    event CallbackGasLimitUpdated(uint64 gasLimit);
    event PausedChanged(bool paused);

    error OnlyOwner();
    error ExecutorNotSet();

    constructor(uint256 originChainId_, address originRegistry_, uint256 navTopic0_) payable {
        owner = msg.sender;
        originChainId = originChainId_;
        originRegistry = originRegistry_;
        navTopic0 = navTopic0_;

        SYSTEM.subscribe(originChainId_, originRegistry_, navTopic0_, REACTIVE_IGNORE, REACTIVE_IGNORE, REACTIVE_IGNORE);
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert OnlyOwner();
        _;
    }

    /// @notice Wire the destination after deploying GuardExecutor (the deploy
    ///         order required by Reactive: reactive first, callback second).
    function setExecutor(address executor_, uint256 destinationChainId_) external onlyOwner {
        executor = executor_;
        destinationChainId = destinationChainId_;
        emit ExecutorUpdated(executor_, destinationChainId_);
    }

    function setCallbackGasLimit(uint64 gasLimit_) external onlyOwner {
        callbackGasLimit = gasLimit_;
        emit CallbackGasLimitUpdated(gasLimit_);
    }

    function setPaused(bool paused_) external onlyOwner {
        paused = paused_;
        emit PausedChanged(paused_);
    }

    /// @notice Settles outstanding debt from this contract's own balance.
    function coverDebt() external {
        _coverDebt();
    }

    /// @inheritdoc IReactive
    function react(LogRecord memory log_) external onlySystem {
        // Route on topic0 first; ignore anything else silently (reverting as
        // a filter would still bill us for the gas).
        if (log_.topic0 != navTopic0) return;
        if (log_.contractAddress != originRegistry) return;
        if (log_.chainId != originChainId) return;
        // NavPublished(bytes32 indexed holding, uint256 nav, uint256 asOf)
        // is a LOG1: topic1 = holding, data = (nav, asOf).
        if (log_.opCode != 1) return;

        bytes32 holding = bytes32(log_.topic1);
        (uint256 nav, uint256 asOf) = abi.decode(log_.data, (uint256, uint256));

        // Exactly 7 days old is fresh; older than that is stale.
        bool stale = block.timestamp > asOf + STALE_AFTER;

        // High-water mark: never rewind.
        if (asOf > lastNavAt[holding]) {
            lastNavAt[holding] = asOf;
            lastNav[holding] = nav;
        }

        eventsHandled++;
        if (stale) staleEvents++;

        emit NavEvaluated(holding, stale, asOf, nav, log_.txHash);

        if (paused) return;
        if (executor == address(0)) return;

        callbacksRequested++;

        // First payload argument is reserved: the network overwrites it with
        // this contract's address so the executor can authenticate us.
        bytes memory payload = abi.encodeWithSignature(
            "setEligibility(address,bytes32,bool,uint256,uint256)", address(0), holding, stale, asOf, nav
        );

        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: destinationChainId, recipient: executor, gasLimit: callbackGasLimit, payload: payload
            })
        );

        emit CallbackRequested(holding, stale);
    }
}
