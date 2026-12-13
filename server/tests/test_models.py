from datetime import datetime, timezone

import pytest
from alembic.autogenerate import compare_metadata
from alembic.migration import MigrationContext
from sqlalchemy import delete, func, select
from sqlalchemy.exc import IntegrityError

from app.models import (
    Base,
    CalibrationResult,
    Device,
    Participant,
    StudySession,
    TaskRun,
    Trial,
)
from tests.factories import add_device, add_participant, add_session, add_user


def test_migration_matches_models(engine):
    with engine.connect() as conn:
        assert compare_metadata(MigrationContext.configure(conn), Base.metadata) == []


def test_participant_code_unique(db):
    user = add_user(db)
    add_participant(db, user, code="K7M4QX")
    with pytest.raises(IntegrityError, match="uq_participants_code"):
        add_participant(db, user, code="K7M4QX")


def test_one_active_device_per_participant(db):
    p = add_participant(db, add_user(db))
    first = add_device(db, p)
    with pytest.raises(IntegrityError, match="uq_devices_one_active"):
        add_device(db, p)
    db.rollback()

    first.revoked_at = datetime.now(timezone.utc)
    db.commit()
    second = add_device(db, p)
    assert second.revoked_at is None


def test_session_index_unique_per_participant(db):
    p = add_participant(db, add_user(db))
    d = add_device(db, p)
    add_session(db, p, d, 3)
    with pytest.raises(IntegrityError, match="uq_sessions_participant_id"):
        add_session(db, p, d, 3)


@pytest.mark.parametrize(
    "field,value",
    [("sleep", 6), ("fatigue", 0), ("session_index", 16), ("tz_offset_minutes", 900)],
)
def test_session_check_constraints(db, field, value):
    p = add_participant(db, add_user(db))
    d = add_device(db, p)
    s = add_session(db, p, d, 1)
    setattr(s, field, value)
    with pytest.raises(IntegrityError, match=f"ck_sessions_{field}"):
        db.commit()


@pytest.mark.parametrize(
    "field,value",
    [("age", 17), ("sex", "X"), ("group", "mci"), ("moca_total", 31)],
)
def test_participant_check_constraints(db, field, value):
    p = add_participant(db, add_user(db))
    setattr(p, field, value)
    with pytest.raises(IntegrityError, match=f"ck_participants_{field}"):
        db.commit()


def test_delete_participant_cascades(db):
    p = add_participant(db, add_user(db))
    d = add_device(db, p)
    s = add_session(db, p, d, 1)
    run = TaskRun(
        session_id=s.id,
        task="choice_rt",
        set_id="A",
        started_at=datetime(2027, 3, 1, 9, 1, tzinfo=timezone.utc),
        interrupted=False,
        restarted=False,
    )
    run.trials.append(
        Trial(trial_index=0, phase="test", stimulus={"side": "left"}, timed_out=False)
    )
    db.add(run)
    db.add(
        CalibrationResult(
            session_id=s.id,
            refresh_rate_hz=60.0,
            frame_interval_mean_ms=16.7,
            frame_interval_sd_ms=0.4,
            frame_interval_max_ms=18.0,
            frames_measured=120,
        )
    )
    db.commit()

    db.execute(delete(Participant).where(Participant.id == p.id))
    db.commit()

    for model in (Device, StudySession, TaskRun, Trial, CalibrationResult):
        assert db.scalar(select(func.count()).select_from(model)) == 0, model.__tablename__
