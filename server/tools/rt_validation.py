"""Yavaş çekim doğrulamasının hesabı (tasarım belgesi Bölüm 16.4).

Videodan her deneme için iki kare okunur: dairenin ilk göründüğü kare ve
parmağın ekrana ilk değdiği kare. Uygulamanın ölçtüğü tepki süresiyle
videodaki süre karşılaştırılır.

CSV sütunları: ``trial,app_rt_ms,onset_frame,touch_frame``. Zaman aşımı
satırları (``app_rt_ms`` boş) ve boş satırlar atlanır.

Kullanım (``server/`` klasöründen)::

    python -m tools.rt_validation iphone.csv --fps 240

Sapma = uygulamanın süresi − videodaki süre. Pozitif sapma, uygulamanın
süreyi uzun ölçtüğü anlamına gelir.
"""

from __future__ import annotations

import argparse
import csv
import statistics
from pathlib import Path


def _filled(v: object) -> bool:
    return v is not None and str(v).strip() != ""


def report(rows: list[dict], fps: float) -> dict:
    diffs = [
        float(r["app_rt_ms"]) - (float(r["touch_frame"]) - float(r["onset_frame"])) * 1000 / fps
        for r in rows
        if _filled(r.get("app_rt_ms")) and _filled(r.get("touch_frame")) and _filled(r.get("onset_frame"))
    ]
    if len(diffs) < 2:
        raise ValueError("En az iki ölçülmüş deneme gerekir")
    return {
        "n": len(diffs),
        "mean_diff_ms": statistics.mean(diffs),
        "sd_diff_ms": statistics.stdev(diffs),
        "min_diff_ms": min(diffs),
        "max_diff_ms": max(diffs),
    }


def read_csv(path: Path) -> list[dict]:
    with path.open(encoding="utf-8", newline="") as f:
        return [r for r in csv.DictReader(f) if any(_filled(v) for v in r.values())]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Yavaş çekim doğrulaması hesabı")
    parser.add_argument("csv", type=Path)
    parser.add_argument("--fps", type=float, required=True, help="Videonun kare hızı (ör. 240)")
    args = parser.parse_args(argv)
    r = report(read_csv(args.csv), args.fps)
    print(f"n={r['n']}")
    print(f"ortalama sapma: {r['mean_diff_ms']:+.1f} ms")
    print(f"sapmanın standart sapması: {r['sd_diff_ms']:.1f} ms")
    print(f"en küçük / en büyük: {r['min_diff_ms']:+.1f} / {r['max_diff_ms']:+.1f} ms")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
