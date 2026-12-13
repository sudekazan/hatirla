import io
import re

import pytest

from app.cli import main
from app.config import get_settings
from tests.factories import add_device, add_participant, add_user

PASSWORD = "uzun-bir-parola-123"


@pytest.fixture(autouse=True)
def cli_env(monkeypatch, settings, engine):
    monkeypatch.setenv("HATIRLA_DATABASE_URL", settings.database_url)
    monkeypatch.setenv("HATIRLA_SECRET_KEY", settings.secret_key.get_secret_value())
    get_settings.cache_clear()
    yield
    get_settings.cache_clear()


def test_create_admin_and_participant(capsys, monkeypatch):
    monkeypatch.setattr("sys.stdin", io.StringIO(PASSWORD + "\n"))
    assert main(["create-admin", "--email", "admin@example.org", "--password-stdin"]) == 0
    assert "Yönetici oluşturuldu: admin@example.org" in capsys.readouterr().out

    code = main([
        "create-participant", "--created-by", "admin@example.org",
        "--age", "67", "--sex", "K", "--education-years", "8",
    ])
    out = capsys.readouterr().out
    assert code == 0
    assert re.search(r"Kod: [A-Z2-9]{6}", out)
    assert re.search(r"PIN: \d{4}", out)


def test_create_user_with_role(capsys, monkeypatch):
    monkeypatch.setattr("sys.stdin", io.StringIO(PASSWORD + "\n"))
    assert main([
        "create-user", "--email", "Doktor@Example.org", "--role", "clinician", "--password-stdin",
    ]) == 0
    assert "Kullanıcı oluşturuldu: doktor@example.org (clinician)" in capsys.readouterr().out


def test_create_user_short_password(capsys, monkeypatch):
    monkeypatch.setattr("sys.stdin", io.StringIO("kisa\n"))
    assert main([
        "create-user", "--email", "doktor@example.org", "--role", "clinician", "--password-stdin",
    ]) == 2
    assert capsys.readouterr().err.strip()


def test_create_participant_unknown_creator(capsys):
    code = main([
        "create-participant", "--created-by", "yok@example.org",
        "--age", "67", "--sex", "K", "--education-years", "8",
    ])
    assert code == 2
    assert capsys.readouterr().err.strip()


def test_revoke_device_without_device(capsys, db):
    add_participant(db, add_user(db), code="K7M4QX")
    assert main(["revoke-device", "--code", "k7m4qx"]) == 1
    assert "Etkin cihaz yok." in capsys.readouterr().out


def test_revoke_device(capsys, db):
    p = add_participant(db, add_user(db), code="K7M4QX")
    add_device(db, p)
    assert main(["revoke-device", "--code", "K7M4QX"]) == 0
    assert "Cihaz iptal edildi." in capsys.readouterr().out


def test_revoke_device_unknown_code(capsys):
    assert main(["revoke-device", "--code", "ZZZZZZ"]) == 2
    assert capsys.readouterr().err.strip()
