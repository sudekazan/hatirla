"""Oturum 0 alıştırmalarının geri bildirim tonlarını üretir.

Konuşma değil, kısa sentez tonlardır (Adım 3b tasarım notu):

- ``tone_correct``: 660 Hz 120 ms, ardından 880 Hz 120 ms
- ``tone_wrong``: 220 Hz 300 ms

44,1 kHz, 16 bit, tek kanal; her parçanın başında ve sonunda 10 ms yumuşatma.

Kullanım (``server/`` klasöründen)::

    python -m tools.generate_tones --out ../mobile/assets/audio
"""

from __future__ import annotations

import argparse
import math
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 44100
FADE_MS = 10
AMPLITUDE = 0.5 * 32767

# (frekans Hz, süre ms) parçaları
TONES: dict[str, list[tuple[float, int]]] = {
    "correct": [(660.0, 120), (880.0, 120)],
    "wrong": [(220.0, 300)],
}


def _segment(freq: float, ms: int) -> list[int]:
    n = SAMPLE_RATE * ms // 1000
    fade = SAMPLE_RATE * FADE_MS // 1000
    out = []
    for i in range(n):
        # Uçlarda tam sıfır: ilk ve son örnek 0 olur.
        env = min(1.0, i / fade, (n - 1 - i) / fade)
        out.append(round(AMPLITUDE * env * math.sin(2 * math.pi * freq * i / SAMPLE_RATE)))
    return out


def tone_samples(kind: str) -> list[int]:
    """``kind`` (``correct`` ya da ``wrong``) tonunun 16 bitlik örnekleri."""
    samples: list[int] = []
    for freq, ms in TONES[kind]:
        samples.extend(_segment(freq, ms))
    return samples


def write_tone(path: Path, kind: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    s = tone_samples(kind)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SAMPLE_RATE)
        w.writeframes(struct.pack(f"<{len(s)}h", *s))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, required=True, help="Çıktı klasörü")
    args = parser.parse_args(argv)
    for kind in TONES:
        write_tone(args.out / f"tone_{kind}.wav", kind)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
