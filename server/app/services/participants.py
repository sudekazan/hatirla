"""Katılımcılar ve cihazları."""

from datetime import datetime

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models import Device, Participant, StudySession, User
from app.models.choices import GROUPS, SEXES
from app.security import hash_pin, new_participant_code, new_pin, normalize_code

MAX_CODE_ATTEMPTS = 5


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
) -> tuple[Participant, str]:
    """Katılımcıyı oluşturur; katılımcıyı ve bir kez gösterilecek düz PIN'i döner."""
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
        )
        try:
            with db.begin_nested():
                db.add(participant)
        except IntegrityError as exc:
            if "uq_participants_code" not in str(exc.orig):
                raise
            continue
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
