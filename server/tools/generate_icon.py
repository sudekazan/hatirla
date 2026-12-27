"""Uygulama simgesini üretir: koyu mavi zeminde 3×3 beyaz kare, birinde sarı daire.

Nesne–konum görevini anlatır; yazı içermez. iOS ve Android'in istediği bütün boyutlar aynı
çizimden çıkar.

Kullanım (``server/`` klasöründen)::

    python -m tools.generate_icon --mobile ../mobile
"""

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

BACKGROUND = (0x1F, 0x5F, 0x8B)
CELL = (0xFF, 0xFF, 0xFF)
DOT = (0xF2, 0xB1, 0x34)

GRID = 3
DOT_CELL = (1, 2)  # satır, sütun
GAP = 0.16  # kare aralığı / kare kenarı
CORNER = 0.16  # köşe yuvarlaklığı / kare kenarı
DOT_SIZE = 0.72  # daire çapı / kare kenarı
OVERSAMPLE = 8

IOS_ICONS = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
ANDROID_RES = "android/app/src/main/res"
DENSITIES = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}


def _figure(size: int, width: float, background: tuple[int, ...]) -> Image.Image:
    """Ortalanmış ızgara; [width], ızgaranın görüntüye oranıdır."""
    big = size * OVERSAMPLE
    image = Image.new("RGBA", (big, big), background)
    draw = ImageDraw.Draw(image)
    cell = big * width / (GRID + (GRID - 1) * GAP)
    start = big * (1 - width) / 2
    for row in range(GRID):
        for column in range(GRID):
            left, top = (start + i * cell * (1 + GAP) for i in (column, row))
            draw.rounded_rectangle((left, top, left + cell, top + cell), CORNER * cell, fill=CELL)
            if (row, column) == DOT_CELL:
                margin = cell * (1 - DOT_SIZE) / 2
                draw.ellipse((left + margin, top + margin, left + cell - margin, top + cell - margin), fill=DOT)
    return image.resize((size, size), Image.Resampling.BOX)


def draw(size: int) -> Image.Image:
    """Tam simge (iOS ve eski Android); saydamlık yok."""
    return _figure(size, 0.64, BACKGROUND).convert("RGB")


def draw_foreground(size: int) -> Image.Image:
    """Android uyarlanır simgesinin ön katmanı: 108 dp'nin ortasındaki 66 dp'lik daireye sığar."""
    return _figure(size, 0.42, (*CELL, 0))


def write_icons(mobile: Path) -> list[Path]:
    """Bütün dosyaları yazar, yazılanların yolunu döner."""
    contents = json.loads((Path(__file__).resolve().parents[2] / "mobile" / IOS_ICONS / "Contents.json").read_text())
    images = {}
    for entry in contents["images"]:
        side = round(float(entry["size"].split("x")[0]) * int(entry["scale"][0]))
        images[f"{IOS_ICONS}/{entry['filename']}"] = draw(side)
    for density, scale in DENSITIES.items():
        folder = f"{ANDROID_RES}/mipmap-{density}"
        images[f"{folder}/ic_launcher.png"] = draw(round(48 * scale))
        images[f"{folder}/ic_launcher_foreground.png"] = draw_foreground(round(108 * scale))
    written = []
    for name, image in images.items():
        path = mobile / name
        path.parent.mkdir(parents=True, exist_ok=True)
        image.save(path, optimize=True)
        written.append(path)
    return written


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--mobile", type=Path, required=True, help="mobile/ klasörünün yolu")
    print(f"{len(write_icons(parser.parse_args().mobile))} simge dosyası yazıldı.")


if __name__ == "__main__":
    main()
