"""create-demo ve delete-demo komutları."""

import re

import pytest
from sqlalchemy import func, select

from app.cli import main
from app.config import get_settings
from app.models import Participant, StudySession, Trial
from app.services import demo
from tests.factories import add_device, add_participant, add_session, add_user


@pytest.fixture(autouse=True)
def cli_env(monkeypatch, settings, engine):
    monkeypatch.setenv("HATIRLA_DATABASE_URL", settings.database_url)
    monkeypatch.setenv("HATIRLA_SECRET_KEY", settings.secret_key.get_secret_value())
    get_settings.cache_clear()
    yield
    get_settings.cache_clear()


def _create(email="doktor@example.org"):
    return main(["create-demo", "--created-by", email])


def _count(db, model):
    return db.scalar(select(func.count()).select_from(model))


def test_create_demo(db, capsys):
    user = add_user(db)
    assert _create() == 0
    out = capsys.readouterr().out
    people = list(db.scalars(select(Participant)))
    assert len(people) == 3
    for p in people:
        assert p.is_demo and p.status == "completed" and p.created_by_id == user.id
        assert p.code in out
        assert [d.model for d in p.devices] == ["Örnek telefon (simüle)"]
        assert len(p.sessions) == 16
        assert p.created_at < min(s.started_at for s in p.sessions)
    for name in ("Düzenli öğrenen", "Değişken tepki süreli", "Gün kaçıran"):
        assert name in out
    assert "PIN" not in out
    assert not re.search(r"\b\d{4}\b", out)


def test_create_demo_twice_is_refused(db, capsys):
    add_user(db)
    assert _create() == 0
    assert _create() == 2
    assert "delete-demo" in capsys.readouterr().err
    assert _count(db, Participant) == 3


def test_two_users_can_have_demo_data(db):
    add_user(db)
    add_user(db, email="diger@example.org")
    assert _create() == 0
    assert _create("diger@example.org") == 0
    assert _count(db, Participant) == 6
    assert _count(db, StudySession) == 96


def test_create_demo_unknown_user(db, capsys):
    assert _create("yok@example.org") == 2
    assert "Kullanıcı bulunamadı" in capsys.readouterr().err
    assert _count(db, Participant) == 0


def test_create_demo_failure_leaves_nothing(db, monkeypatch):
    user = add_user(db)
    real_person = add_participant(db, user, code="K7M4QX")
    calls = {"n": 0}
    store = demo.store_session

    def failing(*args, **kwargs):
        calls["n"] += 1
        if calls["n"] == 20:  # ikinci katılımcının ortasında
            raise RuntimeError("deneme hatası")
        return store(*args, **kwargs)

    monkeypatch.setattr(demo, "store_session", failing)
    with pytest.raises(RuntimeError):
        _create()
    assert list(db.scalars(select(Participant.id))) == [real_person.id]
    assert _count(db, StudySession) == 0


def test_delete_demo_keeps_real(db, capsys):
    user = add_user(db)
    real_person = add_participant(db, user, code="K7M4QX")
    add_session(db, real_person, add_device(db, real_person), 1)
    _create()
    capsys.readouterr()
    assert main(["delete-demo"]) == 0
    assert "3 örnek katılımcı silindi." in capsys.readouterr().out
    assert list(db.scalars(select(Participant.id))) == [real_person.id]
    assert _count(db, StudySession) == 1
    assert _count(db, Trial) == 0
    assert main(["delete-demo"]) == 0
    assert "0 örnek katılımcı silindi." in capsys.readouterr().out
