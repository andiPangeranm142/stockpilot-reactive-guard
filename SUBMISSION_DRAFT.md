# SUBMISSION DRAFT — StockPilot Reactive Guard (DoraHacks)

> Status: FINAL, prepared 4 Dec 2026. Track: Reactive Meets AI (FINAL, decided 4 Dec 2026 — do not change again; the entry is a real working agent, StockPilot, gaining on-chain memory so it becomes stateful). Video DONE 4 Dec 2026 — 1:30 (90s), master file `video/stockpilot-reactive-guard-demo.mp4` in the repo; YouTube link to be pasted at submit time. Everything else below is final and verified on-chain.

## Project name
StockPilot Reactive Guard

## Tagline
StockPilot's seven-day NAV rule, enforced on-chain — even while the agent is offline.

## Track
Reactive Meets AI

## Description

StockPilot is a paper-portfolio agent on Base Sepolia. It scores stocks by their net asset value, and it has one hard rule: a holding whose NAV is more than seven days old does not qualify. The problem is that the rule only lives in the Python agent. Between daily runs, a stale NAV can sit there unnoticed, and nothing stops the next run from acting on it.

StockPilot Reactive Guard moves that rule on-chain. A Reactive contract remembers the source timestamp of each holding's last verified NAV, next to its latest target weight. When a fresh NAV is published, the holding qualifies for scoring. When the NAV passes seven days without a fresh reading, the contract pauses any increase in that holding's paper allocation. When a fresh NAV arrives, it qualifies again. The Python agent can be offline the whole time — the rule keeps working.

Two details matter. First, the original timestamp governs: if tomorrow's run reads the same NAV again, the eligibility window does not extend. Re-reading an old price twice does not buy it another week. Second, the guard stores the target weight together with the timestamp, so the pause decision always sees the allocation it guards.

## How it works

Three contracts, two chains.

- NavRegistry (Base Sepolia) receives timestamped NAV publications from the agent and emits NavPublished with the holding, the NAV, its source timestamp, and the current target weight.
- NavStalenessGuard (Lasna, Reactive) subscribes to NavPublished. It stores the governing timestamp per holding, applies the anti-refresh rule, and calls back with the eligibility decision.
- GuardExecutor (Base Sepolia) holds the paused flag per holding and the target weight. Only the official Reactive callback proxy can change it. `canIncrease` answers whether a holding may grow.

All wiring is verified on-chain: the guard points at the executor, the executor accepts callbacks only from the guard, and every callback arrived through the official proxy.

## Contracts (all Sourcify exact_match, testnet)

- NavRegistry, Base Sepolia: 0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3 — https://repo.sourcify.dev/contracts/84532/0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3/
- NavStalenessGuard, Lasna: 0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6 — https://repo.sourcify.dev/contracts/5318007/0x32BF8adb7c29305a4447a529C1eCdA8083CDa8c6/
- GuardExecutor, Base Sepolia: 0x456a54299C8F0035dBbD92B1553555147f278d11 — https://repo.sourcify.dev/contracts/84532/0x456a54299C8F0035dBbD92B1553555147f278d11/

## Live loops (5/5 verified end-to-end, 4 Dec 2026)

Each loop is one publish on Base Sepolia, one reactive transaction on Lasna, and one callback back to Base Sepolia through the official proxy. Final guard counters: 5 events handled, 5 callbacks requested, 1 stale event. Every callback came from relayer 0xf9f61c1d3325e2d4abb55dd9e0db84f7a0d914b0.

| Loop | What happened | Publish (Base) | Reactive (Lasna) | Callback (Base) | End to end |
|---|---|---|---|---|---|
| 1 | NVDAc NAV $186.10 fresh, weight 2500, eligible | 0x53c147dc1ba0c8d9eb9c37756661480aeba6886c450e9eb1743f3cc69f9381b3 (block 67202712) | 0x232e38c3ba0a378a6a65536da08dda27986fcc2f0e431bbb0792190207084259 (block 9910333) | 0x85ee3818c767d920b5d3a8ad36ad6b7ef3b9604334838decd3558d02a2e5cc0c (block 67202723) | 2s |
| 2 | NVDAc same NAV $186.10 re-read with a newer timestamp, weight 3000. Anti-refresh proof: the governing timestamp stayed at Loop 1's value, still eligible | 0x826e9620ae80f64a088bcf70ad91eae20e406456fbbdb8255e6ff1f24099e7a5 (block 67203243) | 0x543e7f31bab540436df34d049e9765143e0c2d2ca5ccbd3e3d17103849b51741 (block 9910430) | 0x80b6531c9a3d693e983ca6c3750180c5522af2b742be31b973d1255cce65380d (block 67203249) | 1s |
| 3 | NVDAc NAV $185.42, source timestamp 8 days old. PAUSED, canIncrease false | 0xce7621a34ef1900651e4f77011c812de3cfd8a78c19ef23f3d033068ae49253e (block 67203510) | 0x0992ec30f237aff5d473cb89b60260c7a8b9bdab9ee972305b239e5a68dcdb4b (block 9910480) | 0xf14b9144e7fb67a05ffb4c623e5c414ea3c16cd190795b0b91308a72c5c7a28e (block 67203519) | 2s |
| 4 | NVDAc NAV $187.05 fresh. RECOVERED, paused false again | 0x5eba9796e1faec4a386cf306a2cdce6d72be5583792f3a63db4faf1af1a8041f (block 67203769) | 0xdf270364fe1a22f596eb40845c30b0fe82d5031a0e7c9b2817aa0a25177ecca3 (block 9910527) | 0x5a231c3c7816e5e6061142cef9dc076a986dae5cf90a3527e598053d64dc8e3f (block 67203778) | 2s |
| 5 | INTCc NAV $34.20 fresh, weight 1500, eligible (second holding) | 0x55b673425ae4832446a248f7eda565cfd24a841bed3c8d70697ae501d863ad61 (block 67204032) | 0x9aebc987c3d9a654f2afa8a8ffbd25798d00dd984d5257456fa3cf85f176e77a (block 9910577) | 0xc018b7f1d2c6b711a7bb6bf0c90560609d59983a5d2cf8e739cf416f06f4e64d (block 67204044) | 2s |

Full per-loop records with timestamps, counters, and end states: `loops/loop-1.json` through `loops/loop-5.json` in the repo, merged in `docs/loops.json`.

## Links

- Repo: https://github.com/andiPangeranm142/stockpilot-reactive-guard
- Dashboard (live reads, no hardcoded figures): https://andipangeranm142.github.io/stockpilot-reactive-guard/
- Demo video: DONE — 1:30 (90s), 1920x1080, voiceover + burned-in English subtitles. Master file in the repo: `video/stockpilot-reactive-guard-demo.mp4`. YouTube link to be pasted here at submit time.
- StockPilot (the agent this guards, submitted separately to Base Stocks Maxxing): https://github.com/andiPangeranm142/stockpilot

## Tests

50 Foundry tests passing, 5 suites, including the seven-day boundary (exactly 7 days is fresh, 7 days plus 1 second is stale), the anti-refresh case, and a fork replay of a real delivered event. Run with `forge test`.

## Honest limits

- Testnet only. NAV values in the loops are timestamped test data, not live market prices.
- The paper portfolio is StockPilot's; this guard enforces the freshness rule, it does not pick stocks or move real money.
- Loop 2's recorded reactive latency reads -1 second: a one-second block-clock skew between the two chains, not a negative latency. End to end was 1 second.

## Origin

Built 4 Dec 2026 after Reactive ambassador Garcia Capital (@Garcia_Capital) invited StockPilot into the buildathon with exactly this rule: pause allocation increases while the NAV is stale, let it qualify again on a fresh NAV, and keep the rule working while the Python agent is offline. The build follows that message as written, including the anti-refresh detail and the target weight stored next to the timestamp.
