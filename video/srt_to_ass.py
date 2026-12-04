"""Convert video/subs.srt to video/subs.ass with explicit PlayRes.

Why: burning the SRT directly makes libass default to PlayRes 384x288 and
scale the 44pt font ~3.75x, so subtitles render ~110px tall and cover the
proof shots (and the closing card's links). With PlayRes 1920x1080 the
font renders at its true size. Style: DejaVu Sans 46, white with black
outline, bottom-centre, 70px margin.
"""
import re
import sys

SRT = sys.argv[1] if len(sys.argv) > 1 else "video/subs.srt"
ASS = sys.argv[2] if len(sys.argv) > 2 else "video/subs.ass"


def srt_ts_to_ass(ts):
    # 00:01:13,620 -> 0:01:13.62
    h, m, rest = ts.split(":")
    s, ms = rest.split(",")
    return f"{int(h)}:{m}:{s}.{ms[:2]}"


cues = []
blocks = open(SRT).read().strip().split("\n\n")
for block in blocks:
    lines = block.strip().splitlines()
    st, en = lines[1].split(" --> ")
    text = " ".join(lines[2:])
    cues.append((srt_ts_to_ass(st), srt_ts_to_ass(en), text))

header = """[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080
ScaledBorderAndShadow: yes

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,DejaVu Sans,46,&H00FFFFFF,&H000000FF,&H00000000,&H80000000,0,0,0,0,100,100,0,0,1,2,1,2,20,20,70,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""
with open(ASS, "w") as f:
    f.write(header)
    for st, en, text in cues:
        f.write(f"Dialogue: 0,{st},{en},Default,,0,0,0,,{text}\n")
print(f"wrote {ASS}: {len(cues)} cues")
