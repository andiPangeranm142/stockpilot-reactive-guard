#!/usr/bin/env python3
"""Merge loops/loop-*.json into docs/loops.json (sorted by loop number).

Usage: python3 script/gen-loops-json.py
Reads every loops/loop-N.json, sorts by the "loop" field, and writes the
array to docs/loops.json (the file the dashboard fetches). Refuses to
write an empty file — the dashboard shows its "no loops yet" state when
docs/loops.json is absent.
"""
import glob
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOOPS_DIR = os.path.join(ROOT, "loops")
OUT = os.path.join(ROOT, "docs", "loops.json")

records = []
for path in glob.glob(os.path.join(LOOPS_DIR, "loop-*.json")):
    with open(path) as f:
        records.append(json.load(f))

if not records:
    print("no loop records found — refusing to write an empty docs/loops.json")
    sys.exit(1)

records.sort(key=lambda r: r["loop"])
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w") as f:
    json.dump(records, f, indent=2)

print(f"wrote {OUT}: {len(records)} loop(s) — " +
      ", ".join(f"loop {r['loop']} ({r['holding']}, {r['endToEndSeconds']}s)" for r in records))
