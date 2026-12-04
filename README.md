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
| NavStalenessGuard | Lasna (5318007) | [0xe3Ea3B519367A6310b603E5E30EDEbe5E22578D5](https://lasna.reactscan.net/address/0xe3Ea3B519367A6310b603E5E30EDEbe5E22578D5) | [exact match](https://repo.sourcify.dev/contracts/5318007/0xe3Ea3B519367A6310b603E5E30EDEbe5E22578D5/) |
| GuardExecutor | Base Sepolia (84532) | [0xAa565e102F7fB81D4A25764dceA39bA66C7e5329](https://sepolia.basescan.org/address/0xAa565e102F7fB81D4A25764dceA39bA66C7e5329) | [exact match](https://repo.sourcify.dev/contracts/84532/0xAa565e102F7fB81D4A25764dceA39bA66C7e5329/) |

Deployment transactions:

| Step | Transaction |
| --- | --- |
| NavRegistry deployed | [0xd939428e4d07b11dbaf6feb2ba9f99a818cec618bb355039981000dd71cb9cd7](https://sepolia.basescan.org/tx/0xd939428e4d07b11dbaf6feb2ba9f99a818cec618bb355039981000dd71cb9cd7) |
| NavStalenessGuard deployed (funded 0.1 lREACT) | [0x79e5d7aedf50c918d8b31d2c3a1f41cd3975d7f6e815b08af6c27c6c56856817](https://lasna.reactscan.net/tx/0x79e5d7aedf50c918d8b31d2c3a1f41cd3975d7f6e815b08af6c27c6c56856817) |
| GuardExecutor deployed | [0x849c2179cf5f1f5bb907081e7d33aec4deaacd1274daaaaaa24f32ad2f40eb0c](https://sepolia.basescan.org/tx/0x849c2179cf5f1f5bb907081e7d33aec4deaacd1274daaaaaa24f32ad2f40eb0c) |
| Guard wired to executor (`setExecutor`) | [0x568f1917187dbfd1d25f8b34853badbae181ec5b761fb9e43b72811928ede53a](https://lasna.reactscan.net/tx/0x568f1917187dbfd1d25f8b34853badbae181ec5b761fb9e43b72811928ede53a) |
| Executor funded (0.0002 ETH, pays for callback delivery) | [0x14a74642648579c580fd1f6e1481210acea858cc1b7f5225add9a7f4542958df](https://sepolia.basescan.org/tx/0x14a74642648579c580fd1f6e1481210acea858cc1b7f5225add9a7f4542958df) |

The first deployment (4 Dec 2026 morning) was superseded the same day after a frame-by-frame re-watch of the invitation video showed two missed requirements — the anti-refresh rule and the target weight in the event. The old addresses are kept on record in [`deployments.json`](deployments.json) under `superseded` (with the reason), and are never reused. One publish went to the old registry before the pause and was never processed by the old guard (its `eventsHandled` stayed 0); the event topic has since changed, so it can never be processed.

Callback proxy (official): `0x476F44b11F5C942c58f4c8E3d0300E5710743585`.
Holdings tracked at deploy: `NVDAc`, `INTCc` (more can be added by the owner).

## Verified loops

Every loop ran end-to-end on testnet: publish → reactive evaluation on Lasna → callback on Base Sepolia → executor state verified on-chain. Full records live in [`loops/`](loops/) (one JSON file per loop, blocks in decimal).

| Loop | What happened | Result |
| --- | --- | --- |
| 1 | Fresh NAV for NVDAc, $186.10 (`asOf` = now), target 25% | Eligible — `paused` false, `canIncrease` true |
| 2 | Same NAV for NVDAc re-published ($186.10, newer `asOf`), target 30% | Anti-refresh proof — governing `lastNavAt` did NOT move, weight updated to 30%, still eligible |
| 3 | Changed NAV for NVDAc, $185.42 (`asOf` = now − 8 days), target 30% | Paused — `paused` true, `canIncrease` false |
| 4 | Changed NAV for NVDAc again, $187.05 (`asOf` = now), target 30% | Recovered — `paused` false again |
| 5 | Fresh NAV for INTCc, $34.20 (`asOf` = now), target 15% | Eligible — second holding, same rule |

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
cast call 0xe3Ea3B519367A6310b603E5E30EDEbe5E22578D5 "eventsHandled()" --rpc-url https://lasna-rpc.rnk.dev/
cast call 0xe3Ea3B519367A6310b603E5E30EDEbe5E22578D5 "callbacksRequested()" --rpc-url https://lasna-rpc.rnk.dev/
# Governing timestamp + target weight for NVDAc (Lasna)
cast call 0xe3Ea3B519367A6310b603E5E30EDEbe5E22578D5 "lastNavAt(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://lasna-rpc.rnk.dev/
cast call 0xe3Ea3B519367A6310b603E5E30EDEbe5E22578D5 "targetWeightBps(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://lasna-rpc.rnk.dev/

# Executor state on Base Sepolia (NVDAc)
cast call 0xAa565e102F7fB81D4A25764dceA39bA66C7e5329 "paused(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://sepolia.base.org
cast call 0xAa565e102F7fB81D4A25764dceA39bA66C7e5329 "canIncrease(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://sepolia.base.org
cast call 0xAa565e102F7fB81D4A25764dceA39bA66C7e5329 "targetWeightBps(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://sepolia.base.org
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
