"""Veritabanına yazılabilecek metin kontrolü."""


def is_clean_text(s: str) -> bool:
    """NUL karakteri yoksa ve UTF-8'e çevrilebiliyorsa True.

    PostgreSQL metin ve JSONB alanları NUL karakterini, UTF-8 ise yalnız vekil
    karakterleri (ör. '\\ud800') kabul etmez; bunlar 500 yerine 422 almalıdır.
    """
    if "\x00" in s:
        return False
    try:
        s.encode("utf-8")
    except UnicodeEncodeError:
        return False
    return True
