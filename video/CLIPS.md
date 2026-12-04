# StockPilot Reactive Guard — demo footage (recorded 4 Dec 2026, ~06:25–06:53 WIB)

All clips are REAL Playwright screen recordings of public pages (1920x1080,
H.264, 25 fps). No AI-generated video. No logins, no state-changing clicks.
Recorder: `record-shots.js` (+ `record-retakes.js` for shot4c/shot5b take 2).
Frame checks: `verify/` (mid + late JPGs per clip).

## Clips

| File | Dur. | Shows (verified in frame) | Trim note |
|---|---|---|---|
| clips/shot1.mp4 | 26.2s | StockPilot dashboard: "Latest agent decision" card, Token scores table (TOKEN/TOTAL/MOMENTUM/MULTIPLIER/ADOPTION/FRESHNESS), Freshness = 100 rows, NAV snapshot hash, on-chain tx 0xb3a3f60d… | Content from ~9s; scores table ~13s |
| clips/shot2.mp4 | 69.0s | GitHub `stockpilot/agent/stockpilot/api_client.py` (372 lines): line 13 "Tokens whose NAV is older than 7 days are excluded as stale." + line 36 `STALENESS_LIMIT = timedelta(days=7)`. NOTE: tasked path `agent/api_client.py` is 404 — correct path is `agent/stockpilot/api_client.py`. | LONG: GitHub loads slowly; first ~35s is blank nav. Rule lines on screen ~55–69s |
| clips/shot3a.mp4 | 19.9s | Guard dashboard: hero, stat cards (5 NAV events / 5 callbacks / 1 stale / 0.079 REACT), Holdings table header, "How it works" 1·NavRegistry / 2·NavStalenessGuard / 3·GuardExecutor | HEAD 0–6s is pure white (page mid-load) — never use below 6.2s |
| clips/shot3b.mp4 | 52.0s | Repo `stockpilot-reactive-guard` file tree (docs, lib, loops, script, src, test) + README "How it works" / "The rules, exactly" (stale boundary > 7 days) | LONG: tree renders ~25.2s (24s is header + empty body — never use below 25.2s), README rules ~49s |
| clips/shot4a.mp4 | 25.0s | Guard dashboard "Verified loops": Loop 3 "stale NAV pauses · NVDAc · NAV $185.42 · asOf 26 Nov, 05:35 UTC" with red **PAUSED** pill (Loops 1/2/4/5 OPEN) + Contracts row | Loops section ~22s |
| clips/shot4b.mp4 | 34.7s | Blockscout tx 0xf14b91…c7a28e: Success, block **67203519** (verified in-page text), CallbackProxy deliverCallback details | Blockscout skeleton ~first 15s; details render after |
| clips/shot4c.mp4 | 31.4s | Reactscan tx 0x0992ec…cdb4b (take 2): tx overview rendered — CALLBACKS [1] Base Sepolia, REQUESTED>RELAYED>SENT>INCLUDED>CONFIRMED>POSTED, destination tx 0xf14b91…c7a28e, ORIGIN EVENT NavPublished, block 67203518, asOf 1795617357 | Take 1 was spinner-only (too short); overview renders ~21s in |
| clips/shot5a.mp4 | 24.7s | Guard dashboard "Verified loops": Loop 2 "same NAV anti-refresh · NVDAc · NAV $186.10 · asOf 04 Dec, 05:35 UTC" · **OPEN** | Loops section ~22s |
| clips/shot5b.mp4 | 34.9s | Blockscout tx 0x80b653…5380d, **Logs tab active**: decoded log (index 13) `EligibilityUpdated(bytes32 holding, bool stale, uint256 asOf, uint256 nav, uint16 targetWeightBps)` — holding NVDAc, stale false, **asOf 1796362396**, nav 18610000000, targetWeightBps 3000 | Take 2. Logs content ~26–35s. Take 1 probed too early (4s after click, before render) |
| clips/shot5c.mp4 | 56.2s | GitHub `loops/loop-2.json`: "Loop 2: same NAV anti-refresh", holding NVDAc, **governingAsOf 1796362396**, navAt 18610000000, publishBlock 67203249, callbackBlock 67203257 | LONG: JSON visible ~53s |
| clips/shot6a.mp4 | 24.2s | Guard dashboard Holdings table: **NVDAc $187.05, governing asOf 04 Dec 05:36 UTC, FRESH, 30.00%, OPEN**; **INTCc $34.20, 04 Dec 05:37 UTC, FRESH, 15.00%, OPEN** | Holdings rows ~21s |
| clips/shot6b.mp4 | 30.5s | Blockscout tx 0x5a231c…c8e3f: Success, block **67203778** (verified in-page text), Loop 4 callback | Skeleton first ~15s |
| clips/shot6c.mp4 | 31.7s | Blockscout tx 0xc018b7…e64d: Success, block **67204044** (verified in-page text), Loop 5 callback | Skeleton first ~15s |

## Shot-by-shot verification (not just "recorded OK")

- **shot5b — YES, 1796362396 is visibly on screen.** Blockscout Logs tab (log index 13,
  contract 0x456a54299C8F0035dBbD92B1553555147f278d11) decodes
  `EligibilityUpdated` with `asOf 1796362396`. Independently confirmed via the
  Blockscout logs API (same values: holding NVDAc, stale false, nav 18610000000,
  targetWeightBps 3000) and via shot5c (`loops/loop-2.json` governingAsOf).
  Take-1 probe (4s after clicking Logs) returned false only because the tab
  content had not rendered yet — the clip's late frames show it.
- **shot1 visible elements (live probe):** Freshness ✓, NAV ✓, Scores ✓,
  "stale" ✓ (in rationale text: "465 excluded: no NAV or stale NAV"),
  headings: StockPilot / Network status / Current target portfolio /
  "Latest agent decision" / "Token scores (momentum 40% · multiplier 20% ·
  adoption 20% · freshness 20%)" / "Price & score history" / "NAV price
  22 data points · 13 Nov–4 Dec" / "Research score (total, 0–100) 24 runs ·
  13 Nov–4 Dec" / "Rebalance history". No "Updated"/"as of" label on this page.
- **Blockscout works from this VM** (all four tx pages loaded; Success + block
  numbers verified in page text during recording). No Basescan substitution needed.
- **Reactscan works too**, but is slow: its "Fetching transaction data" spinner
  lasted ~20s; take 1 (18s clip) caught only the spinner.

## Known quirks (for the edit)

- GitHub blob pages render slowly through the proxy: shot2/shot3b/shot5c are
  52–69s with blank/loading heads — trim to the late segments noted above.
- Blockscout pages show skeleton placeholders for ~15s before content renders.
- shot1 note: the page's scores `<th>` renders "Freshness" as "FRESHNESS"
  (CSS text-transform) — the recorder's first attempt timed out on case-sensitive
  matching; fixed to case-insensitive matching. Content is unaffected.
- Durations exceed the ~12–20s targets because page loads through the proxy are
  slow and the recorder waits for content; every clip has 5–10s+ of usable
  footage at the tail. Trim in post; do not use the loading heads.
