"""Panel sayfaları için ortak yardımcılar: şablon gösterme, bildirim, etiketler, tarih biçimleri."""

import math
from datetime import UTC, date, datetime, timedelta

from fastapi import Request
from fastapi.responses import HTMLResponse

from app.models import User
from app.panel.auth import ROLE_LABELS, csrf_token, templates
from app.services.progress import PANEL_TZ

STATUS_LABELS = {
    "enrolled": "Kayıtlı",
    "active": "Devam ediyor",
    "completed": "Tamamlandı",
    "expired": "Süresi doldu",
    "withdrawn": "Geri çekildi",
}
GROUP_LABELS = {"saglikli": "Sağlıklı", "hbb": "HBB", "bilinmiyor": "Bilinmiyor"}
SEX_LABELS = {"K": "Kadın", "E": "Erkek"}
DEMO_LABEL = "Örnek (simüle) veri"

_FLASH_KEY = "bildirim"


def flash(request: Request, text: str) -> None:
    """Bir sonraki sayfada bir kez gösterilecek kısa bildirim. PIN ya da kişisel veri yazılmaz."""
    request.session[_FLASH_KEY] = text


def render(
    request: Request,
    user: User | None,
    template: str,
    context: dict | None = None,
    *,
    status: int = 200,
) -> HTMLResponse:
    ctx = {
        "user": user,
        "role_label": ROLE_LABELS[user.role] if user else None,
        "is_admin": bool(user and user.role == "admin"),
        "csrf": csrf_token(request),
        "bildirim": request.session.pop(_FLASH_KEY, None),
        "STATUS_LABELS": STATUS_LABELS,
        "GROUP_LABELS": GROUP_LABELS,
        "SEX_LABELS": SEX_LABELS,
        "DEMO_LABEL": DEMO_LABEL,
    }
    ctx.update(context or {})
    return templates.TemplateResponse(request, template, ctx, status_code=status)


def _tarih(value: date | datetime | None) -> str:
    if value is None:
        return "—"
    if isinstance(value, datetime):
        value = value.astimezone(PANEL_TZ).date()
    return value.strftime("%d.%m.%Y")


def _saat(value: datetime | None) -> str:
    """İstanbul saatiyle SS:DD."""
    return "—" if value is None else value.astimezone(PANEL_TZ).strftime("%H:%M")


def device_local_time(started_at: datetime, tz_offset_minutes: int) -> str:
    """Oturumun cihazdaki yerel başlama saati, SS:DD."""
    return (started_at.astimezone(UTC) + timedelta(minutes=tz_offset_minutes)).strftime("%H:%M")


def _oturum_adi(index: int) -> str:
    return "Kurulum" if index == 0 else str(index)


def format_number(value: float | None, digits: int = 0, signed: bool = False) -> str:
    """Ondalık virgüllü sayı; boş ya da sonlu olmayan değer "—"."""
    if value is None or not math.isfinite(value):
        return "—"
    rounded = round(value, digits)
    sign = "−" if rounded < 0 else ("+" if signed and rounded > 0 else "")
    return sign + f"{abs(rounded):.{digits}f}".replace(".", ",")


def format_percent(value: float | None) -> str:
    """0–1 arasındaki oranı tam yüzde olarak yazar."""
    return "—" if value is None or not math.isfinite(value) else f"%{format_number(100 * value)}"


templates.env.filters["tarih"] = _tarih
templates.env.filters["saat"] = _saat
templates.env.filters["oturum_adi"] = _oturum_adi
templates.env.filters["sayi"] = format_number
templates.env.filters["yuzde"] = format_percent
