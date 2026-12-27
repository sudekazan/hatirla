"""Uygulama simgesi: repodaki dosyalar betiğin çıktısı mı, mağaza kurallarına uyuyor mu?"""

import json
from pathlib import Path

import pytest
from PIL import Image, ImageChops

from tools import generate_icon as gi

MOBILE = Path(__file__).resolve().parents[2] / "mobile"
IOS = MOBILE / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
RES = MOBILE / "android/app/src/main/res"
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def test_ios_icons_have_the_listed_sizes_and_no_transparency():
    images = json.loads((IOS / "Contents.json").read_text())["images"]
    for image in images:
        side = round(float(image["size"].split("x")[0]) * int(image["scale"][0]))
        with Image.open(IOS / image["filename"]) as icon:
            assert icon.size == (side, side), image["filename"]
            assert icon.mode == "RGB", image["filename"]  # App Store saydam simge kabul etmez
    assert {i["filename"] for i in images} == {p.name for p in IOS.glob("*.png")}


def test_icon_colours():
    icon = gi.draw(1024)
    assert icon.getpixel((2, 2)) == icon.getpixel((1021, 1021)) == (0x1F, 0x5F, 0x8B)
    colours = {c for n, c in icon.getcolors(1 << 20) if n > 5000}
    assert colours == {(0x1F, 0x5F, 0x8B), (255, 255, 255), (0xF2, 0xB1, 0x34)}


@pytest.mark.parametrize("density", DENSITIES)
def test_android_sizes_and_safe_zone(density):
    scale = DENSITIES[density]
    with Image.open(RES / f"mipmap-{density}/ic_launcher.png") as icon:
        assert icon.size == (48 * scale, 48 * scale)
    with Image.open(RES / f"mipmap-{density}/ic_launcher_foreground.png") as layer:
        side = 108 * scale
        assert layer.size == (side, side)
        assert layer.mode == "RGBA"
        centre, radius = (side - 1) / 2, 33 * scale
        visible = [
            (x, y) for y in range(layer.height) for x in range(layer.width) if layer.getpixel((x, y))[3] > 0
        ]
    # Telefon simgeyi daire, kare ya da damla biçiminde keser; ortadaki 66 dp'lik daire hep görünür.
    assert visible
    assert max(((x - centre) ** 2 + (y - centre) ** 2) ** 0.5 for x, y in visible) <= radius


def test_adaptive_icon_uses_the_layers():
    xml = (RES / "mipmap-anydpi-v26/ic_launcher.xml").read_text()
    assert '<background android:drawable="@color/ic_launcher_background"' in xml
    assert '<foreground android:drawable="@mipmap/ic_launcher_foreground"' in xml
    assert "#1F5F8B" in (RES / "values/ic_launcher_background.xml").read_text()


def test_files_in_the_repository_are_the_script_output(tmp_path):
    written = gi.write_icons(tmp_path)
    assert len(written) == 15 + 10
    for path in written:
        with Image.open(path) as new, Image.open(MOBILE / path.relative_to(tmp_path)) as old:
            difference = ImageChops.difference(new.convert("RGBA"), old.convert("RGBA"))
            # Pillow sürümleri kenar yumuşatmayı bir iki ton farklı yapabilir.
            assert max(high for _, high in difference.getextrema()) <= 4, path.name
