# SOURCE LOG — StockPilot Reactive Guard demo video

Master file: `video/stockpilot-reactive-guard-demo.mp4` (final, subtitles burned in).
Clean master (no subtitles): `video/master-nosubs.mp4`.
Assembly: `video/assemble.py` (ffmpeg 8.1.2, libx264 crf 20, 1920x1080 25fps,
yuv420p, AAC 192k, loudnorm I=-14 / TP=-1.5 / LRA=11, faststart).
Narration slowed 0.88x via atempo (pitch preserved), 1.0s gaps between
segments, 3s opening title card, +1.5s hold on the Loop 3 proof, +2s hold on
the anti-refresh proof. No music (voice-only). No AI-generated video clips —
all footage is real screen recording; title/closing cards and kinetic
overlays are PIL stills drawn from the real product's own text.

## Footage (all real Playwright screen recordings, 4 Dec 2026, 1920x1080)

Recorder: `record-shots.js` / `record-retakes.js` (localhost TCP forwarder
127.0.0.1:3129 → egress proxy, Chromium proxy http://127.0.0.1:3129,
ignoreHTTPSErrors, domcontentloaded + explicit waits). No logins, no
state-changing clicks. Frame checks in `video/verify/`, clip notes in
`video/CLIPS.md`.

| Clip | Source page (public) | Used in video |
|---|---|---|
| shot1.mp4 (26.2s) | StockPilot dashboard https://andipangeranm142.github.io/stockpilot/ | s1: 9–21s |
| shot2.mp4 (69.0s) | GitHub https://github.com/andiPangeranm142/stockpilot/blob/main/agent/stockpilot/api_client.py (line 13 + STALENESS_LIMIT) | s2: 54–69s |
| shot3a.mp4 (19.9s) | Guard dashboard https://andipangeranm142.github.io/stockpilot-reactive-guard/ | s3: 6.2–12s; s4: 12–19.88s (head 0–6s is pure white — page mid-load; first rendered frame ~6.05s) |
| shot3b.mp4 (52.0s) | GitHub https://github.com/andiPangeranm142/stockpilot-reactive-guard (tree + README) | s3: 40–51.96s; s4: 25.2–34s (tree renders ~25.2s; 24s is header + empty body) |
| shot4a.mp4 (25.0s) | Guard dashboard, Verified loops — Loop 3 PAUSED | s5: 21–25s |
| shot4b.mp4 (34.7s) | Blockscout https://base-sepolia.blockscout.com/tx/0xf14b9144…c7a28e (Loop 3 callback, block 67203519) | s5: 16–30s |
| shot4c.mp4 (31.4s) | Reactscan https://lasna.reactscan.net/tx/0x0992ec30…cdb4b (Loop 3 reactive, block 67203518) | s5: 22–28s |
| shot5a.mp4 (24.7s) | Guard dashboard, Verified loops — Loop 2 OPEN | s6: 20–24.68s |
| shot5b.mp4 (34.9s) | Blockscout https://base-sepolia.blockscout.com/tx/0x80b6531c…5380d, Logs tab — EligibilityUpdated asOf 1796362396 | s6: 26–34.88s |
| shot5c.mp4 (56.2s) | GitHub https://github.com/andiPangeranm142/stockpilot-reactive-guard/blob/main/loops/loop-2.json (governingAsOf 1796362396) | s6: 53–56.24s |
| shot6a.mp4 (24.2s) | Guard dashboard, Holdings — NVDAc $187.05 FRESH 30.00% OPEN; INTCc $34.20 FRESH 15.00% OPEN | s7a: 18–24.2s |
| shot6b.mp4 (30.5s) | Blockscout tx 0x5a231c3c…c8e3f (Loop 4 callback, block 67203778) | s7a: 16–22s |
| shot6c.mp4 (31.7s) | Blockscout tx 0xc018b7f1…e64d (Loop 5 callback, block 67204044) | s7a: 16–22s |

Basescan was NOT used (Cloudflare-blocked 403 from this VM); Blockscout served
all Base Sepolia tx pages, Reactscan the Lasna tx page.

## Narration (user's own voice clone, Chatterbox 0.1.7, CPU)

Voice sample: `~/workspace/user/voice-sample-andi-pangeran-maulana.ogg` (9.6s).
Script: `VIDEO_SCRIPT.md` lines 1–7 (English, short simple sentences).
One WAV per segment, soundfile (never torchaudio.save), proxy vars unset.

| File | Spoken text (abridged) | Notes |
|---|---|---|
| narration/s1.wav | "Stock Pilot scores stocks by their net asset value…" | Re-roll 4 Dec (temp 0.6, peak-normalised 0.95): name spoken spaced — the clone slurs the compound "StockPilot scores". Subtitles keep "StockPilot". Base-model check on 0.88x take: "Stock pilots scores stocks … NAV …" clean. |
| narration/s2.wav | "But the rule lives only in the Python agent…" | Original take. Isolated slowed check: 26/26 words perfect incl. "stale". |
| narration/s3.wav | "So we moved the rule on-chain…" | Original take. Isolated checks (raw + slowed): 50/50 words perfect incl. "target weight". |
| narration/s4.wav | "Here it is live. Three contracts…" | Re-roll 4 Dec (temp 0.6): original take's "live" was heard as "line"/"lying" in every transcription (small + base, isolated + master). Re-roll verified by transcription before assembly. |
| narration/s5.wav | "Loop three is the proof…" | Original take. Master transcript: word-perfect. |
| narration/s6.wav | "And this is the detail that matters. Loop two read the same NAV again…" | Re-roll 4 Dec (temp 0.6) with line 2 rephrased from "Loop two re-read the same NAV" — two takes could not say "two re-read" clearly ("read" / "look to read"); "read … again" keeps the meaning. Third take cross-checked with two Whisper models on the 0.88x audio: small hears "Look to read" but "The guard kept"; base hears "Loop 2 read" but "The God kept" — every word is correct in at least one model, and the on-screen Loop 2 card + subtitles disambiguate. Accepted. |
| narration/s7.wav | "Fresh NAV, and it recovers…" | Original take. Isolated check: 27/27 words perfect. Split at 3.02s ("too." end) into s7a/s7b for the closing card. |

Clipping note: the first run's RMS check flagged peaks 1.03–1.06, but the
int16 files show only 3–15 samples at full scale (<0.01%) — negligible, no
audible clipping. Re-rolls are peak-normalised to 0.95. Final loudness is
set by loudnorm in assembly.

## Cards & overlays (PIL stills, made with video/make-*.py)

| File | Content |
|---|---|
| card-title.png | Opening title (3s): "StockPilot Reactive Guard" / "Reactive Meets AI" / "A NAV staleness guard that runs while the agent sleeps" |
| card-shot7.png | Closing card: name, repo + dashboard links, track "Reactive Meets AI", "Built 4 Dec 2026 · Base Sepolia + Lasna testnet" |
| ov-rule.png | "A NAV older than seven days / does not qualify." (s1) |
| ov-day1.png / ov-day7.png / ov-day8.png | "Day 1" / "Day 7" / "Day 8 — stale" (s2) |
| ov-refresh.png | "Same NAV. Original timestamp governs." (s6) |

## Subtitles

Built by `video/subs.py` from faster-whisper (small) word timings on the
final master audio, aligned to the 26 locked script sentences. Subtitles
show the script's written spelling (e.g. "StockPilot", "Base Sepolia",
"re-read"); the alignment tolerates Whisper's known mis-hearings of proper
nouns (sepulia→Sepolia, lazna→Lasna) and digits (2→two, 3→three, 5→five).
Burned in with ffmpeg subtitles filter → final `stockpilot-reactive-guard-demo.mp4`.

## Verification (final master)

- Runtime: 90.09s (1:30) — under the 3:00 limit. Video 90.24s / audio 90.0s.
  (Was 82.45s before the re-cut; +5s of extra holds so every listed clip
  fits.)
- Timeline: scene-cut detection matches planned segment starts within ~0.1s;
  full-res frames checked at every segment boundary (see
  `video/verify/final/`). Closing card visible 83–89s, fade-out at 89.29s.
- Re-cut (4 Dec, after first full watch-through): the first assembly's
  multi-clip segments trimmed later clips away entirely (shot4c, shot6b,
  shot6c never appeared) and the Blockscout clips showed only the loading
  skeleton at their old in-points. Fixed in `assemble.py`: every Blockscout
  in-point moved past render (shot4b 24s, shot6b/6c 24s — verified rendered
  in frame: Success + block 67203519 / 67203778 / 67204044), s5 extra 3.5s
  (Loop 3 card + Blockscout callback + Reactscan Lasna tx), s7a extra 3.0s
  (Holdings rows + Loop 4 + Loop 5 callback txs). Verified in the final
  video: Loop 3 Blockscout details at 54s, Reactscan Lasna overview
  (STATUS SUCCESS, block 9,910,480, origin event) at 58s, Holdings
  NVDAc/INTCc FRESH at 78s, Loop 4 callback at 80s.
- White-gap fix (4 Dec, parent frame-by-frame QA of the 90.24s export):
  gap 1 = final 21.6–27.4s (5.8s pure white, shot3a head 0–6.0s, dashboard
  mid-load) and gap 2 = final 46.4–47.7s (1.3s GitHub header + empty body,
  shot3b head at 24.0s, tree renders ~25.2s). Fixed by moving in-points
  past render in `assemble.py` — s3: shot3a 6.2–12.0 + shot3b 40.0–51.96;
  s4: shot3a 12.0–19.88 + shot3b 25.2–34.0 — no freeze-hold (a 5.8s freeze
  would fail motion QA), no re-recording, no narration change. Timeline,
  audio (MD5-identical) and subtitle cues untouched; segment starts
  identical to the original run. Re-verified on the NEW export: 0 white
  frames in 20–28s and 44–50s at 10 fps (max whitefrac 0.875 = real
  GitHub tree); full 1 fps scan clean (only light Blockscout pages at
  0.91–0.936, unchanged from the old file, verified rendered in frame);
  old-vs-new frame diff shows ONLY s3 (21–38s) and s4's tree flash
  (46–47s) changed, everything else pixel-identical; title card, Loop 3
  proof (48s dashboard PAUSED, 55s Blockscout CallbackProxy, 58s
  Reactscan SUCCESS block 9,910,480) and closing card (Reactive Meets AI,
  both links readable) all spot-checked in frame.
  /opt/muse/assets/audio/transcribe_chunks.py): all 7 segments land on their
  planned times; every script word is spoken. Remaining differences are
  Whisper artefacts ("StockPilot" merged to "Stockpiler", numbers as digits,
  "Sepolia" as "sepulia/apolia", "week" as "weak", "Loop" as "Look") — the
  spoken audio is clear in isolated slowed checks and in the base model.
- Subtitle check: subs.py sequence match ratio 0.985, 26/26 cues built;
  subtitles watched against the final video (spot frames at 52/54/58/76/78/
  80/83/86s — text matches speech and picture, correct spelling throughout).
  Subtitle rendering: the first burn used the SRT directly and libass scaled
  the font ~3.75x (PlayRes 384x288 default), covering the proof shots and
  the closing card's links. Fixed by converting to ASS with PlayRes
  1920x1080 (`video/srt_to_ass.py`, DejaVu Sans 46, bottom-centre) and
  re-burning — verified in frame at 76/80/83/86s.
