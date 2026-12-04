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

1. **NavRegistry** (Base Sepolia) — the agent publishes each holding's verified NAV together with the feed's own timestamp (`asOf`). NAV feeds hold Friday's close over weekends, so `asOf` may legitimately lag wall-clock time; that is why the registry stores the feed's timestamp, not the publish time.

2. **NavStalenessGuard** (Reactive Lasna) — subscribes to every `NavPublished` event, checks the 7-day rule, and requests a callback to the executor. Exactly 7 days old is still fresh; 7 days plus one second is stale.

3. **GuardExecutor** (Base Sepolia) — receives the authenticated callback (via the official callback proxy) and sets `paused[holding]`. `canIncrease(holding)` is the read the agent checks before any increase. `recordIncrease` is the on-chain enforcement: it reverts while the holding is paused, so a stale holding cannot gain weight even if the agent is run by hand.

```
NavRegistry (Base Sepolia) --NavPublished--> NavStalenessGuard (Lasna)
        --callback via proxy--> GuardExecutor (Base Sepolia) --paused--> agent checks canIncrease()
```

## The rules, exactly

- **Stale boundary:** a NAV is stale once `(block.timestamp - asOf) > 7 days`. Exactly 7 days old is fresh. This matches StockPilot's agent rule ("NAV older than 7 days (staleness limit)").
- **High-water mark:** the newest NAV timestamp ever seen never rewinds — in the guard and in the executor alike. An older `asOf` published later does not move `lastNavAt` backwards.
- **Fail-safe:** every event is still evaluated on its own `asOf`. A stale evaluation pauses the holding even if its timestamp is older than the high-water mark. When in doubt, pause. The next fresh publish unpauses it.
- **Future timestamps revert:** the registry rejects `asOf` in the future, and a zero NAV.

## Contracts

All three are verified on Sourcify (exact match). Testnet only — no real money anywhere in this project.

| Contract | Chain | Address | Sourcify |
| --- | --- | --- | --- |
| NavRegistry | Base Sepolia (84532) | [0x2ec8C5a4D79563De0cf91CfB49aA75b0C190Fb0D](https://sepolia.basescan.org/address/0x2ec8C5a4D79563De0cf91CfB49aA75b0C190Fb0D) | [exact match](https://repo.sourcify.dev/contracts/84532/0x2ec8C5a4D79563De0cf91CfB49aA75b0C190Fb0D/) |
| NavStalenessGuard | Lasna (5318007) | [0x946eFF6cf1d95C5114A61De599D973f2D352e97c](https://lasna.reactscan.net/address/0x946eFF6cf1d95C5114A61De599D973f2D352e97c) | [exact match](https://repo.sourcify.dev/contracts/5318007/0x946eFF6cf1d95C5114A61De599D973f2D352e97c/) |
| GuardExecutor | Base Sepolia (84532) | [0x6C36056F381D9f6Cc4F5bD28B30C9d8b715e6eE0](https://sepolia.basescan.org/address/0x6C36056F381D9f6Cc4F5bD28B30C9d8b715e6eE0) | [exact match](https://repo.sourcify.dev/contracts/84532/0x6C36056F381D9f6Cc4F5bD28B30C9d8b715e6eE0/) |

Deployment transactions:

| Step | Transaction |
| --- | --- |
| NavRegistry deployed | [0x3aef92b1a8125c3d2296147b63d53cebce40914c0ff8f4f63147780c0dbcc2e5](https://sepolia.basescan.org/tx/0x3aef92b1a8125c3d2296147b63d53cebce40914c0ff8f4f63147780c0dbcc2e5) |
| NavStalenessGuard deployed (funded 0.1 lREACT) | [0x6b45382863052e61951a809d6479880ef81cdac395bcc34247555b73a064257e](https://lasna.reactscan.net/tx/0x6b45382863052e61951a809d6479880ef81cdac395bcc34247555b73a064257e) |
| GuardExecutor deployed | [0x8802d8cb9d3f1e535ed7bdfb5bff267cb1ac24a2287e0954bbbd0602d6a2ee69](https://sepolia.basescan.org/tx/0x8802d8cb9d3f1e535ed7bdfb5bff267cb1ac24a2287e0954bbbd0602d6a2ee69) |
| Guard wired to executor (`setExecutor`) | [0x9318d2240f75d19fed5deac70af7ea049ec13242d778602b59d6c2b1375f0e45](https://lasna.reactscan.net/tx/0x9318d2240f75d19fed5deac70af7ea049ec13242d778602b59d6c2b1375f0e45) |
| Executor funded (0.0002 ETH, pays for callback delivery) | [0x02610c6a0a9c261259602cd150a51157bcc465b64cb403a00d0ed053edc7d435](https://sepolia.basescan.org/tx/0x02610c6a0a9c261259602cd150a51157bcc465b64cb403a00d0ed053edc7d435) |

Callback proxy (official): `0x476F44b11F5C942c58f4c8E3d0300E5710743585`.
Holdings tracked at deploy: `NVDAc`, `INTCc` (more can be added by the owner).

## Verified loops

Every loop ran end-to-end on testnet: publish → reactive evaluation on Lasna → callback on Base Sepolia → executor state verified on-chain. Full records live in [`loops/`](loops/) (one JSON file per loop, blocks in decimal).

| Loop | What happened | Result |
| --- | --- | --- |
| 1 | Fresh NAV for NVDAc (`asOf` = now) | Eligible — `paused` false, `canIncrease` true |
| 2 | Stale NAV for NVDAc (`asOf` = now − 8 days) | Paused — `paused` true, `canIncrease` false |
| 3 | Fresh NAV for NVDAc again (`asOf` = now) | Recovered — `paused` false again |
| 4 | Fresh NAV for INTCc (`asOf` = now) | Eligible — second holding, same rule |

## Tests

41 tests, 4 suites, all passing — unit tests for all three contracts plus a fork test pinned to Base Sepolia block 67146000.

```bash
forge test
```

Boundary cases covered: exactly 7 days old is fresh, 7 days + 1 second is stale, future `asOf` reverts, zero NAV reverts, `setEligibility` from anyone but the callback proxy reverts, `setEligibility` with the wrong reactive sender reverts, `recordIncrease` reverts while paused, the high-water mark never rewinds, and a stale event still pauses even when its `asOf` is older than the mark.

## Dashboard

[`docs/index.html`](docs/index.html) (GitHub Pages) reads live from Base Sepolia and Lasna on every load — holdings table (NAV, `asOf`, age, FRESH/STALE, paused, can increase), guard counters, and the loop history. Nothing on the page is hardcoded.

## How to verify

```bash
# Guard state on Lasna
cast call 0x946eFF6cf1d95C5114A61De599D973f2D352e97c "eventsHandled()" --rpc-url https://lasna-rpc.rnk.dev/
cast call 0x946eFF6cf1d95C5114A61De599D973f2D352e97c "callbacksRequested()" --rpc-url https://lasna-rpc.rnk.dev/

# Executor state on Base Sepolia (NVDAc)
cast call 0x6C36056F381D9f6Cc4F5bD28B30C9d8b715e6eE0 "paused(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://sepolia.base.org
cast call 0x6C36056F381D9f6Cc4F5bD28B30C9d8b715e6eE0 "canIncrease(bytes32)" 0x4e5644416300000000000000000000000000000000000000000000000000000000 --rpc-url https://sepolia.base.org
```

## StockPilot is the dependency, not the submission

StockPilot (the paper-portfolio agent) was built before this event and is entered in a different hackathon. Per the buildathon's Ground Rules — "Everything should be built during the event. Prior work can come in as a dependency, but not as the submission itself" — StockPilot is the dependency here. The submission is the new Reactive system in this repo: the registry, the guard, the executor, the loops, and this dashboard, all built 4–5 Dec 2026.

## Honest limits

- **Testnet only.** Base Sepolia + Lasna. The NAVs in the demo loops were published by the operator; in production the publisher is StockPilot's agent, reading the same Coinbase / Chainlink NAV feeds it already uses.
- **The guard trusts the publisher.** It verifies freshness — that the NAV is recent — not the NAV value itself. A wrong but recent NAV would pass. Value verification (e.g. cross-checking the Coinbase API against Chainlink feeds) is StockPilot's existing job, off-chain.
- **One rule, not a portfolio manager.** The guard does not pick holdings, set weights, or move money. It answers one question before an allocation increase: is this NAV still fresh?
- **REACT is illiquid** and the prize is paid in REACT; the nominal prize value may not cash out in full.

## License

MIT.
