"""Re-roll s1 ONLY with 'Stock Pilot' spaced (clone slurs 'StockPilot scores').

Temperature 0.6. Peak-normalises to 0.95 before writing so the int16
write cannot clip. Run with proxy vars unset:
  env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY \
      -u no_proxy -u NO_PROXY ~/workspace/.venv-xtts/bin/python video/reroll_s1.py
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
OUT = os.path.expanduser(
    "~/workspace/stockpilot-reactive-guard/video/narration/s1.wav")
SR = 24000

TEXT = ("Stock Pilot scores stocks by their net asset value. "
        "One rule matters most. A NAV older than seven days does not qualify.")

print("Loading ChatterboxTTS (cpu) ...", flush=True)
model = ChatterboxTTS.from_pretrained(device="cpu")
print("Model loaded.", flush=True)
wav = model.generate(TEXT, audio_prompt_path=SAMPLE, temperature=0.6)
arr = wav.squeeze(0).detach().cpu().numpy().astype(np.float32).reshape(-1)
peak = float(np.max(np.abs(arr)))
print(f"raw peak={peak:.3f}", flush=True)
if peak > 0.95:
    arr = arr * (0.95 / peak)
    print(f"normalised to peak 0.95 (gain {0.95/peak:.3f})", flush=True)
sf.write(OUT, arr, SR)
rms = float(np.sqrt(np.mean(arr.astype(np.float64) ** 2)))
print(f"[s1-reroll] {OUT} dur={len(arr)/SR:.2f}s peak={float(np.max(np.abs(arr))):.3f} "
      f"rms={rms:.4f} ({20*np.log10(rms):.1f} dBFS)", flush=True)
