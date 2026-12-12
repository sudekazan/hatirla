"""Panel oturumu: CSRF, giriş yapmış kullanıcı ve yönetici kontrolü."""

import hmac
import secrets
import time
from pathlib import Path

from fastapi import Depends, HTTPException, Request
from fastapi.templating import Jinja2Templates
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import User

templates = Jinja2Templates(directory=Path(__file__).parent / "templates")

ROLE_LABELS = {"admin": "Yönetici", "clinician": "Araştırmacı"}


def _now() -> float:
    return time.time()


class LoginRequired(Exception):
    """Oturum yok ya da geçersiz; giriş sayfasına yönlendirilir."""


def csrf_token(request: Request) -> str:
    token = request.session.get("csrf")
    if not token:
        token = secrets.token_urlsafe(32)
        request.session["csrf"] = token
    return token


def check_csrf(request: Request, token: str) -> None:
    expected = request.session.get("csrf")
    if not expected or not token or not hmac.compare_digest(expected, token):
        raise HTTPException(status_code=403, detail="Geçersiz form belirteci.")


def start_session(request: Request, user: User) -> None:
    request.session.clear()
    request.session["user_id"] = user.id
    request.session["login_at"] = _now()
    request.session["csrf"] = secrets.token_urlsafe(32)


def current_user(request: Request, db: Session = Depends(get_db)) -> User:
    """Oturumdaki etkin kullanıcı. Oturum 8 saati (ayar) geçtiyse yeniden giriş istenir."""
    user_id = request.session.get("user_id")
    login_at = request.session.get("login_at")
    max_age = request.app.state.settings.session_max_age_seconds
    if user_id is None or login_at is None or _now() - login_at > max_age:
        request.session.clear()
        raise LoginRequired
    user = db.get(User, user_id)
    if user is None or not user.is_active:
        request.session.clear()
        raise LoginRequired
    return user


def require_admin(user: User = Depends(current_user)) -> User:
    if user.role != "admin":
        raise HTTPException(status_code=403, detail="Bu sayfa yalnızca yöneticiler içindir.")
    return user
