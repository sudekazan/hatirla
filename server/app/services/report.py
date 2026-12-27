"""Katılımcı raporunun verisi. Ölçümler saklanmaz; her açılışta ham denemelerden hesaplanır."""

from collections.abc import Sequence
from dataclasses import dataclass, replace
from datetime import date, datetime

from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from analysis.metrics import (
    LAST_DAILY,
    ParticipantMetrics,
    RtMetrics,
    participant_metrics,
    pick_run,
    rt_metrics,
)
from analysis.records import RunRow, SessionRow, TrialRow
from app.models import CalibrationResult, Device, Participant, StudySession, TaskRun
from app.services.participants import progress_of
from app.services.progress import ParticipantProgress, panel_today


@dataclass(frozen=True)
class ContextRow:
    """Bir oturumun koşulları."""

    index: int
    local_date: date
    started_at: datetime
    tz_offset_minutes: int
    sleep: int | None
    fatigue: int | None
    missed_days: int | None
    interrupted_runs: int
    alone: bool | None


@dataclass(frozen=True)
class ReportData:
    participant: Participant
    is_demo: bool
    progress: ParticipantProgress
    first_date: date | None
    last_date: date | None
    device: Device | None
    calibration: CalibrationResult | None
    simple_rt: RtMetrics | None
    metrics: ParticipantMetrics
    context: list[ContextRow]
    has_daily: bool
    generated_at: datetime

    @property
    def missed_total(self) -> int:
        return sum(row.missed_days or 0 for row in self.context)

    @property
    def interrupted_total(self) -> int:
        return sum(row.interrupted_runs for row in self.context)

    @property
    def helped_total(self) -> int:
        return sum(1 for row in self.context if row.alone is False)


def load_for_report(db: Session, participants: Sequence[Participant]) -> None:
    """Oturum, görev kaydı, deneme, kalibrasyon ve cihazları sabit sayıda sorguyla yükler."""
    sessions = selectinload(Participant.sessions)
    db.scalars(
        select(Participant)
        .where(Participant.id.in_([p.id for p in participants]))
        .options(
            selectinload(Participant.devices),
            sessions.selectinload(StudySession.calibration),
            sessions.selectinload(StudySession.task_runs).selectinload(TaskRun.trials),
        )
        .execution_options(populate_existing=True)
    ).all()


def _session_row(s: StudySession) -> SessionRow:
    return SessionRow(
        index=s.session_index,
        completed=s.completed,
        runs=tuple(
            RunRow(
                task=r.task,
                finished=r.ended_at is not None,
                interrupted=r.interrupted,
                restarted=r.restarted,
                trials=tuple(
                    TrialRow(t.phase, t.stimulus, t.response, t.correct, t.rt_ms, t.timed_out)
                    for t in r.trials
                ),
            )
            for r in s.task_runs
        ),
    )


def ordered_sessions(p: Participant) -> list[StudySession]:
    return sorted(p.sessions, key=lambda s: s.session_index)


def to_session_rows(p: Participant) -> tuple[SessionRow, ...]:
    return tuple(_session_row(s) for s in ordered_sessions(p))


def _simple_rt(session: StudySession) -> RtMetrics | None:
    """Kalibrasyondaki basit tepki süresi. Bu denemelerde doğru/yanlış yoktur: her dokunuş sayılır."""
    run = pick_run(_session_row(session), "calibration")
    if run is None:
        return None
    return rt_metrics(replace(t, correct=not t.timed_out) for t in run.trials)


def _context_row(s: StudySession) -> ContextRow:
    return ContextRow(
        index=s.session_index,
        local_date=s.local_date,
        started_at=s.started_at,
        tz_offset_minutes=s.tz_offset_minutes,
        sleep=s.sleep,
        fatigue=s.fatigue,
        missed_days=None if s.gap_days is None else max(s.gap_days - 1, 0),
        interrupted_runs=sum(1 for r in s.task_runs if r.interrupted),
        alone=s.alone,
    )


def _device(p: Participant, sessions: Sequence[StudySession]) -> Device | None:
    """Son oturumun yapıldığı telefon; oturum yoksa kayıtlı etkin telefon."""
    if sessions:
        return next((d for d in p.devices if d.id == sessions[-1].device_id), None)
    return next((d for d in p.devices if d.revoked_at is None), None)


def build_report(db: Session, p: Participant, *, now: datetime) -> ReportData:
    load_for_report(db, [p])
    sessions = ordered_sessions(p)
    daily = [s for s in sessions if 1 <= s.session_index <= LAST_DAILY]
    calibrated = next((s for s in reversed(sessions) if s.calibration is not None), None)
    return ReportData(
        participant=p,
        is_demo=p.is_demo,
        progress=progress_of(p, panel_today(now)),
        first_date=daily[0].local_date if daily else None,
        last_date=daily[-1].local_date if daily else None,
        device=_device(p, sessions),
        calibration=calibrated.calibration if calibrated else None,
        simple_rt=_simple_rt(calibrated) if calibrated else None,
        metrics=participant_metrics(to_session_rows(p)),
        context=[_context_row(s) for s in sessions if s.session_index >= 1],
        has_daily=bool(daily),
        generated_at=now,
    )
