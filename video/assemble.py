"""Assemble the StockPilot Reactive Guard demo video.

Picture is cut to the narration: each picture segment lasts as long as its
(slightly slowed) narration segment + gap, plus a small extra hold where
the proof deserves dwell time. Run after narration is done:
  python3 video/assemble.py --split-s7 <seconds> [--out video/stockpilot-reactive-guard-demo.mp4]
Renders the clean master (video/master-nosubs.mp4 by default); subtitles
are burned in a second pass from the whisper-timed SRT (see video/subs.py).

Pacing note: the locked script is ~220 words and the voice clone speaks
fast (~200 wpm), so the raw narration is only ~63s. To reach a watchable
~1:25 without padding dead air: narration slowed to 0.88x (pitch kept),
1.0s gaps between segments, a 3s opening title card, and 1.5–2s extra
holds on the two proof shots (Loop 3 PAUSED, Loop 2 log asOf).

Re-cut note (4 Dec, after first full watch-through): multi-clip segments
play clips sequentially and trim the total, so later clips were cut off
entirely (shot4c, shot6b, shot6c never appeared) and the Blockscout clips
showed only the loading skeleton at their old in-points. Fixed by (a)
moving every Blockscout in-point past render (shot4b 24s, shot6b/6c 24s —
verified rendered in frame), and (b) extra holds so every listed clip
fits: s5 extra 3.5s (Loop 3 card + Blockscout callback + Reactscan),
s7a extra 3.0s (Holdings rows + Loop 4 + Loop 5 callback txs).

White-gap fix (4 Dec, frame-by-frame QA of the finished 90.24s export):
shot3a's head is pure white 0.0–6.0s (dashboard page mid-load; first
rendered frame ~6.05s) so s3 showed 5.8s of white (final 21.6–27.4s), and
shot3b's head at 24.0s is GitHub header + empty body (tree renders
~25.2s) so s4 showed 1.3s of white (final 46.4–47.7s). Fixed by moving
in-points past render, NOT by freeze-holding (a 5.8s freeze would fail
motion QA): s3 now uses shot3a 6.2–12.0 + shot3b 40.0–51.96, s4 uses
shot3a 12.0–19.88 + shot3b 25.2–34.0. The dashboard scroll stays
continuous across the s3/s4 boundary (s3 ends at shot3a 12.0, s4 resumes
at 12.0). Segment durations, audio, overlays and subtitles are untouched.
"""
import argparse
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VIDEO = os.path.join(ROOT, "video")
CLIPS = os.path.join(VIDEO, "clips")
NARR = os.path.join(VIDEO, "narration")
FFMPEG = "/usr/bin/ffmpeg"
FFPROBE = "/usr/bin/ffprobe"
GAP = 1.0      # seconds of silence between narration segments
TEMPO = 0.88   # narration slow-down (atempo, pitch preserved)
TITLE_DUR = 3.0

# Picture segments in timeline order. "audio" is the narration wav (None =
# silence). "extra" is additional picture hold beyond narration+gap.
SEGMENTS = [
    {"audio": None, "dur": TITLE_DUR, "extra": 0.0,
     "clips": [("card-title.png", 0.0, 0.0)], "overlays": []},
    {"audio": "s1.wav", "extra": 0.0,
     "clips": [("shot1.mp4", 9.0, 21.0)],
     "overlays": [("ov-rule.png", 0.15, 0.75)]},
    {"audio": "s2.wav", "extra": 0.0,
     "clips": [("shot2.mp4", 54.0, 69.0)],
     "overlays": [("ov-day1.png", 0.05, 0.33),
                  ("ov-day7.png", 0.36, 0.64),
                  ("ov-day8.png", 0.67, 0.97)]},
    {"audio": "s3.wav", "extra": 0.0,
     "clips": [("shot3a.mp4", 6.2, 12.0), ("shot3b.mp4", 40.0, 51.96)],
     "overlays": []},
    {"audio": "s4.wav", "extra": 0.0,
     "clips": [("shot3a.mp4", 12.0, 19.88), ("shot3b.mp4", 25.2, 34.0)],
     "overlays": []},
    {"audio": "s5.wav", "extra": 3.5,
     "clips": [("shot4a.mp4", 21.0, 25.0), ("shot4b.mp4", 24.0, 30.32),
               ("shot4c.mp4", 22.0, 24.0)],
     "overlays": []},
    {"audio": "s6.wav", "extra": 2.0,
     "clips": [("shot5a.mp4", 20.0, 24.68), ("shot5b.mp4", 26.0, 34.88),
               ("shot5c.mp4", 53.0, 56.24)],
     "overlays": [("ov-refresh.png", 0.45, 0.95)]},
    # s7 split at the sentence boundary (measured with whisper):
    # part 1 = "Fresh NAV, and it recovers. A second holding works too."
    # part 2 = "Five loops, all verified, all on-chain. The code, the
    # dashboard, and every transaction are linked below."
    {"audio": "s7a.wav", "extra": 3.0,
     "clips": [("shot6a.mp4", 21.0, 23.5), ("shot6b.mp4", 24.0, 26.5),
               ("shot6c.mp4", 24.0, 26.5)],
     "overlays": []},
    {"audio": "s7b.wav", "extra": 0.0,
     "clips": [("card-shot7.png", 0.0, 0.0)],
     "overlays": []},
]


def probe_dur(path):
    r = subprocess.run([FFPROBE, "-v", "error", "-show_entries",
                        "format=duration", "-of", "csv=p=0", path],
                       capture_output=True, text=True, check=True)
    return float(r.stdout.strip())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=None)
    ap.add_argument("--split-s7", type=float, required=True,
                    help="seconds into s7.wav where part 1 ends")
    args = ap.parse_args()

    # Split s7.wav into s7a/s7b (raw, before tempo).
    subprocess.run([FFMPEG, "-nostdin", "-v", "error", "-y",
                    "-i", os.path.join(NARR, "s7.wav"),
                    "-t", str(args.split_s7),
                    os.path.join(NARR, "s7a.wav")], check=True)
    subprocess.run([FFMPEG, "-nostdin", "-v", "error", "-y",
                    "-ss", str(args.split_s7),
                    "-i", os.path.join(NARR, "s7.wav"),
                    os.path.join(NARR, "s7b.wav")], check=True)

    # Slowed narration durations (what the timeline uses).
    slow = {}
    for seg in SEGMENTS:
        a = seg["audio"]
        if a is None:
            slow["title"] = TITLE_DUR
        else:
            slow[a] = probe_dur(os.path.join(NARR, a)) / TEMPO

    order = ["title", "s1.wav", "s2.wav", "s3.wav", "s4.wav", "s5.wav",
             "s6.wav", "s7a.wav", "s7b.wav"]
    seg_by_key = {"title": SEGMENTS[0]}
    for seg in SEGMENTS[1:]:
        seg_by_key[seg["audio"]] = seg

    starts, total = {}, 0.0
    for key in order:
        starts[key] = total
        seg = seg_by_key[key]
        total += slow[key] + GAP + seg["extra"]
    total -= GAP  # no trailing gap after the last segment
    print("slowed durations:", {k: round(slow[k], 2) for k in order})
    print("starts:", {k: round(starts[k], 2) for k in order})
    print(f"TOTAL runtime: {total:.2f}s")
    if total > 180:
        print("WARNING: over the 3:00 hard limit!", file=sys.stderr)

    inputs, filt = [], []

    def add_input(path):
        inputs.extend(["-i", path])
        return len(inputs) // 2 - 1  # file index, not flat-list position

    vlabels = []
    for key in order:
        seg = seg_by_key[key]
        target = slow[key] + GAP + seg["extra"]
        if key == order[-1]:
            target = slow[key]  # last segment: no trailing gap/extra
        parts = []
        for (fname, cin, cout) in seg["clips"]:
            if fname.endswith(".png"):
                idx = add_input(os.path.join(VIDEO, fname))
                filt.append(f"[{idx}:v]scale=1920:1080,fps=25,"
                            f"trim=duration={target:.3f},setpts=PTS-STARTPTS[vp{len(parts)}]")
                parts.append(f"[vp{len(parts)}]")
                continue
            idx = add_input(os.path.join(CLIPS, fname))
            filt.append(f"[{idx}:v]trim=start={cin:.2f}:end={cout:.2f},"
                        f"setpts=PTS-STARTPTS,scale=1920:1080:force_original_aspect_ratio=increase,"
                        f"crop=1920:1080,fps=25[vp{len(parts)}]")
            parts.append(f"[vp{len(parts)}]")
        # NOTE (4 Dec): tpad MUST NOT be applied to video-clip segments.
        # trim=duration alone gives the exact target (verified: s2 chain
        # 211 frames / 8.44s). Adding tpad after trim on video DOUBLES the
        # segment (s2 came out 422 frames / 16.88s) — tpad misreads the
        # trimmed stream's length and pads a full extra copy. Stills (PNG)
        # are the opposite: one frame is only 0.04s, so they NEED tpad.
        is_still = all(fname.endswith(".png")
                       for (fname, _, _) in seg["clips"])
        seg_filt = (f"trim=duration={target:.3f},"
                    + (f"tpad=stop_duration={target:.3f}:stop_mode=clone,"
                       if is_still else "")
                    + f"setpts=PTS-STARTPTS[seg_{key}]")
        if len(parts) == 1:
            filt.append(f"{parts[0]}{seg_filt}")
        else:
            filt.append(f"{''.join(parts)}concat=n={len(parts)}:v=1:a=0,"
                        f"{seg_filt}")
        vlabels.append(f"[seg_{key}]")

    filt.append(f"{''.join(vlabels)}concat=n={len(vlabels)}:v=1:a=0,"
                f"fps=25,format=yuv420p[vbase]")
    cur = "[vbase]"
    for key in order:
        seg = seg_by_key[key]
        for (png, f0, f1) in seg["overlays"]:
            idx = add_input(os.path.join(VIDEO, png))
            o_start = starts[key] + f0 * slow[key]
            o_end = starts[key] + f1 * slow[key]
            filt.append(f"[{idx}:v]format=rgba,"
                        f"setpts=PTS-STARTPTS+{o_start:.2f}/TB,"
                        f"fade=t=in:st={o_start:.2f}:d=0.5:alpha=1,"
                        f"fade=t=out:st={o_end - 0.5:.2f}:d=0.5:alpha=1[ov_{key}_{png}]")
            filt.append(f"{cur}[ov_{key}_{png}]overlay=(W-w)/2:H-h-90:"
                        f"enable='between(t,{o_start:.2f},{o_end:.2f})'[vtmp]")
            cur = "[vtmp]"
    filt.append(f"{cur}fade=t=in:st=0:d=0.4,"
                f"fade=t=out:st={total - 0.8:.2f}:d=0.8[vout]")

    alabels = []
    for i, key in enumerate(order):
        seg = seg_by_key[key]
        if seg["audio"] is None:
            filt.append(f"anullsrc=r=24000:cl=mono:d={slow[key]:.3f}[asil{i}]")
            alabels.append(f"[asil{i}]")
        else:
            idx = add_input(os.path.join(NARR, seg["audio"]))
            filt.append(f"[{idx}:a]atempo={TEMPO},aresample=24000[aslow{i}]")
            alabels.append(f"[aslow{i}]")
        # silence gap after this segment (except the last) + extra hold silence
        if i < len(order) - 1:
            gd = GAP + seg["extra"]
            filt.append(f"anullsrc=r=24000:cl=mono:d={gd:.3f}[gsil{i}]")
            alabels.append(f"[gsil{i}]")
    filt.append(f"{''.join(alabels)}concat=n={len(alabels)}:v=0:a=1,"
                f"loudnorm=I=-14:TP=-1.5:LRA=11[aout]")

    out = args.out or os.path.join(VIDEO, "master-nosubs.mp4")
    cmd = [FFMPEG, "-nostdin", "-v", "error", "-y"] + inputs + [
        "-filter_complex", ";".join(filt),
        "-map", "[vout]", "-map", "[aout]",
        "-c:v", "libx264", "-crf", "20", "-preset", "medium",
        "-pix_fmt", "yuv420p", "-r", "25",
        "-c:a", "aac", "-b:a", "192k",
        "-movflags", "+faststart", out,
    ]
    print("running ffmpeg with", len(inputs), "inputs ...", flush=True)
    subprocess.run(cmd, check=True)
    print("WROTE", out, f"runtime {total:.2f}s")


if __name__ == "__main__":
    main()
