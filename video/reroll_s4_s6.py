"""Re-roll s4 + s6 ONLY (voice clone, Chatterbox).

Why: in every transcription (small + base, isolated + master) the clone's
"live" in s4 is heard as "line"/"lying", and "re-read" in s6 is heard as
"read"/"reads". Same text, temperature 0.6, peak-normalised to 0.95 so the
int16 write cannot clip. Run with proxy vars unset:
  env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY \
      -u no_proxy -u NO_PROXY ~/workspace/.venv-xtts/bin/python video/reroll_s4_s6.py
"""
import os

for _k in ("http_proxy", "https_proxy", "HTTP_PROXY", "HTTPS_PROXY",
           "no_proxy", "NO_PROXY"):
    os.environ.pop(_k, None)

import numpy as np
import soundfile as sf
import torch
from chatterbox.tts import ChatterboxTTS

SAMPLE = os.path.expanduser(
    "~/workspace/user/voice-sample-andi-pangeran-maulana.ogg")
NARR = os.path.expanduser(
    "~/workspace/stockpilot-reactive-guard/video/narration")
SR = 24000

SEGMENTS = [
    ("s4", "Here it is live. Three contracts. "
           "A registry on Base Sepolia, a guard on Lasna, "
           "and an executor back on Base Sepolia."),
    ("s6", "And this is the detail that matters. "
           "Loop two re-read the same NAV with a newer timestamp. "
           "The guard kept the original timestamp. "
           "Reading an old price twice does not buy another week."),
]


def main():
    print("Loading ChatterboxTTS (cpu) ...", flush=True)
    model = ChatterboxTTS.from_pretrained(device="cpu")
    print("Model loaded.", flush=True)
    for name, text in SEGMENTS:
        print(f"[{name}] generating ...", flush=True)
        wav = model.generate(text, audio_prompt_path=SAMPLE, temperature=0.6)
        arr = wav.squeeze(0).detach().cpu().numpy().astype(np.float32).reshape(-1)
        peak = float(np.max(np.abs(arr)))
        if peak > 0.95:
            arr = arr * (0.95 / peak)
            print(f"[{name}] normalised peak {peak:.3f} -> 0.95", flush=True)
        path = os.path.join(NARR, f"{name}.wav")
        sf.write(path, arr, SR)
        rms = float(np.sqrt(np.mean(arr.astype(np.float64) ** 2)))
        print(f"[{name}] {path} dur={len(arr)/SR:.2f}s "
              f"peak={float(np.max(np.abs(arr))):.3f} rms={rms:.4f} "
              f"({20*np.log10(rms):.1f} dBFS)", flush=True)


if __name__ == "__main__":
    main()
