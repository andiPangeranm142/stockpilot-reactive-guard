# VIDEO SCRIPT — StockPilot Reactive Guard (demo, under 3 minutes)

> Status: STORYBOARD + SCRIPT DRAFT, prepared 4 Dec 2026 in the proactivity look-back. Not yet recorded. Needs Andi's track choice only for one line in the closing card (Shot 7). Narration is written for the voice clone (short, simple sentences). All demo shots show the real working product: the live dashboard, the explorers, and the repo. No mockups.

## Logline
StockPilot trusts a stock's NAV only while it is fresh. When the NAV goes stale between daily runs, nothing stops the next run from acting on it — until a Reactive contract starts watching the clock.

## Structure
Problem and solution. Hook, build, turn, peak, landing.

## Narration script (English, voice clone)

1. "StockPilot scores stocks by their net asset value. One rule matters most. A NAV older than seven days does not qualify."
2. "But the rule lives only in the Python agent. Between daily runs, a stale NAV can sit there. Nothing stops the next run from using it."
3. "So we moved the rule on-chain. A Reactive contract remembers when each NAV was verified, next to its target weight. If the NAV passes seven days, it pauses any increase in that holding. A fresh NAV lets it qualify again. The agent can be offline. The rule keeps working."
4. "Here it is live. Three contracts. A registry on Base Sepolia, a guard on Lasna, and an executor back on Base Sepolia."
5. "Loop three is the proof. We published a NAV eight days old. The guard saw it, and the executor paused the holding in two seconds."
6. "And this is the detail that matters. Loop two read the same NAV again, with a newer timestamp. The guard kept the original timestamp. Reading an old price twice does not buy another week."
7. "Fresh NAV, and it recovers. A second holding works too. Five loops, all verified, all on-chain. The code, the dashboard, and every transaction are linked below."

> Narration note (4 Dec, verified): line 1 is spoken as "Stock Pilot scores stocks…" — the name spaced, because the clone slurs the compound "StockPilot scores". Subtitles keep the written "StockPilot". Whisper base-model check on the 0.88x-slowed take heard "Stock pilots scores stocks … NAV …" — clean.
>
> Line 6 was rephrased 4 Dec from "Loop two re-read the same NAV with a newer timestamp" to "Loop two read the same NAV again, with a newer timestamp": two takes could not say "two re-read" clearly (heard as "read" / "look to read"), while "read … again" keeps the meaning in words the clone says cleanly. The anti-refresh point is unchanged — the next sentence ("The guard kept the original timestamp") still does the explaining, and the on-screen Blockscout log shows the governing asOf.

## Shot list

| # | Time | Shot | What is on screen | Camera / motion | Narration |
|---|---|---|---|---|---|
| 1 | 0:00–0:12 | Hook: the rule | StockPilot dashboard, a holding row with its NAV age counting up past 7 days (zoom to the age field) | Slow push in on the age field, hard cut in | Lines 1–2 |
| 2 | 0:12–0:28 | The gap | StockPilot agent terminal idle between runs; calendar days passing (simple date overlay, 3 quick cuts) | Static frames, hard cuts on each day | Line 2 continues |
| 3 | 0:28–0:55 | The build | Guard dashboard architecture row: registry → guard → executor; then the repo file tree (src, three contracts) | Slow lateral track across the diagram, then a gentle scroll down the repo | Line 3 |
| 4 | 0:55–1:20 | Live proof, pause | Dashboard holdings table: NVDAc row flips to PAUSED; cut to Basescan callback tx 0xf14b91… (status 1, block 67203519) | Push in on the status cell, hard cut to explorer, slow scroll through the tx | Line 5 |
| 5 | 1:20–1:50 | Live proof, anti-refresh | Guard state read: governing lastNavAt stays 1796362396 after the Loop 2 re-publish; overlay text: "Same NAV. Original timestamp governs." | Static on the state read, kinetic text overlay fades in on the key line | Line 6 |
| 6 | 1:50–2:15 | Recovery + second holding | Dashboard: NVDAc back to eligible (Loop 4), INTCc row eligible (Loop 5); quick cuts through the two callback txs | Lateral track across the two rows, hard cuts | Line 7 first half |
| 7 | 2:15–2:30 | Landing | Closing card: project name, repo + dashboard links, track line "Reactive Meets AI", "Built 4 Dec 2026, testnet" | Static card, fade out | Line 7 second half |

## Asset requirements

- Screen recordings (real product, browser): Guard dashboard (https://andipangeranm142.github.io/stockpilot-reactive-guard/), StockPilot dashboard (https://andipangeranm142.github.io/stockpilot/), Basescan tx pages for the Loop 3 callback (0xf14b9144e7fb67a05ffb4c623e5c414ea3c16cd190795b0b91308a72c5c7a28e) and Loop 2 callback (0x80b6531c9a3d693e983ca6c3750180c5522af2b742be31b973d1255cce65380d), Reactscan for the reactive txs, GitHub repo page.
- Narration: 7 segments, voice clone venv `~/workspace/.venv-xtts`, sample `~/workspace/user/voice-sample-andi-pangeran-maulana.ogg`. Unset proxy vars (including no_proxy/NO_PROXY) before running. One WAV per segment, RMS-checked.
- Music: minimal royalty-free bed under narration, ducked under every spoken line. No original composition.
- Subtitles: burned in with ffmpeg from the script, word-checked against the Whisper transcript of the finished narration before delivery.

## Editing timeline

- Record narration first, cut picture to the voice.
- Cut clips to the storyboard durations, join in order, hard cuts except a dissolve on the day-passing beat (Shot 2) and the fade out (Shot 7).
- Kinetic typography only for the anti-refresh line (Shot 5) and the closing card (Shot 7).
- Normalise the final mix to about -14 LUFS. Runtime target 2:30, hard limit 3:00.

## Verification before delivery

- Watch the finished video start to finish on a phone screen (it will be judged on phones).
- Transcribe the narration with faster-whisper and compare with the script word by word.
- Confirm the YouTube upload is unlisted or public exactly as the submission needs, and that the DoraHacks embed plays the right video ID.
- Confirm every link on the closing card opens (repo, dashboard).

## Adaptations — 4 Dec 2026 (production notes; locked script above unchanged)

- Shot 1: NO counting animation. The StockPilot dashboard does not show a counting NAV age, so the shot shows what is really there — the scores table / Freshness area — with a slow push-in. The rule itself is carried by narration + a short text overlay, never by fabricated data.
- Shot 4: Basescan is Cloudflare-blocked (403) from the recording VM, so all Base Sepolia tx pages are Blockscout (base-sepolia.blockscout.com), and Lasna txs are Reactscan (lasna.reactscan.net). Loop 3 callback: 0xf14b9144e7fb67a05ffb4c623e5c414ea3c16cd190795b0b91308a72c5c7a28e. Loop 2 callback: 0x80b6531c9a3d693e983ca6c3750180c5522af2b742be31b973d1255cce65380d.
- Shot 5: the guard dashboard loop cards do NOT render the governing timestamp (they show the published asOf), so the anti-refresh proof on screen is the Blockscout Logs tab of the Loop 2 callback tx, where the EligibilityUpdated event carries asOf 1796362396 — the original timestamp, not the re-published one. Backup: the GitHub view of loops/loop-2.json, which records governingAsOf 1796362396.
- Shot 7: closing card track line = "Reactive Meets AI" (FINAL, decided 4 Dec 2026 — do not change again). Closing narration line 7 does not mention the track, so no re-recording is needed.
