"""Panel: katılımcı sayfaları."""

import re
import secrets
from datetime import UTC, datetime, time

from fastapi import APIRouter, Depends, Form, HTTPException, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import Participant, User
from app.models.choices import GROUPS, SEXES
from app.panel.auth import check_csrf, current_user
from app.panel.common import device_local_time, flash, render
from app.panel.qr import qr_svg
from app.security import normalize_code
from app.services.participants import (
    FormAlreadySubmitted,
    active_device,
    create_participant,
    delete_participant,
    get_visible,
    progress_of,
    reset_pin,
    revoke_device,
    trial_counts,
    update_settings,
    visible_participants,
    withdraw,
)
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
                form_id=form_id,
            )
        except FormAlreadySubmitted:
            flash(request, "Bu form zaten gönderildi.")
            return RedirectResponse("/panel/", status_code=303)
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


# --- Katılımcı sayfası ---

NOT_FOUND = "Katılımcı bulunamadı."
WITHDRAWN_BLOCKED = "Geri çekilen katılımcıda bu işlem yapılamaz."
_HHMM = re.compile(r"^([01]\d|2[0-3]):([0-5]\d)$")


def _visible_or_404(db: Session, user: User, code: str) -> Participant:
    participant = get_visible(db, user, code)
    if participant is None:
        raise HTTPException(status_code=404, detail=NOT_FOUND)
    return participant


def _page(
    request: Request,
    user: User,
    db: Session,
    p: Participant,
    *,
    errors: dict | None = None,
    values: dict | None = None,
    status: int = 200,
):
    sessions = sorted(p.sessions, key=lambda s: s.session_index)
    counts = trial_counts(db, p)
    rows = [
        (s, device_local_time(s.started_at, s.tz_offset_minutes), counts.get(s.id, 0))
        for s in sessions
    ]
    return render(
        request,
        user,
        "katilimci.html",
        {
            "p": p,
            "device": active_device(db, p),
            "session_rows": rows,
            "trial_total": sum(counts.values()),
            "errors": errors or {},
            "values": values or {},
        },
        status=status,
    )


def _to_page(p: Participant) -> RedirectResponse:
    return RedirectResponse(f"/panel/katilimci/{p.code}", status_code=303)


@router.get("/katilimci/{code}", response_class=HTMLResponse)
def participant_page(
    request: Request, code: str, user: User = Depends(current_user), db: Session = Depends(get_db)
):
    return _page(request, user, db, _visible_or_404(db, user, code))


@router.post("/katilimci/{code}/ayarlar", response_class=HTMLResponse)
def participant_settings(
    request: Request,
    code: str,
    token: str = Form("", alias="csrf_token"),
    daily_time: str = Form(""),
    group: str = Form("bilinmiyor"),
    moca: str = Form(""),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    p = _visible_or_404(db, user, code)
    values = {"daily_time": daily_time, "group": group, "moca": moca}
    if p.status == "withdrawn":
        return _page(request, user, db, p, errors={"genel": WITHDRAWN_BLOCKED}, status=400)
    errors: dict[str, str] = {}
    new_time = None
    if daily_time.strip():
        m = _HHMM.match(daily_time.strip())
        if m is None:
            errors["daily_time"] = "Saat SS:DD biçiminde olmalı."
        else:
            new_time = time(int(m.group(1)), int(m.group(2)))
    moca_v, err = _parse_int(moca, "MoCA puanı", required=False)
    if err:
        errors["moca"] = err
    if group not in GROUPS:
        errors["group"] = "Grup seçin."
    if not errors:
        try:
            update_settings(db, p, by=user, daily_time=new_time, group=group, moca_total=moca_v)
        except ValueError as exc:
            db.rollback()
            errors["moca"] = str(exc)
    if errors:
        db.refresh(p)
        return _page(request, user, db, p, errors=errors, values=values, status=400)
    flash(request, "Ayarlar kaydedildi.")
    return _to_page(p)


@router.post("/katilimci/{code}/cihaz-iptal")
def participant_revoke_device(
    request: Request,
    code: str,
    token: str = Form("", alias="csrf_token"),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    p = _visible_or_404(db, user, code)
    if revoke_device(db, p, by=user, now=datetime.now(UTC)):
        flash(request, "Cihaz iptal edildi. Telefon bu kodla yeniden kurulabilir.")
    else:
        flash(request, "Etkin cihaz yok.")
    return _to_page(p)


@router.post("/katilimci/{code}/geri-cek", response_class=HTMLResponse)
def participant_withdraw(
    request: Request,
    code: str,
    token: str = Form("", alias="csrf_token"),
    onay: str = Form(""),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    p = _visible_or_404(db, user, code)
    if p.status == "withdrawn":
        return _page(request, user, db, p, errors={"genel": WITHDRAWN_BLOCKED}, status=400)
    if onay != "1":
        return _page(
            request, user, db, p, errors={"geri_cek": "Geri çekmek için kutuyu işaretleyip onaylayın."}, status=400
        )
    withdraw(db, p, by=user)
    flash(request, "Katılımcı geri çekildi.")
    return _to_page(p)


@router.post("/katilimci/{code}/pin", response_class=HTMLResponse)
def participant_new_pin(
    request: Request,
    code: str,
    token: str = Form("", alias="csrf_token"),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    p = _visible_or_404(db, user, code)
    pin = reset_pin(db, p, by=user)
    return no_store(render(request, user, "pin.html", {"participant": p, "pin": pin}))


@router.post("/katilimci/{code}/sil", response_class=HTMLResponse)
def participant_delete(
    request: Request,
    code: str,
    token: str = Form("", alias="csrf_token"),
    onay_kodu: str = Form(""),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    p = _visible_or_404(db, user, code)
    if user.role != "admin":
        raise HTTPException(status_code=403, detail="Bu sayfa yalnızca yöneticiler içindir.")
    if normalize_code(onay_kodu) != p.code:
        return _page(request, user, db, p, errors={"sil": "Kod eşleşmedi; hiçbir şey silinmedi."}, status=400)
    deleted = delete_participant(db, p, by=user)
    flash(request, f"{deleted} kalıcı olarak silindi.")
    return RedirectResponse("/panel/", status_code=303)
