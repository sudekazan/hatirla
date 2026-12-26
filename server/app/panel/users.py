"""Panel: kullanıcılar (yalnızca yönetici)."""

from fastapi import APIRouter, Depends, Form, HTTPException, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import User
from app.models.choices import ROLES
from app.panel.auth import ROLE_LABELS, check_csrf, require_admin
from app.panel.common import flash, render
from app.services.users import create_user, list_users, set_active

router = APIRouter()
USERS_URL = "/panel/kullanicilar"


def _users_page(request: Request, admin: User, db: Session, *, values=None, errors=None, status=200):
    return render(
        request,
        admin,
        "kullanicilar.html",
        {
            "users": list_users(db),
            "values": values or {"role": "clinician"},
            "errors": errors or {},
            "ROLE_LABELS": ROLE_LABELS,
        },
        status=status,
    )


@router.get("/kullanicilar", response_class=HTMLResponse)
def users_page(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    return _users_page(request, admin, db)


@router.post("/kullanicilar", response_class=HTMLResponse)
def users_create(
    request: Request,
    token: str = Form("", alias="csrf_token"),
    email: str = Form(""),
    role: str = Form("clinician"),
    password: str = Form(""),
    password2: str = Form(""),
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    values = {"email": email, "role": role if role in ROLES else "clinician"}
    if password != password2:
        return _users_page(request, admin, db, values=values, errors={"password2": "Parolalar eşleşmiyor."}, status=400)
    try:
        user = create_user(db, email=email, password=password, role=role, by=admin)
    except ValueError as exc:
        db.rollback()
        message = str(exc)
        field = "password" if message.startswith("Parola") else "role" if message.startswith("Geçersiz rol") else "email"
        return _users_page(request, admin, db, values=values, errors={field: message}, status=400)
    flash(request, f"Kullanıcı oluşturuldu: {user.email}")
    return RedirectResponse(USERS_URL, status_code=303)


@router.post("/kullanicilar/{user_id}/durum", response_class=HTMLResponse)
def users_set_active(
    request: Request,
    user_id: int,
    token: str = Form("", alias="csrf_token"),
    active: str = Form(""),
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    target = db.get(User, user_id)
    if target is None:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı.")
    try:
        set_active(db, target, by=admin, active=active == "1")
    except ValueError as exc:
        db.rollback()
        return _users_page(request, admin, db, errors={"genel": str(exc)}, status=400)
    flash(request, f"Hesap {'açıldı' if target.is_active else 'kapatıldı'}: {target.email}")
    return RedirectResponse(USERS_URL, status_code=303)
