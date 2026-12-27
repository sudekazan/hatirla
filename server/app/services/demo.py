"""Simüle örnek katılımcılar (`create-demo`, `delete-demo`).

Oturumlar telefonla aynı yoldan yazılır: `SessionUpload` ile doğrulanır, `store_session` ile
kaydedilir. Katılımcılar `is_demo` ile işaretlenir ve panelde her yerde etiketle gösterilir.
"""

import uuid
from datetime import date, datetime, time, timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from analysis.simulate import APP_VERSION, DEMO_PROFILES, Profile, simulate_sessions
from app.api.schemas import SessionUpload
from app.models import Device, Participant, User
from app.security import hash_token, new_device_token
from app.services.participants import create_participant
from app.services.sessions import store_session
from tools.generate_stimuli import generate

DEMO_DEVICE_MODEL = "Örnek telefon (simüle)"
DAILY_TIME = {p.name: time(p.start_hour, 0) for p in DEMO_PROFILES}


def create_demo_participant(db: Session, profile: Profile, stimuli: dict[int, dict], *, by: User, last_date: date) -> Participant:
    uploads = []
    for body in simulate_sessions(profile, stimuli, last_date=last_date):
        body["id"] = str(uuid.uuid4())  # aynı profil başka bir kullanıcı için de yazılabilsin
        uploads.append(SessionUpload.model_validate(body))
    enrolled_at = uploads[0].started_at - timedelta(minutes=10)

    participant, _ = create_participant(  # PIN kullanılmaz: bu katılımcının telefonu yok
        db,
        created_by=by,
        age=profile.age,
        sex=profile.sex,
        education_years=profile.education_years,
        is_demo=True,
    )
    participant.created_at = enrolled_at
    participant.daily_time = DAILY_TIME[profile.name]
    device = Device(
        participant_id=participant.id,
        token_hash=hash_token(new_device_token()),  # anahtar saklanmaz; kimse kullanamaz
        platform="android",
        os_version="15",
        model=DEMO_DEVICE_MODEL,
        app_version=APP_VERSION,
        refresh_rate_hz=uploads[0].calibration.refresh_rate_hz,
        enrolled_at=enrolled_at,
        last_seen_at=uploads[-1].ended_at,
    )
    db.add(device)
    db.commit()
    for upload in uploads:
        received_at: datetime = upload.ended_at or upload.started_at + timedelta(days=1)
        store_session(db, device, upload, now=received_at)
    return participant


def _delete(db: Session, *conditions) -> int:
    people = list(db.scalars(select(Participant).where(Participant.is_demo.is_(True), *conditions)))
    for participant in people:
        db.delete(participant)
    db.commit()
    return len(people)


def create_demo(db: Session, *, created_by: User, today: date) -> list[tuple[Participant, str]]:
    """Üç örnek katılımcı oluşturur; (katılımcı, profil adı) listesini döner."""
    mine = (Participant.is_demo.is_(True), Participant.created_by_id == created_by.id)
    if db.scalar(select(func.count()).select_from(Participant).where(*mine)):
        raise ValueError(
            "Bu kullanıcının zaten örnek katılımcıları var. Önce delete-demo komutunu çalıştırın."
        )
    stimuli = generate()
    created: list[tuple[Participant, str]] = []
    try:
        for profile in DEMO_PROFILES:
            participant = create_demo_participant(db, profile, stimuli, by=created_by, last_date=today - timedelta(days=1))
            created.append((participant, profile.name))
    except BaseException:
        # Her oturum ayrı kaydedildiği için yarım kalan örnekler elle geri alınır.
        db.rollback()
        _delete(db, Participant.created_by_id == created_by.id)
        raise
    return created


def delete_demo(db: Session) -> int:
    """Bütün örnek katılımcıları siler; gerçek katılımcılara dokunmaz."""
    return _delete(db)
