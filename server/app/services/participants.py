"""Katılımcılar ve cihazları."""

import uuid
from datetime import date, datetime, time

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, selectinload

from app.models import Device, Participant, StudySession, TaskRun, Trial, User
from app.models.choices import GROUPS, SEXES
from app.security import hash_pin, new_participant_code, new_pin, normalize_code
from app.services.audit import log_action
from app.text import is_clean_text
from app.services.progress import ParticipantProgress, SessionFact, compute_progress

MAX_CODE_ATTEMPTS = 5


class FormAlreadySubmitted(Exception):
    """Aynı "yeni katılımcı" formu ikinci kez gönderildi; yeni katılımcı oluşturulmadı."""


def _check_range(name: str, value: int | None, low: int, high: int) -> None:
    if value is not None and not low <= value <= high:
        raise ValueError(f"{name} {low} ile {high} arasında olmalı.")


def create_participant(
    db: Session,
    *,
    created_by: User,
    age: int,
    sex: str,
    education_years: int,
    group: str = "bilinmiyor",
    moca_total: int | None = None,
    audit: bool = False,
    form_id: str | None = None,
    is_demo: bool = False,
) -> tuple[Participant, str]:
    """Katılımcıyı oluşturur; katılımcıyı ve bir kez gösterilecek düz PIN'i döner.

    audit=True ise (panel) denetim kaydı aynı işlemde yazılır.
    """
    _check_range("Yaş", age, 18, 120)
    _check_range("Eğitim yılı", education_years, 0, 30)
    _check_range("MoCA puanı", moca_total, 0, 30)
    if sex not in SEXES:
        raise ValueError(f"Cinsiyet {' ya da '.join(SEXES)} olmalı.")
    if group not in GROUPS:
        raise ValueError(f"Geçersiz grup: {group}")

    pin = new_pin()
    pin_hash = hash_pin(pin)
    for _ in range(MAX_CODE_ATTEMPTS):
        participant = Participant(
            code=new_participant_code(),
            created_by_id=created_by.id,
            age=age,
            sex=sex,
            education_years=education_years,
            group=group,
            moca_total=moca_total,
            researcher_pin_hash=pin_hash,
            creation_form_id=form_id,
            is_demo=is_demo,
        )
        try:
            with db.begin_nested():
                db.add(participant)
        except IntegrityError as exc:
            if "uq_participants_creation_form_id" in str(exc.orig):
                db.rollback()
                raise FormAlreadySubmitted from exc
            if "uq_participants_code" not in str(exc.orig):
                raise
            continue
        if audit:
            log_action(db, user=created_by, action="create_participant", participant=participant)
        db.commit()
        return participant, pin
    raise RuntimeError("Benzersiz bir katılımcı kodu üretilemedi.")


def get_by_code(db: Session, raw_code: str) -> Participant | None:
    return db.scalar(select(Participant).where(Participant.code == normalize_code(raw_code)))


def active_device(db: Session, participant: Participant) -> Device | None:
    return db.scalar(
        select(Device).where(
            Device.participant_id == participant.id, Device.revoked_at.is_(None)
        )
    )


def revoke_active_device(
    db: Session, participant: Participant, *, now: datetime
) -> Device | None:
    device = active_device(db, participant)
    if device is None:
        return None
    device.revoked_at = now
    db.commit()
    return device


def completed_session_indices(db: Session, participant: Participant) -> list[int]:
    return list(
        db.scalars(
            select(StudySession.session_index)
            .where(StudySession.participant_id == participant.id)
            .order_by(StudySession.session_index)
        )
    )


def _visible_query(user: User):
    query = select(Participant).options(
        selectinload(Participant.sessions), selectinload(Participant.created_by)
    )
    if user.role != "admin":
        query = query.where(Participant.created_by_id == user.id)
    return query


def visible_participants(db: Session, user: User) -> list[Participant]:
    """Kullanıcının görebildiği katılımcılar, yeniden eskiye. Araştırmacı yalnızca kendininkileri görür."""
    query = _visible_query(user).order_by(Participant.created_at.desc(), Participant.code)
    return list(db.scalars(query))


def get_visible(db: Session, user: User, raw_code: str) -> Participant | None:
    """Koda göre katılımcı; kullanıcı onu göremiyorsa None (varlığı belli edilmez)."""
    code = normalize_code(raw_code)
    if len(code) != 6 or not is_clean_text(code):
        return None
    return db.scalar(_visible_query(user).where(Participant.code == code))


def progress_of(p: Participant, today: date) -> ParticipantProgress:
    facts = [SessionFact(s.session_index, s.local_date, s.completed) for s in p.sessions]
    return compute_progress(facts, status=p.status, session1_date=p.session1_date, today=today)


def trial_counts(db: Session, p: Participant) -> dict[uuid.UUID, int]:
    """Oturum başına deneme sayısı; denemesi olmayan oturum sözlükte yoktur."""
    rows = db.execute(
        select(TaskRun.session_id, func.count(Trial.id))
        .join(StudySession, StudySession.id == TaskRun.session_id)
        .join(Trial, Trial.task_run_id == TaskRun.id)
        .where(StudySession.participant_id == p.id)
        .group_by(TaskRun.session_id)
    )
    return dict(rows.tuples().all())


# --- Panel işlemleri. Her biri denetim kaydını eylemle aynı işlemde yazar ve commit eder. ---


def update_settings(
    db: Session,
    p: Participant,
    *,
    by: User,
    daily_time: time | None,
    group: str,
    moca_total: int | None,
) -> None:
    """Günlük saat (None ise değişmez), grup ve MoCA (None ise silinir)."""
    _check_range("MoCA puanı", moca_total, 0, 30)
    if group not in GROUPS:
        raise ValueError(f"Geçersiz grup: {group}")
    if daily_time is not None:
        p.daily_time = daily_time
    p.group = group
    p.moca_total = moca_total
    log_action(db, user=by, action="update_participant", participant=p)
    db.commit()


def withdraw(db: Session, p: Participant, *, by: User) -> None:
    """Katılımcıyı geri çeker. Cihaz iptal edilmez: telefon /me'de durumu görür."""
    p.status = "withdrawn"
    log_action(db, user=by, action="withdraw_participant", participant=p)
    db.commit()


def reset_pin(db: Session, p: Participant, *, by: User) -> str:
    """Yeni araştırmacı PIN'i; eskisi geçersiz olur. Düz PIN yalnızca döndürülür."""
    pin = new_pin()
    p.researcher_pin_hash = hash_pin(pin)
    log_action(db, user=by, action="reset_pin", participant=p)
    db.commit()
    return pin


def revoke_device(db: Session, p: Participant, *, by: User, now: datetime) -> bool:
    device = active_device(db, p)
    if device is None:
        return False
    device.revoked_at = now
    log_action(db, user=by, action="revoke_device", participant=p)
    db.commit()
    return True


def delete_participant(db: Session, p: Participant, *, by: User) -> str:
    """Katılımcıyı ve bütün verisini kalıcı olarak siler; silinen kodu döner."""
    code = p.code
    log_action(db, user=by, action="delete_participant", participant=p)
    db.flush()
    db.delete(p)
    db.commit()
    return code
