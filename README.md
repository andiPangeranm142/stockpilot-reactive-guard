# StockPilot Reactive Guard

StockPilot's 7-day NAV freshness rule, enforced on-chain by a Reactive contract. When a holding's NAV goes stale, allocation increases pause automatically — no bot, no keeper, even while the Python agent is offline.

Built for the **Reactive Omni Buildathon** (DoraHacks), track **Reactive Meets AI**.

Live dashboard: https://andipangeranm142.github.io/stockpilot-reactive-guard/

## The problem

StockPilot is a paper-portfolio agent that scores tokenized stocks and rebalances on Base Sepolia. One of its core rules: **a holding's NAV older than 7 days is stale and excluded** — the freshness score falls linearly from 100 (NAV under 24h old) to 0 at 7 days, and anything older is dropped outright.

That rule lived in the Python agent. If the agent was offline — crashed, unmaintained, between runs — nothing enforced it. A stale NAV could keep qualifying for scoring simply because nobody was watching.

This project moves the rule on-chain, where it keeps working whether the agent is running or not.

## How it works

Three contracts, two chains, zero keepers:

1. **NavRegistry** (Base Sepolia) — the agent publishes each holding's verified NAV together with the feed's own timestamp (`asOf`) and its latest target weight. NAV feeds hold Friday's close over weekends, so `asOf` may legitimately lag wall-clock time; that is why the registry stores the feed's timestamp, not the publish time.

2. **NavStalenessGuard** (Reactive Lasna) — subscribes to every `NavPublished` event, checks the 7-day rule, and requests a callback to the executor. Exactly 7 days old is still fresh; 7 days plus one second is stale. The guard also remembers each holding's latest target weight and passes it in the callback.

3. **GuardExecutor** (Base Sepolia) — receives the authenticated callback (via the official callback proxy) and sets `paused[holding]` plus the latest target weight. `canIncrease(holding)` is the read the agent checks before any increase. `recordIncrease` is the on-chain enforcement: it reverts while the holding is paused, so a stale holding cannot gain weight even if the agent is run by hand.

```
NavRegistry (Base Sepolia) --NavPublished--> NavStalenessGuard (Lasna)
        --callback via proxy--> GuardExecutor (Base Sepolia) --paused--> agent checks canIncrease()
```

## The rules, exactly

- **Stale boundary:** a NAV is stale once `(block.timestamp - governingAsOf) > 7 days`. Exactly 7 days old is fresh. This matches StockPilot's agent rule ("NAV older than 7 days (staleness limit)").
- **Anti-refresh:** the timestamp that governs eligibility only moves when the NAV value itself changes. If tomorrow's run reads the same NAV again, the original timestamp still governs — reading an old price twice does not buy it another week of eligibility. The guard (and the executor, mirroring it) keeps the original `lastNavAt` on a same-value re-publish, while the target weight always updates to the latest published one.
- **Changed NAV, older timestamp:** a changed NAV whose `asOf` is older than the governing one still moves the governing timestamp to that older `asOf` — the freshest verified NAV is what governs, even when its timestamp is older.
- **Fail-safe:** every event is evaluated on its governing timestamp. A stale evaluation pauses the holding. When in doubt, pause. The next fresh publish unpauses it.
- **Target weight:** every `NavPublished` event carries the agent's latest target weight (basis points). The guard stores it per holding, passes it in the callback, and the executor stores it — so the weight shown next to a holding is always the one that goes with its governing NAV.
- **Future timestamps revert:** the registry rejects `asOf` in the future, a zero NAV, and a weight above 10000 bps.

## Contracts

All three are verified on Sourcify (exact match). Testnet only — no real money anywhere in this project.

| Contract | Chain | Address | Sourcify |
| --- | --- | --- | --- |
| NavRegistry | Base Sepolia (84532) | [0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3](https://sepolia.basescan.org/address/0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3) | [exact match](https://repo.sourcify.dev/contracts/84532/0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3/) |
| NavStalenessGuard | Lasna (5318007) | [0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6](https://lasna.reactscan.net/address/0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6) | [exact match](https://repo.sourcify.dev/contracts/5318007/0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6/) |
| GuardExecutor | Base Sepolia (84532) | [0x456a54299C8F0035dBbD92B1553555147f278d11](https://sepolia.basescan.org/address/0x456a54299C8F0035dBbD92B1553555147f278d11) | [exact match](https://repo.sourcify.dev/contracts/84532/0x456a54299C8F0035dBbD92B1553555147f278d11/) |

Deployment transactions:

| Step | Transaction |
| --- | --- |
| NavRegistry deployed | [0xd939428e4d07b11dbaf6feb2ba9f99a818cec618bb355039981000dd71cb9cd7](https://sepolia.basescan.org/tx/0xd939428e4d07b11dbaf6feb2ba9f99a818cec618bb355039981000dd71cb9cd7) |
| NavStalenessGuard deployed (funded 0.18 lREACT) | [0xdc32d5cba18b12406771cc8fe1631d3b8788cf2517be2ba585242721cd797514](https://lasna.reactscan.net/tx/0xdc32d5cba18b12406771cc8fe1631d3b8788cf2517be2ba585242721cd797514) |
| GuardExecutor deployed | [0x02f92abd53bd2f8a5a22becb4cf26577a89202d09709b02ed1cb3db867555814](https://sepolia.basescan.org/tx/0x02f92abd53bd2f8a5a22becb4cf26577a89202d09709b02ed1cb3db867555814) |
| Guard wired to executor (`setExecutor`) | [0x372351d9f752023fe2d0e2d524d06287db781eb627364992460d16adeb46f57f](https://lasna.reactscan.net/tx/0x372351d9f752023fe2d0e2d524d06287db781eb627364992460d16adeb46f57f) |
| Executor funded (0.0002 ETH, pays for callback delivery) | [0xb8b04daa43710c6aeec0c4f4d290ff5c71a5345c49c049f4b4f9df10e14dec20](https://sepolia.basescan.org/tx/0xb8b04daa43710c6aeec0c4f4d290ff5c71a5345c49c049f4b4f9df10e14dec20) |

The first deployment (4 Dec 2026 morning) was superseded the same day after a frame-by-frame re-watch of the invitation video showed two missed requirements — the anti-refresh rule and the target weight in the event. The second deployment (v2) was superseded hours later when a real bug was found on-chain: its guard checked `opCode != 1`, but the relayer delivers `opCode 2` for this event (one indexed parameter = two topics = LOG2), so its first reactive evaluation was silently dropped (reactive tx [0xc94fa03d…](https://lasna.reactscan.net/tx/0xc94fa03d39f9db88ebc42b6d102f081c4c29ee889b8c51b631cf22083aacd58c), zero logs) — the same wrong value was baked into the tests, which is why 49 tests passed while the deployed guard dropped every event. The fix (`!= 2`), a replay test using the exact delivered log record, and the current deployment (v3, above) followed. All old addresses are kept on record in [`deployments.json`](deployments.json) under `superseded` (with the reasons), and are never reused. One publish went to the old registry before the pause and was never processed by the old guard (its `eventsHandled` stayed 0); the event topic has since changed, so it can never be processed.

Callback proxy (official): `0x476F44b11F5C942c58f4c8E3d0300E5710743585`.
Holdings tracked at deploy: `NVDAc`, `INTCc` (more can be added by the owner).

## Verified loops

Every loop ran end-to-end on testnet: publish → reactive evaluation on Lasna → callback on Base Sepolia → executor state verified on-chain. Full records live in [`loops/`](loops/) (one JSON file per loop, blocks in decimal).

| Loop | What happened | Result | Transactions (publish / react / callback) |
| --- | --- | --- | --- |
| 1 | Fresh NAV for NVDAc, $186.10 (`asOf` = now), target 25% | Eligible — `paused` false, `canIncrease` true, 2s end-to-end | [publish](https://sepolia.basescan.org/tx/0x53c147dc1ba0c8d9eb9c37756661480aeba6886c450e9eb1743f3cc69f9381b3) / [react](https://lasna.reactscan.net/tx/0x232e38c3ba0a378a6a65536da08dda27986fcc2f0e431bbb0792190207084259) / [callback](https://sepolia.basescan.org/tx/0x85ee3818c767d920b5d3a8ad36ad6b7ef3b9604334838decd3558d02a2e5cc0c) |
| 2 | Same NAV for NVDAc re-published ($186.10, newer `asOf`), target 30% | Anti-refresh proof — governing `lastNavAt` did NOT move, weight updated to 30%, still eligible, 1s | [publish](https://sepolia.basescan.org/tx/0x826e9620ae80f64a088bcf70ad91eae20e406456fbbdb8255e6ff1f24099e7a5) / [react](https://lasna.reactscan.net/tx/0x543e7f31bab540436df34d049e9765143e0c2d2ca5ccbd3e3d17103849b51741) / [callback](https://sepolia.basescan.org/tx/0x80b6531c9a3d693e983ca6c3750180c5522af2b742be31b973d1255cce65380d) |
| 3 | Changed NAV for NVDAc, $185.42 (`asOf` = now − 8 days), target 30% | Paused — `paused` true, `canIncrease` false, 2s | [publish](https://sepolia.basescan.org/tx/0xce7621a34ef1900651e4f77011c812de3cfd8a78c19ef23f3d033068ae49253e) / [react](https://lasna.reactscan.net/tx/0x0992ec30f237aff5d473cb89b60260c7a8b9bdab9ee972305b239e5a68dcdb4b) / [callback](https://sepolia.basescan.org/tx/0xf14b9144e7fb67a05ffb4c623e5c414ea3c16cd190795b0b91308a72c5c7a28e) |
| 4 | Changed NAV for NVDAc again, $187.05 (`asOf` = now), target 30% | Recovered — `paused` false again, 2s | [publish](https://sepolia.basescan.org/tx/0x5eba9796e1faec4a386cf306a2cdce6d72be5583792f3a63db4faf1af1a8041f) / [react](https://lasna.reactscan.net/tx/0xdf270364fe1a22f596eb40845c30b0fe82d5031a0e7c9b2817aa0a25177ecca3) / [callback](https://sepolia.basescan.org/tx/0x5a231c3c7816e5e6061142cef9dc076a986dae5cf90a3527e598053d64dc8e3f) |
| 5 | Fresh NAV for INTCc, $34.20 (`asOf` = now), target 15% | Eligible — second holding, same rule, 2s | [publish](https://sepolia.basescan.org/tx/0x55b673425ae4832446a248f7eda565cfd24a841bed3c8d70697ae501d863ad61) / [react](https://lasna.reactscan.net/tx/0x9aebc987c3d9a654f2afa8a8ffbd25798d00dd984d5257456fa3cf85f176e77a) / [callback](https://sepolia.basescan.org/tx/0xc018b7f1d2c6b711a7bb6bf0c90560609d59983a5d2cf8e739cf416f06f4e64d) |

## Tests

50 tests, 5 suites, all passing — unit tests for all three contracts, a fork test pinned to Base Sepolia block 67146000, and a fork replay of the real Loop 1 publish against the current guard source (Lasna block 9908400).

```bash
forge test
```

Boundary cases covered: exactly 7 days old is fresh, 7 days + 1 second is stale, future `asOf` reverts, zero NAV reverts, weight above 10000 bps reverts, `setEligibility` from anyone but the callback proxy reverts, `setEligibility` with the wrong reactive sender reverts, `recordIncrease` reverts while paused, the anti-refresh rule (same-value re-publish keeps the original governing timestamp — and the holding still goes stale at the original timestamp + 7 days), a changed NAV moves the governing timestamp (even to an older `asOf`), the target weight updates on every publish and callback, and a stale event still pauses even when its `asOf` is older than the governing one.

## Dashboard

[`docs/index.html`](docs/index.html) (GitHub Pages) reads live from Base Sepolia and Lasna on every load — holdings table (NAV, governing `asOf`, age, FRESH/STALE, target weight, paused, can increase), guard counters, and the loop history. Nothing on the page is hardcoded.

## How to verify

```bash
# Guard state on Lasna
cast call 0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6 "eventsHandled()" --rpc-url https://lasna-rpc.rnk.dev/
cast call 0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6 "callbacksRequested()" --rpc-url https://lasna-rpc.rnk.dev/
# Governing timestamp + target weight for NVDAc (Lasna)
cast call 0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6 "lastNavAt(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://lasna-rpc.rnk.dev/
cast call 0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6 "targetWeightBps(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://lasna-rpc.rnk.dev/

# Executor state on Base Sepolia (NVDAc)
cast call 0x456a54299C8F0035dBbD92B1553555147f278d11 "paused(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://sepolia.base.org
cast call 0x456a54299C8F0035dBbD92B1553555147f278d11 "canIncrease(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://sepolia.base.org
cast call 0x456a54299C8F0035dBbD92B1553555147f278d11 "targetWeightBps(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://sepolia.base.org
```

## StockPilot is the dependency, not the submission

StockPilot (the paper-portfolio agent) was built before this event and is entered in a different hackathon. Per the buildathon's Ground Rules — "Everything should be built during the event. Prior work can come in as a dependency, but not as the submission itself" — StockPilot is the dependency here. The submission is the new Reactive system in this repo: the registry, the guard, the executor, the loops, and this dashboard, all built 4–5 Dec 2026.

## Honest limits

- **Testnet only.** Base Sepolia + Lasna. The NAVs in the demo loops were published by the operator; in production the publisher is StockPilot's agent, reading the same Coinbase / Chainlink NAV feeds it already uses.
- **The guard trusts the publisher.** It verifies freshness — that the NAV is recent — not the NAV value itself. A wrong but recent NAV would pass. Value verification (e.g. cross-checking the Coinbase API against Chainlink feeds) is StockPilot's existing job, off-chain.
- **One rule, not a portfolio manager.** The guard does not pick holdings, decide weights, or move money. The agent publishes its latest target weight with each NAV and the guard only remembers it next to the governing timestamp. It answers one question before an allocation increase: is this NAV still fresh?
- **REACT is illiquid** and the prize is paid in REACT; the nominal prize value may not cash out in full.

## License

MIT.
