"""Uygulama sürümlerinin okunması."""

import re

_VERSION_RE = re.compile(r"(\d+)\.(\d+)\.(\d+)(?:\+[0-9A-Za-z.-]+)?")


def parse_version(v: str) -> tuple[int, int, int]:
    """'MAJOR.MINOR.PATCH' (isteğe bağlı '+derleme' eki) → sayı üçlüsü; okunamazsa ValueError."""
    m = _VERSION_RE.fullmatch(v.strip())
    if m is None:
        raise ValueError(f"Okunamayan sürüm: {v!r} (beklenen biçim: 1.2.3)")
    return int(m[1]), int(m[2]), int(m[3])
