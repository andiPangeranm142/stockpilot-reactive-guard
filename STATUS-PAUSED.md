# StockPilot Reactive Guard — STATUS 4 Dec 2026 ~13:45 WIB (v3 LIVE, 5/5 loops verified)

Build COMPLETE. Remaining for the parent: SUBMISSION_DRAFT.md (track on hold), DoraHacks submit, demo video. Hard submit deadline Sun 6 Dec 2026 03:00 WIB; build target was Sat 5 Dec 20:00 WIB (met a day early).

## DONE (4 Dec, after funding confirmed)

- **Funding (parent, phone):** claimed 0.005 ETH from Zalalena faucet → deployer 0.0000739 → 0.0050739 ETH (verified on-chain). Converted 0.002 ETH → 0.2 lREACT via the official Lasna faucet, tx `0xe86171a103276b7896cc74d64a145d01da578f3a1873b015b9517da2f8dfc6c4` (Base block 67201708). Deployer before v3 redeploy: 0.353 lREACT / 0.0030739 ETH.
- **Tests re-run on fixed source: 50/50 passing, 5 suites.**
- **v3 contracts deployed + Sourcify exact_match:**
  - NavStalenessGuard (Lasna) `0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6` — deploy tx `0xdc32d5cba18b12406771cc8fe1631d3b8788cf2517be2ba585242721cd797514` (Lasna block 9910178, gas 979539), funded **0.18 lREACT** (0.1 default was NOT enough for 5 full reacts at ~0.02 each).
  - GuardExecutor (Base Sepolia) `0x456a54299C8F0035dBbD92B1553555147f278d11` — deploy tx `0x02f92abd53bd2f8a5a22becb4cf26577a89202d09709b02ed1cb3db867555814` (Base block 67201958), funded 0.0002 ETH (fund tx `0xb8b04daa43710c6aeec0c4f4d290ff5c71a5345c49c049f4b4f9df10e14dec20`).
  - Wiring `setExecutor` tx `0x372351d9f752023fe2d0e2d524d06287db781eb627364992460d16adeb46f57f` (Lasna block 9910210). Verified on-chain: guard.executor = executor, executor._CALLBACK_SENDER = guard, origin/destination chainIds 84532, navTopic0 unchanged. Registry v2 `0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3` UNCHANGED.
  - v2 guard `0xe3Ea3B51…` + executor `0xAa565e10…` marked superseded in `deployments.json` (kept on record, never reused).
- **Loops 1–5, ALL verified end-to-end (records in `loops/`, merged to `docs/loops.json`):**

  | Loop | Holding | NAV | Result | Publish / React / Callback (blocks) | End-to-end |
  | --- | --- | --- | --- | --- | --- |
  | 1 | NVDAc | $186.10 fresh, w 2500 | eligible | `0x53c147dc…` 67202712 / `0x232e38c3…` 9910333 / `0x85ee3818…` 67202723 | 2s |
  | 2 | NVDAc | $186.10 SAME value, newer asOf, w 3000 | ANTI-REFRESH PROOF — governing `lastNavAt` stayed 1796362396, weight → 3000, still eligible | `0x826e9620…` 67203243 / `0x543e7f31…` 9910430 / `0x80b6531c…` 67203249 | 1s |
  | 3 | NVDAc | $185.42, asOf now−8d, w 3000 | PAUSED (`paused` true, `canIncrease` false, staleEvents 1) | `0xce7621a3…` 67203510 / `0x0992ec30…` 9910480 / `0xf14b9144…` 67203519 | 2s |
  | 4 | NVDAc | $187.05 fresh, w 3000 | RECOVERED — `paused` false again | `0x5eba9796…` 67203769 / `0xdf270364…` 9910527 / `0x5a231c3c…` 67203778 | 2s |
  | 5 | INTCc | $34.20 fresh, w 1500 | eligible (second holding) | `0x55b67342…` 67204032 / `0x9aebc987…` 9910577 / `0xc018b7f1…` 67204044 | 2s |

  Final guard counters: eventsHandled 5, callbacksRequested 5, staleEvents 1. Relayer never stalled; every callback came via the official proxy from relayer `0xf9f61c1d3325e2d4abb55dd9e0db84f7a0d914b0`. Guard lREACT after 5 loops: 0.0794 (each full react ≈ 0.020 lREACT). Executor ETH after: 0.0001955. Deployer reserve: 0.068 lREACT + 0.00287 ETH.
- **Runner bug found + fixed during Loop 1:** `run-loop.sh` compared the raw `cast call` hex word (`0x00…00`) against the strings "true"/"false", so it exited 7 even though Loop 1 had fully succeeded on-chain. Fixed to numeric comparison (`cast --to-dec`) + same fix in the JSON writer. `loops/loop-1.json` was written from the runner's observed output with every hash/block/timestamp/end-state value re-verified on-chain afterwards (noted in the record's `recordNote`). Loops 2–5 were written by the fixed runner.
- **README:** v3 contract table + deploy txs + loop table with all 15 tx hashes + verify commands updated to v3 addresses + v2 opCode-bug history paragraph.
- **Dashboard:** `docs/index.html` updated to v3 addresses (was still pointing at the dead v2 guard/executor — caught before submit). Live check 4 Dec ~13:45 WIB: HTTP 200; loops.json serving 5 loops (after the Pages deploy caught up — first check 404'd while the new commit was still deploying).
- **Repo:** HEAD `29a6014` (pushed): "v3 redeploy (opCode LOG2 fix) + 5 verified loops + dashboard on v3".

## NOT DONE (parent's jobs)

- **`SUBMISSION_DRAFT.md`:** on hold (parent confirms the track).
- **DoraHacks submit + demo video:** parent's job.

## NOT TOUCHED (per task constraints)

Payday Split repo / contracts / DoraHacks page; StockPilot's Base submission. Only testnet funds moved; no mainnet, no real money.
