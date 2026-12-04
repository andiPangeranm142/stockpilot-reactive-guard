"""Re-roll s6 AGAIN with rephrased line 2 (voice clone, Chatterbox).

Why: two takes both fail on "Loop two re-read the same NAV" — take 1
heard as "Loop 2, read the same nav" (the "re-" swallowed), take 2 worse:
"Look to read the same nav" + "The God kept" (guard mis-heard). The
"two re-read" cluster is what the clone cannot say. Rephrase keeps the
meaning with easy words: "read … again" carries the repeat, and the next
sentence ("The guard kept the original timestamp") still does the
explaining. Temperature 0.6, peak-normalised to 0.95. Run with proxy vars
unset:
  env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY \
      -u no_proxy -u NO_PROXY ~/workspace/.venv-xtts/bin/python video/reroll_s6b.py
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
    "~/workspace/stockpilot-reactive-guard/video/narration/s6.wav")
SR = 24000

TEXT = ("And this is the detail that matters. "
        "Loop two read the same NAV again, with a newer timestamp. "
        "The guard kept the original timestamp. "
        "Reading an old price twice does not buy another week.")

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
print(f"[s6-rephrase] {OUT} dur={len(arr)/SR:.2f}s peak={float(np.max(np.abs(arr))):.3f} "
      f"rms={rms:.4f} ({20*np.log10(rms):.1f} dBFS)", flush=True)
