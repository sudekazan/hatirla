"""Katılımcı kodunun QR'ı. İçinde yalnızca kod yazar; telefondaki okuyucu bunu bekler."""

import segno


def qr_svg(code: str) -> str:
    return segno.make(code, error="m").svg_inline(scale=8, border=4)
