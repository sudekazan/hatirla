import uuid
from datetime import date, datetime
from typing import Any

from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    Date,
    DateTime,
    Double,
    ForeignKey,
    Identity,
    Integer,
    SmallInteger,
    String,
    UniqueConstraint,
    Uuid,
    func,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base
from app.models.choices import PHASES, TASKS, in_check
from app.models.participant import Participant


class StudySession(Base):
    """Bir test oturumu. Kimliği cihazda üretilir."""

    __tablename__ = "sessions"
    __table_args__ = (
        UniqueConstraint("participant_id", "session_index"),
        CheckConstraint("session_index BETWEEN 0 AND 15", name="session_index"),
        CheckConstraint(
            "tz_offset_minutes BETWEEN -720 AND 840", name="tz_offset_minutes"
        ),
        CheckConstraint("gap_days >= 0", name="gap_days"),
        CheckConstraint("sleep BETWEEN 1 AND 5", name="sleep"),
        CheckConstraint("fatigue BETWEEN 1 AND 5", name="fatigue"),
    )

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True)
    participant_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("participants.id", ondelete="CASCADE")
    )
    # Varsayılan NO ACTION: katılımcı silinince cihaz ve oturumlar aynı komutta
    # silinebilsin; oturumu olan bir cihaz tek başına yine silinemez.
    device_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("devices.id"))
    session_index: Mapped[int] = mapped_column(SmallInteger)
    local_date: Mapped[date] = mapped_column(Date)
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    tz_offset_minutes: Mapped[int] = mapped_column(SmallInteger)
    gap_days: Mapped[int | None] = mapped_column(SmallInteger)
    sleep: Mapped[int | None] = mapped_column(SmallInteger)
    fatigue: Mapped[int | None] = mapped_column(SmallInteger)
    alone: Mapped[bool | None]
    completed: Mapped[bool]
    stimulus_version: Mapped[str] = mapped_column(String(16))
    app_version: Mapped[str] = mapped_column(String(32))
    received_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )

    participant: Mapped[Participant] = relationship(back_populates="sessions")
    task_runs: Mapped[list["TaskRun"]] = relationship(
        back_populates="session",
        cascade="all, delete-orphan",
        passive_deletes=True,
        order_by="TaskRun.id",
    )
    calibration: Mapped["CalibrationResult | None"] = relationship(
        back_populates="session", cascade="all, delete-orphan", passive_deletes=True
    )


class TaskRun(Base):
    """Bir oturumdaki bir görevin kaydı."""

    __tablename__ = "task_runs"
    __table_args__ = (CheckConstraint(in_check("task", TASKS), name="task"),)

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    session_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("sessions.id", ondelete="CASCADE")
    )
    task: Mapped[str] = mapped_column(String(32))
    set_id: Mapped[str] = mapped_column(String(64))
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    interrupted: Mapped[bool]
    restarted: Mapped[bool]

    session: Mapped[StudySession] = relationship(back_populates="task_runs")
    trials: Mapped[list["Trial"]] = relationship(
        back_populates="task_run",
        cascade="all, delete-orphan",
        passive_deletes=True,
        order_by="Trial.trial_index",
    )


class Trial(Base):
    """Bir deneme. Zamanlar milisaniye cinsindendir."""

    __tablename__ = "trials"
    __table_args__ = (
        UniqueConstraint("task_run_id", "trial_index"),
        CheckConstraint(in_check("phase", PHASES), name="phase"),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    task_run_id: Mapped[int] = mapped_column(
        BigInteger, ForeignKey("task_runs.id", ondelete="CASCADE")
    )
    trial_index: Mapped[int] = mapped_column(Integer)
    phase: Mapped[str] = mapped_column(String(32))
    stimulus: Mapped[dict[str, Any]] = mapped_column(JSONB)
    response: Mapped[dict[str, Any] | None] = mapped_column(JSONB)
    correct: Mapped[bool | None]
    onset_ms: Mapped[float | None] = mapped_column(Double)
    response_ms: Mapped[float | None] = mapped_column(Double)
    rt_ms: Mapped[float | None] = mapped_column(Double)
    raw_event_ms: Mapped[float | None] = mapped_column(Double)
    timed_out: Mapped[bool]

    task_run: Mapped[TaskRun] = relationship(back_populates="trials")


class CalibrationResult(Base):
    """Ekran yenileme ölçümü. Her oturumda en fazla bir tane."""

    __tablename__ = "calibration_results"

    id: Mapped[int] = mapped_column(primary_key=True)
    session_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("sessions.id", ondelete="CASCADE"), unique=True
    )
    refresh_rate_hz: Mapped[float] = mapped_column(Double)
    frame_interval_mean_ms: Mapped[float] = mapped_column(Double)
    frame_interval_sd_ms: Mapped[float] = mapped_column(Double)
    frame_interval_max_ms: Mapped[float] = mapped_column(Double)
    frames_measured: Mapped[int] = mapped_column(Integer)

    session: Mapped[StudySession] = relationship(back_populates="calibration")
