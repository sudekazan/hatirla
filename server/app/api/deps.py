"""API için ortak bağımlılıklar: hata biçimi, sürüm kontrolü, cihaz yetkilendirmesi."""

import re
from datetime import UTC, datetime

from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import Device
from app.security import hash_token

_VERSION_RE = re.compile(r"(\d+)\.(\d+)\.(\d+)(?:\+[0-9A-Za-z.-]+)?")

_bearer = HTTPBearer(auto_error=False, description="Kayıtta verilen cihaz anahtarı")


def api_error(status: int, code: str) -> HTTPException:
    headers = {"WWW-Authenticate": "Bearer"} if status == 401 else None
    return HTTPException(status_code=status, detail={"code": code}, headers=headers)


def parse_version(v: str) -> tuple[int, int, int]:
    """'MAJOR.MINOR.PATCH' (isteğe bağlı '+derleme' eki) → sayı üçlüsü."""
    m = _VERSION_RE.fullmatch(v.strip())
    if m is None:
        raise ValueError(f"Okunamayan sürüm: {v!r}")
    return int(m[1]), int(m[2]), int(m[3])


def require_app_version(request: Request) -> None:
    """X-App-Version yoksa, okunamıyorsa ya da en düşük sürümden eskiyse 426."""
    minimum = parse_version(request.app.state.settings.min_app_version)
    try:
        version = parse_version(request.headers.get("X-App-Version", ""))
    except ValueError:
        raise api_error(426, "update_required") from None
    if version < minimum:
        raise api_error(426, "update_required")


def current_device(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
    db: Session = Depends(get_db),
) -> Device:
    """Bearer anahtarının cihazını döner ve last_seen_at'i günceller."""
    if credentials is None or not credentials.credentials:
        raise api_error(401, "invalid_token")
    device = db.scalar(
        select(Device).where(Device.token_hash == hash_token(credentials.credentials))
    )
    if device is None:
        raise api_error(401, "invalid_token")
    if device.revoked_at is not None:
        raise api_error(401, "device_revoked")
    device.last_seen_at = datetime.now(UTC)
    db.commit()
    return device
