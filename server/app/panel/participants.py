"""Panel: katılımcı sayfaları."""

import secrets

from fastapi import APIRouter, Depends, Form, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import User
from app.models.choices import GROUPS, SEXES
from app.panel.auth import check_csrf, current_user
from app.panel.common import flash, render
from app.panel.qr import qr_svg
from app.services.participants import create_participant, progress_of, visible_participants
from app.services.progress import panel_today

router = APIRouter()


@router.get("/", response_class=HTMLResponse)
def participant_list(
    request: Request, user: User = Depends(current_user), db: Session = Depends(get_db)
):
    today = panel_today()
    rows = [(p, progress_of(p, today)) for p in visible_participants(db, user)]
    return render(request, user, "katilimcilar.html", {"rows": rows})


# --- Yeni katılımcı ---

_NEW_FORM_KEY = "yeni_katilimci_formu"
_FIELD_OF_MESSAGE = {"Yaş": "age", "Eğitim yılı": "education_years", "MoCA": "moca", "Cinsiyet": "sex"}


def _new_form_page(request: Request, user: User, values: dict, errors: dict, status: int = 200):
    form_id = secrets.token_urlsafe(16)
    request.session[_NEW_FORM_KEY] = form_id
    return render(
        request,
        user,
        "katilimci_yeni.html",
        {"form_id": form_id, "values": values, "errors": errors},
        status=status,
    )


def _parse_int(raw: str, label: str, *, required: bool) -> tuple[int | None, str | None]:
    raw = raw.strip()
    if not raw:
        return None, (f"{label} girin." if required else None)
    if not raw.isascii() or not raw.isdigit():
        return None, f"{label} bir sayı olmalı."
    return int(raw), None


def no_store(response):
    response.headers["Cache-Control"] = "no-store"
    return response


@router.get("/katilimci/yeni", response_class=HTMLResponse)
def new_participant_form(request: Request, user: User = Depends(current_user)):
    return _new_form_page(request, user, {"group": "bilinmiyor"}, {})


@router.post("/katilimci/yeni", response_class=HTMLResponse)
def new_participant_submit(
    request: Request,
    token: str = Form("", alias="csrf_token"),
    form_id: str = Form(""),
    age: str = Form(""),
    sex: str = Form(""),
    education_years: str = Form(""),
    group: str = Form("bilinmiyor"),
    moca: str = Form(""),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    expected = request.session.get(_NEW_FORM_KEY)
    if not expected or not secrets.compare_digest(expected, form_id):
        flash(request, "Bu form zaten gönderildi.")
        return RedirectResponse("/panel/", status_code=303)

    values = {"age": age, "sex": sex, "education_years": education_years, "group": group, "moca": moca}
    errors: dict[str, str] = {}
    age_v, err = _parse_int(age, "Yaş", required=True)
    if err:
        errors["age"] = err
    edu_v, err = _parse_int(education_years, "Eğitim yılı", required=True)
    if err:
        errors["education_years"] = err
    moca_v, err = _parse_int(moca, "MoCA puanı", required=False)
    if err:
        errors["moca"] = err
    if sex not in SEXES:
        errors["sex"] = "Cinsiyet seçin."
    if group not in GROUPS:
        errors["group"] = "Grup seçin."

    if not errors:
        try:
            participant, pin = create_participant(
                db,
                created_by=user,
                age=age_v,
                sex=sex,
                education_years=edu_v,
                group=group,
                moca_total=moca_v,
                audit=True,
            )
        except ValueError as exc:
            db.rollback()
            message = str(exc)
            field = next((f for prefix, f in _FIELD_OF_MESSAGE.items() if message.startswith(prefix)), "age")
            errors[field] = message
    if errors:
        return _new_form_page(request, user, values, errors, status=400)

    request.session.pop(_NEW_FORM_KEY, None)
    response = render(
        request,
        user,
        "katilimci_olustu.html",
        {"participant": participant, "pin": pin, "qr": qr_svg(participant.code), "title": "Katılımcı oluşturuldu"},
    )
    return no_store(response)
