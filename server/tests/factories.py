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
    is_demo: bool = False,
) -> Participant:
    participant = Participant(
        code=code,
        created_by_id=created_by.id,
        status=status,
        age=67,
        sex="K",
        education_years=8,
        researcher_pin_hash=pin_hash,
        is_demo=is_demo,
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
    local_date: date = date(2027, 3, 1),
    completed: bool = True,
) -> StudySession:
    session = StudySession(
        id=id or uuid.uuid4(),
        participant_id=participant.id,
        device_id=device.id,
        session_index=index,
        local_date=local_date,
        started_at=datetime(local_date.year, local_date.month, local_date.day, 9, 0, tzinfo=timezone.utc),
        tz_offset_minutes=180,
        completed=completed,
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


def trial_payload(index: int, phase: str = "test") -> dict:
    return {
        "index": index,
        "phase": phase,
        "stimulus": {"side": "left" if index % 2 else "right", "item": index},
        "response": {"side": "left"},
        "correct": index % 2 == 1,
        "onset_ms": 1000.0 + 1500.0 * index,
        "response_ms": 1450.5 + 1500.0 * index,
        "rt_ms": 450.5,
        "raw_event_ms": 1449.8 + 1500.0 * index,
        "timed_out": False,
    }


def session_payload(index: int = 1, **overrides) -> dict:
    """Bir oturum gövdesi: choice_rt (3 deneme) ve object_location (2 deneme), kalibrasyonsuz."""
    payload = {
        "id": str(uuid.uuid4()),
        "session_index": index,
        "local_date": "2027-02-03",
        "started_at": "2027-02-03T09:00:00+03:00",
        "ended_at": "2027-02-03T09:20:00+03:00",
        "tz_offset_minutes": 180,
        "gap_days": None if index == 0 else 2,
        "sleep": 4,
        "fatigue": 2,
        "alone": True,
        "completed": True,
        "stimulus_version": "1",
        "app_version": "1.0.0",
        "calibration": None,
        "task_runs": [
            {
                "task": "choice_rt",
                "set_id": "A",
                "started_at": "2027-02-03T09:01:00+03:00",
                "ended_at": "2027-02-03T09:05:00+03:00",
                "interrupted": False,
                "restarted": False,
                "trials": [trial_payload(i) for i in range(3)],
            },
            {
                "task": "object_location",
                "set_id": "B",
                "started_at": "2027-02-03T09:06:00+03:00",
                "ended_at": "2027-02-03T09:12:00+03:00",
                "trials": [trial_payload(i, "immediate_recall") for i in range(2)],
            },
        ],
    }
    payload.update(overrides)
    return payload
