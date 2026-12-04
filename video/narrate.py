"""Narration for the StockPilot Reactive Guard demo video (voice clone).

Uses Chatterbox 0.1.7 in ~/workspace/.venv-xtts with the user's own voice
sample. One WAV per script segment, saved with soundfile (never
torchaudio.save). Run with proxy vars unset:
  env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY \
      -u no_proxy -u NO_PROXY ~/workspace/.venv-xtts/bin/python video/narrate.py
"""
import os

# Unset proxies BEFORE importing anything that touches httpx/huggingface_hub.
for _k in ("http_proxy", "https_proxy", "HTTP_PROXY", "HTTPS_PROXY",
           "no_proxy", "NO_PROXY"):
    os.environ.pop(_k, None)

import numpy as np
import soundfile as sf
import torch
from chatterbox.tts import ChatterboxTTS

SAMPLE = os.path.expanduser(
    "~/workspace/user/voice-sample-andi-pangeran-maulana.ogg")
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "narration")
SR = 24000

# Locked narration lines from VIDEO_SCRIPT.md — verbatim.
SEGMENTS = [
    ("s1", "StockPilot scores stocks by their net asset value. "
           "One rule matters most. A NAV older than seven days does not qualify."),
    ("s2", "But the rule lives only in the Python agent. "
           "Between daily runs, a stale NAV can sit there. "
           "Nothing stops the next run from using it."),
    ("s3", "So we moved the rule on-chain. "
           "A Reactive contract remembers when each NAV was verified, "
           "next to its target weight. "
           "If the NAV passes seven days, it pauses any increase in that holding. "
           "A fresh NAV lets it qualify again. "
           "The agent can be offline. The rule keeps working."),
    ("s4", "Here it is live. Three contracts. "
           "A registry on Base Sepolia, a guard on Lasna, "
           "and an executor back on Base Sepolia."),
    ("s5", "Loop three is the proof. "
           "We published a NAV eight days old. "
           "The guard saw it, and the executor paused the holding in two seconds."),
    ("s6", "And this is the detail that matters. "
           "Loop two re-read the same NAV with a newer timestamp. "
           "The guard kept the original timestamp. "
           "Reading an old price twice does not buy another week."),
    ("s7", "Fresh NAV, and it recovers. A second holding works too. "
           "Five loops, all verified, all on-chain. "
           "The code, the dashboard, and every transaction are linked below."),
]


def rms_dbfs(x):
    rms = float(np.sqrt(np.mean(x.astype(np.float64) ** 2)))
    peak = float(np.max(np.abs(x)))
    db = 20 * np.log10(rms) if rms > 0 else -99.0
    return rms, peak, db


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    print("Loading ChatterboxTTS (cpu) ...", flush=True)
    model = ChatterboxTTS.from_pretrained(device="cpu")
    print("Model loaded.", flush=True)
    total = 0.0
    for name, text in SEGMENTS:
        print(f"[{name}] generating ...", flush=True)
        wav = model.generate(text, audio_prompt_path=SAMPLE,
                             temperature=0.7)
        if isinstance(wav, torch.Tensor):
            arr = wav.squeeze(0).detach().cpu().numpy().astype(np.float32)
        else:
            arr = np.asarray(wav, dtype=np.float32).reshape(-1)
        path = os.path.join(OUT_DIR, f"{name}.wav")
        sf.write(path, arr, SR)
        dur = len(arr) / SR
        total += dur
        rms, peak, db = rms_dbfs(arr)
        flag = ""
        if db < -30:
            flag = "  <-- TOO QUIET, regenerate"
        if peak >= 0.99:
            flag = "  <-- CLIPPED, regenerate"
        print(f"[{name}] {path} dur={dur:.2f}s peak={peak:.3f} "
              f"rms={rms:.4f} ({db:.1f} dBFS){flag}", flush=True)
    print(f"TOTAL narration: {total:.2f}s", flush=True)


if __name__ == "__main__":
    main()
