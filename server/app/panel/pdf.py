"""HTML'den PDF. Dosya ve ağ erişimi kapalıdır; yalnızca sayfaya gömülü `data:` resimleri açılır."""

import threading
from pathlib import Path

from weasyprint import HTML
from weasyprint.urls import URLFetcher

_STATIC = Path(__file__).parent / "static"

# Bellek küçük sunucuda taşmasın diye aynı anda tek PDF üretilir.
_lock = threading.Lock()


def panel_css() -> str:
    """Panelin ve raporun stili; PDF hiçbir dosyayı kendisi açamadığı için sayfaya gömülür."""
    return "\n".join((_STATIC / name).read_text(encoding="utf-8") for name in ("panel.css", "rapor.css"))


def html_to_pdf(html: str) -> bytes:
    with _lock:
        return HTML(string=html, url_fetcher=URLFetcher(allowed_protocols=("data",))).write_pdf()
