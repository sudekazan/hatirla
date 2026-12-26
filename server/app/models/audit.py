import uuid
from datetime import datetime

from sqlalchemy import BigInteger, CheckConstraint, DateTime, ForeignKey, Identity, String, Uuid, func
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base
from app.models.choices import AUDIT_ACTIONS, in_check


class AuditLog(Base):
    """Panel işlemlerinin denetim kaydı. Katılımcı silinse de satır kalır."""

    __tablename__ = "audit_log"
    __table_args__ = (CheckConstraint(in_check("action", AUDIT_ACTIONS), name="action"),)

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    action: Mapped[str] = mapped_column(String(32))
    participant_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid, ForeignKey("participants.id", ondelete="SET NULL")
    )
    participant_code: Mapped[str | None] = mapped_column(String(6))
    target_user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
