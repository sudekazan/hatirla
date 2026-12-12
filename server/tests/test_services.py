import re
from datetime import UTC, datetime, timedelta

import pytest

from app.security import CODE_ALPHABET, verify_pin
from app.services import participants as participant_service
from app.services.participants import (
    active_device,
    completed_session_indices,
    create_participant,
    get_by_code,
    revoke_active_device,
)
from app.services.users import AccountLocked, authenticate, create_user
from tests.factories import add_device, add_participant, add_session, add_user

PASSWORD = "uzun-bir-parola-123"


def test_create_participant_returns_pin(db):
    user = add_user(db)
    p, pin = create_participant(db, created_by=user, age=67, sex="K", education_years=8)
    assert re.fullmatch(r"\d{4}", pin)
    assert verify_pin(pin, p.researcher_pin_hash)
    assert p.status == "enrolled"
    assert p.group == "bilinmiyor"
    assert len(p.code) == 6 and set(p.code) <= set(CODE_ALPHABET)


def test_create_participant_retries_on_code_collision(db, monkeypatch):
    user = add_user(db)
    add_participant(db, user, code="K7M4QX")
    codes = iter(["K7M4QX", "ABCDEF"])
    monkeypatch.setattr(participant_service, "new_participant_code", lambda: next(codes))
    p, _ = create_participant(db, created_by=user, age=67, sex="K", education_years=8)
    assert p.code == "ABCDEF"


def test_create_participant_rejects_out_of_range_age(db):
    user = add_user(db)
    with pytest.raises(ValueError):
        create_participant(db, created_by=user, age=17, sex="K", education_years=8)


def test_create_user_rules(db):
    user = create_user(db, email="  Doktor@Example.org ", password=PASSWORD, role="clinician")
    assert user.email == "doktor@example.org"
    with pytest.raises(ValueError):
        create_user(db, email="baska@example.org", password="a" * 11, role="clinician")
    with pytest.raises(ValueError):
        create_user(db, email="baska@example.org", password=PASSWORD, role="hekim")
    with pytest.raises(ValueError):
        create_user(db, email="DOKTOR@example.org", password=PASSWORD, role="admin")


def test_authenticate_case_insensitive_email(db):
    create_user(db, email="doktor@example.org", password=PASSWORD, role="clinician")
    now = datetime(2027, 1, 5, 10, 0, tzinfo=UTC)
    user = authenticate(db, "Doktor@Example.org", PASSWORD, now=now)
    assert user is not None and user.email == "doktor@example.org"


def test_authenticate_wrong_password_and_unknown_email(db):
    create_user(db, email="doktor@example.org", password=PASSWORD, role="clinician")
    now = datetime(2027, 1, 5, 10, 0, tzinfo=UTC)
    assert authenticate(db, "doktor@example.org", "yanlis-parola", now=now) is None
    assert authenticate(db, "yok@example.org", PASSWORD, now=now) is None


def test_authenticate_lockout(db):
    user = create_user(db, email="doktor@example.org", password=PASSWORD, role="clinician")
    now = datetime(2027, 1, 5, 10, 0, tzinfo=UTC)
    for _ in range(5):
        assert authenticate(db, "doktor@example.org", "yanlis-parola", now=now) is None
    db.refresh(user)
    assert user.locked_until == now + timedelta(minutes=15)

    with pytest.raises(AccountLocked) as exc:
        authenticate(db, "doktor@example.org", PASSWORD, now=now)
    assert exc.value.until == now + timedelta(minutes=15)

    later = now + timedelta(minutes=15, seconds=1)
    assert authenticate(db, "doktor@example.org", PASSWORD, now=later) is not None
    db.refresh(user)
    assert user.failed_login_count == 0
    assert user.locked_until is None


def test_successful_login_resets_failed_count(db):
    user = create_user(db, email="doktor@example.org", password=PASSWORD, role="clinician")
    now = datetime(2027, 1, 5, 10, 0, tzinfo=UTC)
    for _ in range(4):
        authenticate(db, "doktor@example.org", "yanlis-parola", now=now)
    assert authenticate(db, "doktor@example.org", PASSWORD, now=now) is not None
    db.refresh(user)
    assert user.failed_login_count == 0


def test_inactive_user_cannot_authenticate(db):
    user = create_user(db, email="doktor@example.org", password=PASSWORD, role="clinician")
    user.is_active = False
    db.commit()
    now = datetime(2027, 1, 5, 10, 0, tzinfo=UTC)
    assert authenticate(db, "doktor@example.org", PASSWORD, now=now) is None


def test_get_by_code_normalizes(db):
    p = add_participant(db, add_user(db), code="K7M4QX")
    assert get_by_code(db, " k7m4-qx ").id == p.id
    assert get_by_code(db, "ZZZZZZ") is None


def test_revoke_active_device(db):
    p = add_participant(db, add_user(db))
    d = add_device(db, p)
    now = datetime(2027, 1, 5, 10, 0, tzinfo=UTC)
    assert active_device(db, p).id == d.id

    revoked = revoke_active_device(db, p, now=now)
    assert revoked.id == d.id and revoked.revoked_at == now
    assert active_device(db, p) is None
    assert revoke_active_device(db, p, now=now) is None


def test_completed_session_indices_sorted(db):
    p = add_participant(db, add_user(db))
    d = add_device(db, p)
    for index in (3, 0, 1):
        add_session(db, p, d, index)
    assert completed_session_indices(db, p) == [0, 1, 3]


def test_parallel_wrong_passwords_still_lock(db, engine):
    """Aynı anda gelen hatalı denemeler sayacı kaybetmemeli; kilit yine devreye girmeli."""
    import threading

    from sqlalchemy.orm import sessionmaker

    user = create_user(db, email="doktor@example.org", password=PASSWORD, role="clinician")
    now = datetime(2027, 1, 5, 10, 0, tzinfo=UTC)
    make_session = sessionmaker(bind=engine, expire_on_commit=False)
    barrier = threading.Barrier(12)
    errors = []

    def attempt():
        session = make_session()
        try:
            barrier.wait()
            authenticate(session, "doktor@example.org", "yanlis-parola", now=now)
        except AccountLocked:
            pass
        except Exception as exc:  # noqa: BLE001
            errors.append(exc)
        finally:
            session.close()

    threads = [threading.Thread(target=attempt) for _ in range(12)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()

    assert errors == []
    db.refresh(user)
    assert user.locked_until == now + timedelta(minutes=15)
