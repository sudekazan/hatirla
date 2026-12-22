"""Mobil uygulamanın sesli yönergelerini üretir.

Metinler ``mobile/assets/audio/metinler.tr.txt`` dosyasındadır (her satır ``<id>\\t<metin>``,
``#`` ile başlayan satırlar açıklamadır). Çıktı ``mobile/assets/audio/<id>.wav`` olur.

Kullanım (``server/`` klasöründen)::

    python -m tools.generate_audio --placeholder
    python -m tools.generate_audio --piper-model ~/piper/tr_TR-xxx.onnx [--only home_start ...]

Gerçek sesler Piper ile (https://github.com/rhasspy/piper) araştırmacının bilgisayarında
üretilir; kullanılan ses modelinin adı ve lisansı ``mobile/assets/audio/LISANS.md``'ye yazılır.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import wave
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
AUDIO_DIR = REPO / "mobile" / "assets" / "audio"
TEXTS = AUDIO_DIR / "metinler.tr.txt"

SAMPLE_RATE = 22050
SAMPLE_WIDTH = 2  # 16 bit
CHANNELS = 1


def read_texts(path: Path) -> dict[str, str]:
    """Metin dosyasını okur. Tekrarlı kimlik ya da boş metin ``ValueError`` verir."""
    texts: dict[str, str] = {}
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        if not line.strip() or line.startswith("#"):
            continue
        cue_id, sep, text = line.partition("\t")
        cue_id, text = cue_id.strip(), text.strip()
        if not sep or not cue_id:
            raise ValueError(f"{path}:{n}: satır '<id>\\t<metin>' biçiminde değil")
        if not text:
            raise ValueError(f"{path}:{n}: '{cue_id}' için metin boş")
        if cue_id in texts:
            raise ValueError(f"{path}:{n}: '{cue_id}' iki kez yazılmış")
        texts[cue_id] = text
    return texts


def write_placeholder(path: Path, seconds: float = 0.4) -> None:
    """Sessiz bir WAV dosyası yazar (mono, 22050 Hz, 16 bit)."""
    frames = int(SAMPLE_RATE * seconds)
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(CHANNELS)
        w.setsampwidth(SAMPLE_WIDTH)
        w.setframerate(SAMPLE_RATE)
        w.writeframes(b"\x00\x00" * frames)


def synthesize_piper(text: str, out: Path, model: Path) -> None:
    """Metni Piper ile WAV'a çevirir (metin standart girdiden verilir)."""
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["piper", "--model", str(model), "--output_file", str(out)],
        input=text.encode("utf-8"),
        check=True,
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--placeholder", action="store_true", help="Sessiz yer tutucular yaz")
    mode.add_argument("--piper-model", type=Path, help="Piper ses modeli (.onnx)")
    parser.add_argument("--only", nargs="+", metavar="ID", help="Yalnızca bu kimlikler")
    args = parser.parse_args(argv)

    texts = read_texts(TEXTS)
    ids = args.only or list(texts)
    unknown = [i for i in ids if i not in texts]
    if unknown:
        parser.error(f"Bilinmeyen kimlik: {', '.join(unknown)}")
    for cue_id in ids:
        out = AUDIO_DIR / f"{cue_id}.wav"
        if args.placeholder:
            write_placeholder(out)
        else:
            synthesize_piper(texts[cue_id], out, args.piper_model)
        print(out.relative_to(REPO))
    return 0


if __name__ == "__main__":
    sys.exit(main())
