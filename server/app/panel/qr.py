"""Katılımcı kodunun QR'ı. İçinde yalnızca kod yazar; telefondaki okuyucu bunu bekler.

Normal QR üretilir (make_qr): segno.make kısa metinlerde Micro QR seçer ve telefondaki
okuyucu (yalnızca BarcodeFormat.qrCode) Micro QR'ı okumaz. SVG'de genişlik yerine viewBox
vardır; boyutu CSS belirler.
"""

import segno


def qr_svg(code: str) -> str:
    return segno.make_qr(code, error="m").svg_inline(scale=8, border=4, omitsize=True)
