"""Build the subtitle SRT from whisper word timings on the master audio,
aligned to the locked script sentences. Also reports the word-by-word
match between what was spoken (whisper) and the script.

Usage:
  python3 video/subs.py --words <words.json> --out video/subs.srt
Word normalisation: lowercase, strip non-alphanumerics, digits -> words,
"stock pilot(s)/piler" -> "stockpilot", "on chain" -> "onchain", plus an
alias map for Whisper's mis-hearings of the proper nouns (sepulia->sepolia,
lazna->lasna). Alignment aids only — subtitle text always uses the script.
"""
import argparse
import json
import re

SENTENCES = [
    # s1
    "StockPilot scores stocks by their net asset value.",
    "One rule matters most.",
    "A NAV older than seven days does not qualify.",
    # s2
    "But the rule lives only in the Python agent.",
    "Between daily runs, a stale NAV can sit there.",
    "Nothing stops the next run from using it.",
    # s3
    "So we moved the rule on-chain.",
    "A Reactive contract remembers when each NAV was verified, next to its target weight.",
    "If the NAV passes seven days, it pauses any increase in that holding.",
    "A fresh NAV lets it qualify again.",
    "The agent can be offline.",
    "The rule keeps working.",
    # s4
    "Here it is live.",
    "Three contracts.",
    "A registry on Base Sepolia, a guard on Lasna, and an executor back on Base Sepolia.",
    # s5
    "Loop three is the proof.",
    "We published a NAV eight days old.",
    "The guard saw it, and the executor paused the holding in two seconds.",
    # s6
    "And this is the detail that matters.",
    "Loop two read the same NAV again, with a newer timestamp.",
    "The guard kept the original timestamp.",
    "Reading an old price twice does not buy another week.",
    # s7
    "Fresh NAV, and it recovers.",
    "A second holding works too.",
    "Five loops, all verified, all on-chain.",
    "The code, the dashboard, and every transaction are linked below.",
]


DIGITS = {"0": "zero", "1": "one", "2": "two", "3": "three", "4": "four",
          "5": "five", "6": "six", "7": "seven", "8": "eight", "9": "nine"}
# Whisper mis-hearings of this script's proper nouns / numbers. Alignment
# aids ONLY: the subtitle text always uses the script's spelling.
ALIASES = {"sepulia": "sepolia", "apolia": "sepolia",
           "basapolia": "sepolia", "lazna": "lasna",
           "stockpiler": "stockpilot", "sepolia": "sepolia"}


def norm(tok):
    t = "".join(c for c in tok.lower() if c.isalnum())
    t = DIGITS.get(t, t)
    return ALIASES.get(t, t)


def sent_words(s):
    toks = [norm(t) for t in re.findall(r"[A-Za-z0-9]+(?:-[A-Za-z0-9]+)?", s)]
    out = []
    for t in toks:
        if t == "onchain":
            out.append("onchain")
        else:
            out.append(t)
    return out


def srt_ts(sec):
    ms = int(round(sec * 1000))
    h, ms = divmod(ms, 3600000)
    m, ms = divmod(ms, 60000)
    s, ms = divmod(ms, 1000)
    return f"{h:02d}:{m:02d}:{s:02d},{ms:03d}"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--words", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    heard = json.load(open(args.words))["words"]
    # Merge spoken compounds back into one token for comparison:
    # "stock pilot(s)/piler" -> stockpilot, "on chain" -> onchain.
    heard_norm = [norm(w["text"]) for w in heard]
    merged, i = [], 0
    while i < len(heard_norm):
        if heard_norm[i] == "stock" and i + 1 < len(heard_norm) \
                and heard_norm[i + 1] in ("pilot", "pilots", "piler"):
            merged.append(("stockpilot", heard[i], heard[i + 1]))
            i += 2
        elif heard_norm[i] == "on" and i + 1 < len(heard_norm) \
                and heard_norm[i + 1] == "chain":
            merged.append(("onchain", heard[i], heard[i + 1]))
            i += 2
        else:
            merged.append((heard_norm[i], heard[i], heard[i]))
            i += 1

    # Sequential alignment: walk the heard tokens, consuming each script
    # sentence's words in order. A script word Whisper mis-heard (or merged
    # into a neighbour, e.g. "Base Sepolia" -> "BASAPOLIA") is SKIPPED for
    # timing — the cue is anchored on its first/last matched words, and the
    # subtitle text always shows the script's spelling. At most 3 skips per
    # sentence; beyond that the sentence is dropped and the walk resyncs
    # from the last matched token so one bad sentence cannot cascade.
    pos = 0
    cues, problems = [], []
    script_all, heard_all = [], []
    for s in SENTENCES:
        sw = sent_words(s)
        script_all.extend(sw)
        start = end = None
        skips = []
        for want in sw:
            found = None
            for j in range(pos, min(pos + 6, len(merged))):
                if merged[j][0] == want:
                    found = j
                    break
            if found is None:
                skips.append(want)
                if len(skips) > 3:
                    break
                continue
            if start is None:
                start = merged[found][1]["start"]
            end = merged[found][2]["end"]
            pos = found + 1
        if len(skips) > 3 or start is None:
            problems.append(f"sentence {len(cues)+1}: dropped "
                            f"(skipped {skips}; heard: "
                            f"{[m[0] for m in merged[pos:pos+6]]})")
            continue
        if skips:
            problems.append(f"sentence {len(cues)+1}: timing skipped "
                            f"{skips} (Whisper mis-heard; subtitle keeps "
                            f"script spelling)")
        start = max(0.0, start - 0.05)
        end = end + 0.15
        if end - start < 0.8:
            end = start + 0.8
        cues.append((start, end, s))
    heard_all = [m[0] for m in merged]

    # Word-by-word match report (sequence comparison).
    import difflib
    sm = difflib.SequenceMatcher(a=script_all, b=heard_all, autojunk=False)
    ratio = sm.ratio()
    print(f"script words: {len(script_all)}, heard words: {len(heard_all)}")
    print(f"sequence match ratio: {ratio:.3f}")
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag != "equal":
            print(f"  {tag}: script {script_all[i1:i2]} vs heard {heard_all[j1:j2]}")
    for p in problems:
        print("  ALIGN PROBLEM:", p)
    print(f"cues built: {len(cues)}/{len(SENTENCES)}")

    with open(args.out, "w") as f:
        for n, (st, en, txt) in enumerate(cues, 1):
            f.write(f"{n}\n{srt_ts(st)} --> {srt_ts(en)}\n{txt}\n\n")
    print("wrote", args.out)


if __name__ == "__main__":
    main()
