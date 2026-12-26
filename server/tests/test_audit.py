import pytest
from sqlalchemy import select

from app.models import AuditLog
from app.services.audit import log_action
from tests.factories import add_participant, add_user


def test_log_action_records_participant_and_code(db):
    user = add_user(db)
    p = add_participant(db, user)
    log_action(db, user=user, action="revoke_device", participant=p)
    db.commit()
    row = db.scalar(select(AuditLog))
    assert row.user_id == user.id
    assert row.action == "revoke_device"
    assert row.participant_id == p.id
    assert row.participant_code == "K7M4QX"
    assert row.created_at is not None


def test_deleting_participant_keeps_audit_row(db):
    user = add_user(db)
    p = add_participant(db, user)
    log_action(db, user=user, action="delete_participant", participant=p)
    db.commit()
    db.delete(p)
    db.commit()
    db.expire_all()
    row = db.scalar(select(AuditLog))
    assert row is not None
    assert row.participant_id is None
    assert row.participant_code == "K7M4QX"


def test_unknown_action_rejected(db):
    user = add_user(db)
    with pytest.raises(ValueError):
        log_action(db, user=user, action="hack")


def test_log_action_records_target_user(db):
    admin = add_user(db, role="admin", email="admin@example.org")
    other = add_user(db)
    log_action(db, user=admin, action="deactivate_user", target_user=other)
    db.commit()
    row = db.scalar(select(AuditLog))
    assert row.target_user_id == other.id
    assert row.participant_id is None


def test_log_action_does_not_commit(db):
    user = add_user(db)
    log_action(db, user=user, action="create_user", target_user=user)
    db.rollback()
    assert db.scalar(select(AuditLog)) is None
