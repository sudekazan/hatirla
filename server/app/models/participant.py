import uuid
from datetime import date, datetime, time
from typing import TYPE_CHECKING

from sqlalchemy import (
    CheckConstraint,
    Date,
    DateTime,
    Double,
    ForeignKey,
    Index,
    SmallInteger,
    String,
    Time,
    Uuid,
    false,
    func,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base
from app.models.choices import (
    GROUPS,
    PARTICIPANT_STATUSES,
    PLATFORMS,
    SEXES,
    in_check,
)

if TYPE_CHECKING:
    from app.models.session import StudySession
    from app.models.user import User


class Participant(Base):
    """Katılımcı. Serbest metin alanı yoktur; kimlik bilgisi tutulmaz."""

    __tablename__ = "participants"
    __table_args__ = (
        CheckConstraint(in_check("status", PARTICIPANT_STATUSES), name="status"),
        CheckConstraint("age BETWEEN 18 AND 120", name="age"),
        CheckConstraint(in_check("sex", SEXES), name="sex"),
        CheckConstraint("education_years BETWEEN 0 AND 30", name="education_years"),
        CheckConstraint(in_check('"group"', GROUPS), name="group"),
        CheckConstraint("moca_total BETWEEN 0 AND 30", name="moca_total"),
    )

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    code: Mapped[str] = mapped_column(String(6), unique=True)
    created_by_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="RESTRICT")
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
    status: Mapped[str] = mapped_column(
        String(16), default="enrolled", server_default="enrolled"
    )
    age: Mapped[int] = mapped_column(SmallInteger)
    sex: Mapped[str] = mapped_column(String(1))
    education_years: Mapped[int] = mapped_column(SmallInteger)
    group: Mapped[str] = mapped_column(
        String(16), default="bilinmiyor", server_default="bilinmiyor"
    )
    moca_total: Mapped[int | None] = mapped_column(SmallInteger)
    clinical_mci_diagnosis: Mapped[bool | None]
    daily_time: Mapped[time | None] = mapped_column(Time)
    researcher_pin_hash: Mapped[str] = mapped_column(String(255))
    session1_date: Mapped[date | None] = mapped_column(Date)
    # Paneldeki "yeni katılımcı" formunun tek kullanımlık kimliği. Benzersizdir: aynı form
    # iki kez (çift tıklama) gönderilirse ikinci kayıt veritabanında reddedilir.
    creation_form_id: Mapped[str | None] = mapped_column(String(32), unique=True)

    # Simüle örnek katılımcı. Yalnızca `create-demo` komutu işaretler; her yerde etiketle gösterilir.
    is_demo: Mapped[bool] = mapped_column(default=False, server_default=false())

    created_by: Mapped["User"] = relationship()
    devices: Mapped[list["Device"]] = relationship(
        back_populates="participant", cascade="all, delete-orphan", passive_deletes=True
    )
    sessions: Mapped[list["StudySession"]] = relationship(
        back_populates="participant", cascade="all, delete-orphan", passive_deletes=True
    )


class Device(Base):
    """Kayıtlı telefon. Bir katılımcının aynı anda yalnızca bir etkin cihazı olur."""

    __tablename__ = "devices"
    __table_args__ = (
        CheckConstraint(in_check("platform", PLATFORMS), name="platform"),
        Index(
            "uq_devices_one_active",
            "participant_id",
            unique=True,
            postgresql_where=text("revoked_at IS NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    participant_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("participants.id", ondelete="CASCADE")
    )
    token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    platform: Mapped[str] = mapped_column(String(16))
    os_version: Mapped[str] = mapped_column(String(64))
    model: Mapped[str] = mapped_column(String(128))
    app_version: Mapped[str] = mapped_column(String(32))
    refresh_rate_hz: Mapped[float | None] = mapped_column(Double)
    enrolled_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    last_seen_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    participant: Mapped[Participant] = relationship(back_populates="devices")
