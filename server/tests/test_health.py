import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.config import Settings
from app.main import create_app


def test_healthz_ok(client):
    r = client.get("/healthz")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_healthz_db_down(settings):
    bad = settings.model_copy(
        update={"database_url": "postgresql+psycopg://hatirla:hatirla@127.0.0.1:1/yok"}
    )
    with TestClient(create_app(bad), base_url="https://testserver") as c:
        r = c.get("/healthz")
    assert r.status_code == 503
    assert r.json() == {"status": "db_unavailable"}


def test_short_secret_key_rejected():
    with pytest.raises(ValidationError):
        Settings(database_url="postgresql+psycopg://x@y/z", secret_key="kisa")
