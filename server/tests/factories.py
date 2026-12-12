"""Test verisi yardımcıları. ORM'e doğrudan yazar, hizmet katmanını kullanmaz."""

import secrets
import uuid
from datetime import date, datetime, timezone

from sqlalchemy.orm import Session

from app.models import Device, Participant, StudySession, User


def add_user(
    db: Session,
    *,
    email: str = "doktor@example.org",
    role: str = "clinician",
    password_hash: str = "x",
) -> User:
    user = User(email=email, role=role, password_hash=password_hash)
    db.add(user)
    db.commit()
    return user


def add_participant(
    db: Session,
    created_by: User,
    *,
    code: str = "K7M4QX",
    status: str = "enrolled",
    pin_hash: str = "x",
) -> Participant:
    participant = Participant(
        code=code,
        created_by_id=created_by.id,
        status=status,
        age=67,
        sex="K",
        education_years=8,
        researcher_pin_hash=pin_hash,
    )
    db.add(participant)
    db.commit()
    return participant


def add_device(
    db: Session,
    participant: Participant,
    *,
    token_hash: str | None = None,
    revoked: bool = False,
) -> Device:
    device = Device(
        participant_id=participant.id,
        token_hash=token_hash or secrets.token_hex(32),
        platform="android",
        os_version="14",
        model="Pixel 7",
        app_version="1.0.0",
        revoked_at=datetime.now(timezone.utc) if revoked else None,
    )
    db.add(device)
    db.commit()
    return device


def add_session(
    db: Session,
    participant: Participant,
    device: Device,
    index: int,
    *,
    id: uuid.UUID | None = None,
) -> StudySession:
    session = StudySession(
        id=id or uuid.uuid4(),
        participant_id=participant.id,
        device_id=device.id,
        session_index=index,
        local_date=date(2027, 3, 1),
        started_at=datetime(2027, 3, 1, 9, 0, tzinfo=timezone.utc),
        tz_offset_minutes=180,
        completed=True,
        stimulus_version="1",
        app_version="1.0.0",
    )
    db.add(session)
    db.commit()
    return session


ENROLL_BODY = {
    "code": "K7M4QX",
    "device_info": {
        "platform": "android",
        "os_version": "14",
        "model": "Pixel 7",
        "app_version": "1.0.0",
        "refresh_rate_hz": 90.0,
    },
}


def enroll(client, code: str = "K7M4QX") -> str:
    """/enroll'u çağırır ve cihaz anahtarını döner."""
    r = client.post("/api/v1/enroll", json={**ENROLL_BODY, "code": code})
    assert r.status_code == 200, r.text
    return r.json()["device_token"]


def auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}
