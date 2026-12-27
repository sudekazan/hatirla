"""Hekim paneli: /panel."""

from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Form, HTTPException, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import User
from app.panel.auth import (
    check_csrf,
    csrf_token,
    start_session,
    templates,
)
from app.services.users import AccountLocked, authenticate

WRONG_CREDENTIALS = "E-posta veya parola hatalı."
ACCOUNT_LOCKED = "Hesap geçici olarak kilitlendi. Lütfen 15 dakika sonra tekrar deneyin."
STALE_FORM = "Sayfanın süresi doldu. Lütfen tekrar giriş yapın."
TOO_MANY_ATTEMPTS = "Çok fazla giriş denemesi yapıldı. Lütfen bir dakika sonra tekrar deneyin."

router = APIRouter(prefix="/panel", include_in_schema=False)


def _login_page(request: Request, *, email: str = "", error: str | None = None, status: int = 200):
    return templates.TemplateResponse(
        request,
        "giris.html",
        {"csrf": csrf_token(request), "email": email, "error": error},
        status_code=status,
    )


@router.get("/giris", response_class=HTMLResponse)
def login_form(request: Request):
    return _login_page(request)


@router.post("/giris", response_class=HTMLResponse)
def login_submit(
    request: Request,
    email: str = Form(""),
    password: str = Form(""),
    token: str = Form("", alias="csrf_token"),
    db: Session = Depends(get_db),
):
    client_ip = request.client.host if request.client else "bilinmiyor"
    if not request.app.state.login_limiter.hit(client_ip):
        return _login_page(request, email=email, error=TOO_MANY_ATTEMPTS, status=429)
    try:
        check_csrf(request, token)
    except HTTPException:
        return _login_page(request, email=email, error=STALE_FORM, status=403)
    try:
        user = authenticate(db, email, password, now=datetime.now(UTC))
    except AccountLocked:
        return _login_page(request, email=email, error=ACCOUNT_LOCKED, status=400)
    if user is None:
        return _login_page(request, email=email, error=WRONG_CREDENTIALS, status=400)
    start_session(request, user)
    return RedirectResponse("/panel/", status_code=303)


@router.post("/cikis")
def logout(request: Request, token: str = Form("", alias="csrf_token")):
    check_csrf(request, token)
    request.session.clear()
    return RedirectResponse("/panel/giris", status_code=303)


# Alt yönlendiriciler (bu dosyadaki `router`a bağlanır; önek /panel).
from app.panel import exports as _exports  # noqa: E402
from app.panel import participants as _participants  # noqa: E402
from app.panel import reports as _reports  # noqa: E402
from app.panel import users as _users  # noqa: E402

router.include_router(_exports.router)
router.include_router(_participants.router)
router.include_router(_reports.router)
router.include_router(_users.router)
