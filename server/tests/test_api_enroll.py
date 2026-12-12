import json
from datetime import UTC, datetime, time

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.api.deps import parse_version
from app.main import create_app
from app.models import Device
from app.security import hash_token
from app.services.participants import revoke_active_device
from tests.factories import (
    ENROLL_BODY,
    add_participant,
    add_session,
    add_user,
    auth,
    enroll,
)


@pytest.fixture
def participant(db):
    return add_participant(db, add_user(db), code="K7M4QX")


def test_enroll_success(client, db, participant):
    r = client.post("/api/v1/enroll", json=ENROLL_BODY)
    assert r.status_code == 200, r.text
    body = r.json()
    token = body["device_token"]
    assert token
    assert body["participant_settings"] == {
        "status": "enrolled",
        "daily_time": None,
        "researcher_pin_hash": participant.researcher_pin_hash,
        "session1_date": None,
    }
    assert body["completed_session_indices"] == []
    server_time = datetime.fromisoformat(body["server_time"])
    assert abs((datetime.now(UTC) - server_time).total_seconds()) < 5

    device = db.scalar(select(Device))
    assert device.token_hash == hash_token(token)
    assert device.platform == "android" and device.refresh_rate_hz == 90.0
    for column in Device.__table__.columns:
        assert token not in str(getattr(device, column.key))


def test_enroll_normalizes_code(client, participant):
    r = client.post("/api/v1/enroll", json={**ENROLL_BODY, "code": " k7m4-qx "})
    assert r.status_code == 200, r.text


def test_enroll_invalid_code(client, participant):
    r = client.post("/api/v1/enroll", json={**ENROLL_BODY, "code": "ZZZZZZ"})
    assert r.status_code == 404
    assert r.json() == {"detail": {"code": "invalid_code"}}


def test_enroll_withdrawn(client, db, participant):
    participant.status = "withdrawn"
    db.commit()
    r = client.post("/api/v1/enroll", json=ENROLL_BODY)
    assert r.status_code == 403
    assert r.json()["detail"]["code"] == "participant_withdrawn"


def test_enroll_second_device(client, db, participant):
    enroll(client)
    r = client.post("/api/v1/enroll", json=ENROLL_BODY)
    assert r.status_code == 409
    assert r.json()["detail"]["code"] == "device_already_enrolled"

    device = db.scalar(select(Device))
    add_session(db, participant, device, 0)
    add_session(db, participant, device, 1)
    revoke_active_device(db, participant, now=datetime.now(UTC))

    r = client.post("/api/v1/enroll", json=ENROLL_BODY)
    assert r.status_code == 200, r.text
    assert r.json()["completed_session_indices"] == [0, 1]


def test_enroll_rejects_unknown_field(client, participant):
    r = client.post("/api/v1/enroll", json={**ENROLL_BODY, "name": "Ayşe"})
    assert r.status_code == 422


@pytest.mark.parametrize("header", [None, "0.9.9", "abc"])
def test_enroll_requires_app_version(app, participant, header):
    headers = {} if header is None else {"X-App-Version": header}
    with TestClient(app, base_url="https://testserver", headers=headers) as c:
        r = c.post("/api/v1/enroll", json=ENROLL_BODY)
    assert r.status_code == 426
    assert r.json() == {"detail": {"code": "update_required"}}


def test_newer_app_version_accepted(app, participant):
    with TestClient(app, base_url="https://testserver", headers={"X-App-Version": "1.10.0"}) as c:
        r = c.post("/api/v1/enroll", json=ENROLL_BODY)
    assert r.status_code == 200, r.text


def test_parse_version_numeric():
    assert parse_version("1.10.0") > parse_version("1.9.0")
    assert parse_version("1.2.3+45") == (1, 2, 3)
    for bad in ("1.2", "1.2.3.4", "v1.2.3", "", "1.a.3"):
        with pytest.raises(ValueError):
            parse_version(bad)


def test_enroll_rate_limited(settings, participant):
    limited = create_app(settings.model_copy(update={"enroll_rate_limit_per_minute": 2}))
    with TestClient(limited, base_url="https://testserver", headers={"X-App-Version": "1.0.0"}) as c:
        codes = [c.post("/api/v1/enroll", json={**ENROLL_BODY, "code": "ZZZZZZ"}).status_code for _ in range(3)]
        r = c.post("/api/v1/enroll", json=ENROLL_BODY)
    assert codes == [404, 404, 429]
    assert r.status_code == 429
    assert r.json()["detail"]["code"] == "rate_limited"


def test_me_requires_valid_token(client, participant):
    r = client.get("/api/v1/me")
    assert r.status_code == 401
    assert r.json()["detail"]["code"] == "invalid_token"
    assert r.headers["www-authenticate"] == "Bearer"

    r = client.get("/api/v1/me", headers=auth("yanlis-anahtar"))
    assert r.status_code == 401
    assert r.json()["detail"]["code"] == "invalid_token"


def test_me_revoked_device(client, db, participant):
    token = enroll(client)
    revoke_active_device(db, participant, now=datetime.now(UTC))
    r = client.get("/api/v1/me", headers=auth(token))
    assert r.status_code == 401
    assert r.json()["detail"]["code"] == "device_revoked"


def test_me_returns_settings(client, db, participant):
    token = enroll(client)
    device = db.scalar(select(Device))
    add_session(db, participant, device, 0)
    participant.daily_time = time(8, 30)
    participant.status = "active"
    db.commit()

    r = client.get("/api/v1/me", headers=auth(token))
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["participant_settings"]["daily_time"] == "08:30"
    assert body["participant_settings"]["status"] == "active"
    assert body["completed_session_indices"] == [0]
    assert set(body) == {"participant_settings", "completed_session_indices", "server_time"}

    db.refresh(device)
    assert device.last_seen_at is not None


def test_me_works_for_withdrawn(client, db, participant):
    token = enroll(client)
    participant.status = "withdrawn"
    db.commit()
    r = client.get("/api/v1/me", headers=auth(token))
    assert r.status_code == 200, r.text
    assert r.json()["participant_settings"]["status"] == "withdrawn"


def test_openapi_lists_api_endpoints(client):
    r = client.get("/api/openapi.json")
    assert r.status_code == 200
    paths = r.json()["paths"]
    assert {"/api/v1/enroll", "/api/v1/me"} <= set(paths)
    assert "/healthz" not in paths


@pytest.mark.parametrize(
    "body",
    [
        {**ENROLL_BODY, "code": "K7M4\u0000QX"},
        {**ENROLL_BODY, "code": "K7M4QX\ud800"},
        {**ENROLL_BODY, "device_info": {**ENROLL_BODY["device_info"], "model": "Pixel\u00007"}},
        {**ENROLL_BODY, "device_info": {**ENROLL_BODY["device_info"], "os_version": "14\ud800"}},
    ],
)
def test_enroll_bad_text_is_422_not_500(client, participant, body):
    r = client.post(
        "/api/v1/enroll",
        content=json.dumps(body),
        headers={"Content-Type": "application/json"},
    )
    assert r.status_code == 422, r.text


def test_api_docs_off_by_default(client):
    """Swagger sayfası üçüncü taraf CDN'den betik yükler; üretimde kapalıdır."""
    assert client.get("/api/docs").status_code == 404
    assert client.get("/api/openapi.json").status_code == 200


def test_api_docs_can_be_enabled_for_development(settings):
    enabled = create_app(settings.model_copy(update={"api_docs": True}))
    with TestClient(enabled, base_url="https://testserver") as c:
        assert c.get("/api/docs").status_code == 200
