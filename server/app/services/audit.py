"""Denetim kaydı. Satır eklenir ama commit edilmez: eylemle aynı işlemde yazılır."""

from sqlalchemy.orm import Session

from app.models import AuditLog, Participant, User
from app.models.choices import AUDIT_ACTIONS


def log_action(
    db: Session,
    *,
    user: User,
    action: str,
    participant: Participant | None = None,
    target_user: User | None = None,
) -> AuditLog:
    if action not in AUDIT_ACTIONS:
        raise ValueError(f"Bilinmeyen denetim eylemi: {action}")
    row = AuditLog(
        user_id=user.id,
        action=action,
        participant_id=participant.id if participant else None,
        participant_code=participant.code if participant else None,
        target_user_id=target_user.id if target_user else None,
    )
    db.add(row)
    return row
