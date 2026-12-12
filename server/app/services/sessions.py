"""Oturum gönderiminin kaydı."""

from datetime import datetime, time

from sqlalchemy import delete, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.schemas import SessionUpload
from app.models import CalibrationResult, Device, Participant, StudySession, TaskRun, Trial

LAST_SESSION_INDEX = 15

_SESSION_FIELDS = (
    "session_index",
    "local_date",
    "started_at",
    "ended_at",
    "tz_offset_minutes",
    "gap_days",
    "sleep",
    "fatigue",
    "alone",
    "completed",
    "stimulus_version",
    "app_version",
)


class ApiProblem(Exception):
    def __init__(self, code: str):
        super().__init__(code)
        self.code = code


class ApiConflict(ApiProblem):
    """409"""


class ApiForbidden(ApiProblem):
    """403"""


def store_session(db: Session, device: Device, payload: SessionUpload, *, now: datetime) -> int:
    """Oturumu kaydeder ya da tamamen yenisiyle değiştirir; deneme sayısını döner."""
    participant = db.scalar(
        select(Participant)
        .where(Participant.id == device.participant_id)
        .with_for_update()
        .execution_options(populate_existing=True)
    )
    if participant.status == "withdrawn":
        raise ApiForbidden("participant_withdrawn")

    session = db.get(StudySession, payload.id, populate_existing=True)
    if session is not None and session.participant_id != participant.id:
        raise ApiConflict("session_owned_by_other")

    clash = db.scalar(
        select(StudySession.id).where(
            StudySession.participant_id == participant.id,
            StudySession.session_index == payload.session_index,
            StudySession.id != payload.id,
        )
    )
    if clash is not None:
        raise ApiConflict("session_index_conflict")

    if session is None:
        session = StudySession(id=payload.id, participant_id=participant.id, received_at=now)
        db.add(session)
    else:
        db.execute(delete(TaskRun).where(TaskRun.session_id == session.id))
        db.execute(delete(CalibrationResult).where(CalibrationResult.session_id == session.id))
    for field in _SESSION_FIELDS:
        setattr(session, field, getattr(payload, field))
    session.device_id = device.id
    session.updated_at = now
    db.flush()

    trial_count = 0
    for run_in in payload.task_runs:
        run = TaskRun(
            session_id=session.id,
            task=run_in.task,
            set_id=run_in.set_id,
            started_at=run_in.started_at,
            ended_at=run_in.ended_at,
            interrupted=run_in.interrupted,
            restarted=run_in.restarted,
        )
        run.trials = [
            Trial(
                trial_index=t.index,
                phase=t.phase,
                stimulus=t.stimulus,
                response=t.response,
                correct=t.correct,
                onset_ms=t.onset_ms,
                response_ms=t.response_ms,
                rt_ms=t.rt_ms,
                raw_event_ms=t.raw_event_ms,
                timed_out=t.timed_out,
            )
            for t in run_in.trials
        ]
        trial_count += len(run.trials)
        db.add(run)
    if payload.calibration is not None:
        db.add(CalibrationResult(session_id=session.id, **payload.calibration.model_dump()))

    if payload.session_index >= 1 and participant.status == "enrolled":
        participant.status = "active"
    if payload.session_index == 1 and participant.session1_date is None:
        participant.session1_date = payload.local_date
    if payload.session_index == LAST_SESSION_INDEX and payload.completed:
        participant.status = "completed"
    if payload.daily_time is not None:
        participant.daily_time = time.fromisoformat(payload.daily_time)
    device.app_version = payload.app_version

    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        message = str(exc.orig)
        if "pk_sessions" in message:
            raise ApiConflict("session_owned_by_other") from None
        if "uq_sessions_participant_id" in message:
            raise ApiConflict("session_index_conflict") from None
        raise
    return trial_count
