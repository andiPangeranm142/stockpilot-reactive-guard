// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import {IPayable} from "@reactive/src/interfaces/IPayable.sol";
import {AbstractCallback} from "@reactive/src/base/AbstractCallback.sol";

/// @title GuardExecutor — the callback contract on Base Sepolia.
/// @notice Receives authenticated callbacks from the NavStalenessGuard
///         reactive contract (via the Base Sepolia callback proxy) and
///         updates the pause flag for a holding. The two guards —
///         `onlyServiceProvider` (caller is the proxy) and
///         `onlyCallbackSender` (origin is our reactive contract) — mean
///         nobody else can pause or unpause a holding.
///
///         `paused[holding] == true` means the holding's NAV is stale and
///         its paper allocation must not be increased. `canIncrease` is the
///         read the agent checks before any increase; `recordIncrease` is
///         the on-chain enforcement — it reverts while the holding is
///         paused, so a stale holding cannot gain weight even if the agent
///         is run by hand. Funded in Base Sepolia ETH: the proxy bills this
///         contract for each callback delivery.
contract GuardExecutor is AbstractCallback {
    address public owner;

    /// @notice holding -> true while its NAV is stale (allocation increases blocked).
    mapping(bytes32 => bool) public paused;
    /// @notice holding -> newest NAV timestamp ever applied (high-water mark, mirrors the guard).
    mapping(bytes32 => uint256) public lastNavAt;
    /// @notice holding -> NAV at the high-water mark (USD, 8 decimals).
    mapping(bytes32 => uint256) public lastNav;
    /// @notice holding -> current target weight in basis points (10000 = 100%).
    mapping(bytes32 => uint256) public targetWeightBps;

    /// @notice Holdings tracked by this guard, in the order they were added.
    bytes32[] public trackedHoldings;

    event EligibilityUpdated(bytes32 indexed holding, bool stale, uint256 asOf, uint256 nav);
    event IncreaseRecorded(bytes32 indexed holding, uint256 newWeightBps);
    event HoldingAdded(bytes32 indexed holding);

    error OnlyOwner();
    error HoldingPaused();
    error InvalidWeight();
    error AlreadyTracked();

    constructor(IPayable callbackProxy_, address callbackSender_, bytes32[] memory initialHoldings_)
        payable
        AbstractCallback(callbackProxy_, callbackSender_)
    {
        owner = msg.sender;
        for (uint256 i = 0; i < initialHoldings_.length; i++) {
            trackedHoldings.push(initialHoldings_[i]);
            emit HoldingAdded(initialHoldings_[i]);
        }
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert OnlyOwner();
        _;
    }

    /// @notice Settles outstanding debt from this contract's own balance.
    function coverDebt() external {
        _coverDebt();
    }

    /// @notice Number of tracked holdings.
    function trackedCount() external view returns (uint256) {
        return trackedHoldings.length;
    }

    /// @notice Add a holding to the tracked list. The guard can already
    ///         evaluate any holding; this only affects the dashboard list.
    function addHolding(bytes32 holding_) external onlyOwner {
        for (uint256 i = 0; i < trackedHoldings.length; i++) {
            if (trackedHoldings[i] == holding_) revert AlreadyTracked();
        }
        trackedHoldings.push(holding_);
        emit HoldingAdded(holding_);
    }

    /// @notice Callback entry point. `reactive_` is injected by the network:
    ///         it is the address of the reactive contract that requested this
    ///         callback, and `onlyCallbackSender` verifies it.
    function setEligibility(address reactive_, bytes32 holding_, bool stale_, uint256 asOf_, uint256 nav_)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        paused[holding_] = stale_;
        // High-water mark: never rewind.
        if (asOf_ > lastNavAt[holding_]) {
            lastNavAt[holding_] = asOf_;
            lastNav[holding_] = nav_;
        }
        // Event intentionally emitted after the state update.
        // forge-lint: disable-next-line(reentrancy-events)
        emit EligibilityUpdated(holding_, stale_, asOf_, nav_);
    }

    /// @notice The read the agent checks before increasing a holding's
    ///         allocation: true means the increase is allowed.
    function canIncrease(bytes32 holding_) external view returns (bool) {
        return !paused[holding_];
    }

    /// @notice Record a new target weight for a holding. Reverts while the
    ///         holding is paused, so a stale holding cannot gain weight —
    ///         even if the agent is run by hand while the guard is active.
    function recordIncrease(bytes32 holding_, uint256 newWeightBps_) external onlyOwner {
        if (paused[holding_]) revert HoldingPaused();
        if (newWeightBps_ > 10_000) revert InvalidWeight();
        targetWeightBps[holding_] = newWeightBps_;
        emit IncreaseRecorded(holding_, newWeightBps_);
    }
}
