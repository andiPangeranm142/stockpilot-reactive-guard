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
///         1. Anti-refresh: the timestamp that governs eligibility only
///            moves when the NAV value itself changes. Reading the same
///            NAV again does not buy it another week of eligibility — if
///            tomorrow's run reads the same NAV again, the original
///            timestamp still governs. Only a changed NAV (or the first
///            publish) updates `lastNavAt`.
///         2. Staleness is computed from that governing timestamp, not
///            from the event's own `asOf`. A changed NAV whose `asOf` is
///            older than the governing one (a feed that froze and only now
///            reports it) still moves the governing timestamp to that
///            older `asOf`: the freshest verified NAV is what governs,
///            even when its timestamp is older. When in doubt, pause — a
///            stale evaluation pauses the holding, and the next fresh
///            publish unpauses it.
///
///         The guard also remembers each holding's latest target weight
///         (published with the NAV) and passes it to the executor in the
///         callback, so the executor always knows the weight that goes
///         with the governing NAV.
///
///         Boundary: exactly 7 days old is FRESH; 7 days plus one second
///         is STALE. This matches StockPilot's agent rule (README: "NAV
///         older than 7 days (staleness limit)").
contract NavStalenessGuard is AbstractReactive {
    /// @notice A NAV is stale once it is more than 7 days old.
    uint256 public constant STALE_AFTER = 7 days;

    /// @notice keccak256("NavPublished(bytes32,uint256,uint256,uint16)")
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

    /// @notice holding -> timestamp of the NAV that governs eligibility.
    ///         Only moves when the NAV value changes (anti-refresh rule).
    mapping(bytes32 => uint256) public lastNavAt;
    /// @notice holding -> NAV at the governing timestamp.
    mapping(bytes32 => uint256) public lastNav;
    /// @notice holding -> latest target weight published with the NAV (bps).
    mapping(bytes32 => uint16) public targetWeightBps;
    /// @notice holding -> true once a NAV has ever been seen for it.
    mapping(bytes32 => bool) public hasNav;

    uint256 public eventsHandled;
    uint256 public callbacksRequested;
    uint256 public staleEvents;

    event NavEvaluated(bytes32 indexed holding, bool stale, uint256 asOf, uint256 nav, uint256 originTxHash, uint16 targetWeightBps);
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

    /// @notice Applies the anti-refresh rule: the governing timestamp only
    ///         moves when the NAV value changes (or on first publish).
    ///         Re-reading the same NAV keeps the original timestamp.
    function _applyNav(bytes32 holding_, uint256 nav_, uint256 asOf_) internal {
        if (!hasNav[holding_] || nav_ != lastNav[holding_]) {
            lastNavAt[holding_] = asOf_;
            lastNav[holding_] = nav_;
            hasNav[holding_] = true;
        }
    }

    /// @inheritdoc IReactive
    function react(LogRecord memory log_) external onlySystem {
        // Route on topic0 first; ignore anything else silently (reverting as
        // a filter would still bill us for the gas).
        if (log_.topic0 != navTopic0) return;
        if (log_.contractAddress != originRegistry) return;
        if (log_.chainId != originChainId) return;
        // NavPublished(bytes32 indexed holding, uint256 nav, uint256 asOf, uint16 targetWeightBps)
        // emits TWO topics (topic0 + topic1 = holding), so it is a LOG2.
        // opCode is the LOG number, i.e. the topic count — NOT the number
        // of indexed parameters. (Proven 4 Dec 2026 by decoding the real
        // reactive tx 0xc94fa03d…: the relayer delivered opCode 2, and the
        // old `!= 1` check silently dropped the event. PaydaySplit's
        // DepositReceived has one indexed parameter too and checks `!= 2`.)
        if (log_.opCode != 2) return;

        bytes32 holding = bytes32(log_.topic1);
        (uint256 nav, uint256 asOf, uint16 weight) = abi.decode(log_.data, (uint256, uint256, uint16));

        // Anti-refresh: only a changed NAV moves the governing timestamp.
        _applyNav(holding, nav, asOf);
        // The target weight is always the latest published one.
        targetWeightBps[holding] = weight;

        // Staleness is computed from the governing timestamp, not the
        // event's own asOf — re-reading a NAV buys no extra eligibility.
        bool stale = block.timestamp > lastNavAt[holding] + STALE_AFTER;

        eventsHandled++;
        if (stale) staleEvents++;

        emit NavEvaluated(holding, stale, lastNavAt[holding], nav, log_.txHash, weight);

        if (paused) return;
        if (executor == address(0)) return;

        callbacksRequested++;

        // First payload argument is reserved: the network overwrites it with
        // this contract's address so the executor can authenticate us.
        // The callback carries the GOVERNING timestamp, not the event's
        // asOf, so the executor stores the same governing state.
        bytes memory payload = abi.encodeWithSignature(
            "setEligibility(address,bytes32,bool,uint256,uint256,uint16)",
            address(0), holding, stale, lastNavAt[holding], nav, weight
        );

        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: destinationChainId, recipient: executor, gasLimit: callbackGasLimit, payload: payload
            })
        );

        emit CallbackRequested(holding, stale);
    }
}
