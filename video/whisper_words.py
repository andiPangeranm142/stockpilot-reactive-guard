"""Word-timestamp transcription with faster-whisper (direct run, for
subtitle timing and the s7 split point). The authoritative verification
still uses /opt/muse/assets/audio/transcribe_chunks.py on the master.

Usage:
  env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY \
      -u no_proxy -u NO_PROXY ~/workspace/.venv-whisper/bin/python \
      video/whisper_words.py --input <audio> --model <model-dir> --out <words.json>
"""
import argparse
import json
import os
import subprocess

import numpy as np

for _k in ("http_proxy", "https_proxy", "HTTP_PROXY", "HTTPS_PROXY",
           "no_proxy", "NO_PROXY"):
    os.environ.pop(_k, None)

from faster_whisper import WhisperModel


def decode_pcm(path):
    """Decode to 16kHz mono float32 via ffmpeg (avoids the PyAV path)."""
    cmd = ["/usr/bin/ffmpeg", "-nostdin", "-v", "error", "-i", path,
           "-vn", "-ac", "1", "-ar", "16000", "-f", "s16le", "pipe:1"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", required=True)
    ap.add_argument("--model", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--language", default="en")
    args = ap.parse_args()

    model = WhisperModel(args.model, device="cpu", compute_type="int8",
                         cpu_threads=4, num_workers=1, local_files_only=True)
    audio = decode_pcm(args.input)
    segments, info = model.transcribe(
        audio, language=args.language, beam_size=5, vad_filter=True,
        word_timestamps=True)
    words = []
    for seg in segments:
        for w in (seg.words or []):
            if w.word.strip():
                words.append({"start": round(w.start, 3),
                              "end": round(w.end, 3), "text": w.word})
    with open(args.out, "w") as f:
        json.dump({"language": info.language, "words": words}, f, indent=1)
    print(f"wrote {args.out}: {len(words)} words, "
          f"{words[0]['start']:.2f}s–{words[-1]['end']:.2f}s" if words else "no words")


if __name__ == "__main__":
    main()
