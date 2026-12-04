# StockPilot Reactive Guard — STATUS 4 Dec 2026 ~13:15 WIB

Work RESUMED (user: "buat sesuai video aja" / "knp berhenti build?"). Spec correction applied (anti-refresh + target weight, v2 contracts deployed 4 Dec). Then a REAL BUG was found in the v2 guard — see below. Build is now BLOCKED on testnet funding (see "BLOCKER").

## DONE (4 Dec, after resume)

- **Spec correction (parent, ~10:02 WIB):** anti-refresh governing timestamp + targetWeightBps in NavPublished, stored by the guard and passed in the callback. 49/49 tests at that point.
- **v2 contracts deployed + Sourcify exact_match** (see `deployments.json`): NavRegistry `0xe49F7a7a23F82E18993A8dA083Fd511a4c4D96d3`, NavStalenessGuard `0xe3Ea3B519367A6310b603E5E30EDEbe5E22578D5` (funded 0.1 lREACT), GuardExecutor `0xAa565e102F7fB81D4A25764dceA39bA66C7e5329` (funded 0.0002 ETH). Wiring `setExecutor` tx `0x568f1917187dbfd1d25f8b34853badbae181ec5b761fb9e43b72811928ede53a`.
- **opCode bug FOUND + FIXED (4 Dec ~12:30–13:00 WIB):** the v2 guard's react() checked `log_.opCode != 1` (comment said LOG1). The relayer delivers **opCode 2** — one indexed parameter = TWO topics = LOG2 (proven by decoding the real reactive tx `0xc94fa03d…`, gasUsed 72640, zero logs; Reactive MCP `trace_origin_event` = REACTED_NO_CALLBACK). Loop 1's publish was processed in ~1s and silently dropped; the relayer is NOT stalled. The same wrong value was baked into the unit-test helper and the replay test, which is why 49 tests passed while on-chain react() dropped every event. Fix: `!= 2` + LOG2 comment; replay test now uses the exact delivered LogRecord (opCode 2, logIndex 16) against a fresh guard built from current source. **`forge test`: 50/50 passing, 5 suites.**
- **`script/run-loop.sh` timestamp bug fixed:** receipts carry no `blockTimestamp` — timestamps now come from `cast block` text output.
- **Funding consolidated (4 Dec ~13:00 WIB):** StockPilot wallet → deployer 0.00045 ETH (tx `0x23d44c07…`), user2 → deployer 0.00049 ETH (tx `0x05bb151f…`); faucet 0.00115 ETH → 0.115 lREACT (tx `0x1e3f98e1…`). Deployer now holds **0.153 lREACT + 0.0000739 ETH**. QDay testnet wallet checked — EMPTY on both chains. No other funded Andi testnet wallet found.
- **Repo:** HEAD `4025804` (spec correction). This commit (opCode fix + funding records) is next.
- **Dashboard:** live at https://andipangeranm142.github.io/stockpilot-reactive-guard/ (v2 addresses).

## BLOCKER — testnet funding shortfall (~0.11–0.13 lREACT)

Redeploy + 5 loops need ~0.26–0.28 lREACT (guard deploy ~0.11 + setExecutor ~0.008 + ~0.03/react × 5). On hand: 0.153 lREACT. **NEED ~0.002 Base Sepolia ETH to the deployer `0x16Db2156631c1Da81ea47DbD05605d3CE44589a1` via a public faucet** (parent to arrange) before the redeploy. Do NOT deploy underfunded — loops would die mid-way and burn the deploy cost.

## NOT DONE

- **Redeploy guard + executor** (registry unchanged) once funded; Sourcify-verify; mark v2 guard/executor superseded in `deployments.json`.
- **Loops 1–5 fresh** (the v2 publish `0x2e5a8cb4…` was consumed by the dropped react — the new guard will NOT see it; re-publish Loop 1). Loop plan: 1 fresh NVDAc $186.10 weight 2500 → eligible; 2 SAME nav, newer asOf, weight 3000 → anti-refresh proof (governing timestamp must stay at Loop 1's asOf); 3 CHANGED nav $185.42 asOf now−8d → paused; 4 CHANGED nav $187.05 fresh → unpaused; 5 fresh INTCc $34.20 weight 1500 → eligible.
- **`docs/loops.json`, README loop hashes, commit + push, dashboard live re-verify.**
- **`SUBMISSION_DRAFT.md`:** on hold (parent confirms the track). **DoraHacks submit + demo video:** parent's job.

## NOT TOUCHED (per task constraints)

Payday Split repo / contracts / DoraHacks page; StockPilot's Base submission. Only testnet funds moved; no mainnet, no real money. Deadline: build done Sat 5 Dec 2026 20:00 WIB; hard submit deadline Sun 6 Dec 2026 03:00 WIB.
