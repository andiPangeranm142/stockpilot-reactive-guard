// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @title NavRegistry — the on-chain record of verified NAV timestamps.
/// @notice Lives on Base Sepolia. StockPilot's agent publishes the latest
///         verified NAV for each holding together with the NAV's own
///         timestamp (`asOf`) and its latest target weight. NAV feeds hold
///         Friday's close over weekends, so `asOf` may legitimately lag
///         wall-clock time — that is why the registry stores the feed's
///         timestamp, not the publish time.
///
///         The registry records the agent's latest published belief. It
///         does NOT enforce monotonicity on `asOf`: a later publish may
///         carry an older feed timestamp (for example when a feed freezes
///         and the agent keeps publishing the same stale timestamp).
///         Ordering is the agent's responsibility; the guard decides
///         which timestamp governs eligibility (see NavStalenessGuard).
contract NavRegistry {
    /// @notice holding (bytes32 ticker, e.g. bytes32("NVDAc")) -> latest NAV (USD, 8 decimals, like Chainlink NAV feeds).
    mapping(bytes32 => uint256) public lastNav;
    /// @notice holding -> timestamp of the latest published NAV.
    mapping(bytes32 => uint256) public lastNavAt;
    /// @notice holding -> latest target weight in basis points (10000 = 100%).
    mapping(bytes32 => uint16) public lastTargetWeightBps;
    /// @notice holding -> number of publishes, for auditability.
    mapping(bytes32 => uint256) public publishCount;

    event NavPublished(bytes32 indexed holding, uint256 nav, uint256 asOf, uint16 targetWeightBps);

    error InvalidNav();
    error FutureAsOf();
    error InvalidWeight();

    /// @notice Publish a verified NAV for a holding.
    /// @param holding bytes32 ticker, e.g. bytes32("NVDAc").
    /// @param nav NAV in USD with 8 decimals (Chainlink NAV feed format).
    /// @param asOf Timestamp the NAV was verified at (the feed's own timestamp).
    /// @param targetWeightBps The agent's latest target weight for the holding (10000 = 100%).
    function publishNav(bytes32 holding, uint256 nav, uint256 asOf, uint16 targetWeightBps) external {
        if (nav == 0) revert InvalidNav();
        if (asOf > block.timestamp) revert FutureAsOf();
        if (targetWeightBps > 10_000) revert InvalidWeight();
        lastNav[holding] = nav;
        lastNavAt[holding] = asOf;
        lastTargetWeightBps[holding] = targetWeightBps;
        publishCount[holding]++;
        emit NavPublished(holding, nav, asOf, targetWeightBps);
    }
}
