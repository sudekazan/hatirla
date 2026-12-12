import json
from datetime import UTC, date, datetime, time

import pytest
from sqlalchemy import func, select

from app.models import CalibrationResult, Device, StudySession, TaskRun, Trial
from app.services.participants import revoke_active_device
from tests.factories import (
    add_participant,
    add_user,
    auth,
    enroll,
    session_payload,
    trial_payload,
)

CALIBRATION = {
    "refresh_rate_hz": 60.0,
    "frame_interval_mean_ms": 16.7,
    "frame_interval_sd_ms": 0.4,
    "frame_interval_max_ms": 18.1,
    "frames_measured": 120,
}


@pytest.fixture
def participant(db):
    return add_participant(db, add_user(db), code="K7M4QX")


@pytest.fixture
def headers(client, participant):
    return auth(enroll(client))


def upload(client, headers, payload):
    return client.post("/api/v1/sessions", json=payload, headers=headers)


def count(db, model) -> int:
    return db.scalar(select(func.count()).select_from(model))


def test_upload_stores_everything(client, db, headers):
    payload = session_payload(1, app_version="1.0.3")
    r = upload(client, headers, payload)
    assert r.status_code == 200, r.text
    assert r.json() == {"session_id": payload["id"], "trial_count": 5}

    assert count(db, StudySession) == 1
    assert count(db, TaskRun) == 2
    assert count(db, Trial) == 5
    s = db.scalar(select(StudySession))
    assert s.session_index == 1 and s.sleep == 4 and s.alone is True
    runs = s.task_runs
    assert [r.task for r in runs] == ["choice_rt", "object_location"]
    assert runs[1].interrupted is False and runs[1].restarted is False
    first = runs[0].trials[0]
    assert first.stimulus == {"side": "right", "item": 0}
    assert first.response == {"side": "left"}
    assert first.rt_ms == 450.5 and first.raw_event_ms == 1449.8
    assert db.scalar(select(Device)).app_version == "1.0.3"


def test_reupload_replaces_not_duplicates(client, db, headers):
    payload = session_payload(1)
    assert upload(client, headers, payload).status_code == 200
    payload["task_runs"][0]["trials"] = [trial_payload(i) for i in range(4)]
    payload["sleep"] = 2
    r = upload(client, headers, payload)
    assert r.status_code == 200, r.text
    assert r.json()["trial_count"] == 6
    assert count(db, StudySession) == 1
    assert count(db, TaskRun) == 2
    assert count(db, Trial) == 6
    assert db.scalar(select(StudySession)).sleep == 2


def test_session_index_conflict(client, db, headers):
    first = session_payload(1)
    assert upload(client, headers, first).status_code == 200
    other = session_payload(1)
    other["task_runs"][0]["trials"] = [trial_payload(0)]
    r = upload(client, headers, other)
    assert r.status_code == 409
    assert r.json() == {"detail": {"code": "session_index_conflict"}}
    assert count(db, StudySession) == 1
    assert str(db.scalar(select(StudySession.id))) == first["id"]
    assert count(db, Trial) == 5


def test_session_owned_by_other(client, db, headers, participant):
    payload = session_payload(1)
    assert upload(client, headers, payload).status_code == 200
    add_participant(db, add_user(db, email="ikinci@example.org"), code="ABCDEF")
    other_headers = auth(enroll(client, "ABCDEF"))
    r = upload(client, other_headers, payload)
    assert r.status_code == 409
    assert r.json()["detail"]["code"] == "session_owned_by_other"
    s = db.scalar(select(StudySession))
    assert s.participant_id == participant.id


def _apply(payload: dict, patch) -> dict:
    if isinstance(patch, dict):
        payload.update(patch)
    elif patch == "task:stroop":
        payload["task_runs"][0]["task"] = "stroop"
    elif patch == "phase:bad":
        payload["task_runs"][0]["trials"][0]["phase"] = "bad"
    elif patch == "duplicate_trial_index":
        payload["task_runs"][0]["trials"][1]["index"] = 0
    elif patch == "too_many_trials":
        payload["task_runs"][0]["trials"] = [trial_payload(i) for i in range(401)]
    elif patch == "too_many_task_runs":
        payload["task_runs"] = payload["task_runs"] * 7
    elif patch == "negative_rt":
        payload["task_runs"][0]["trials"][0]["rt_ms"] = -1.0
    elif patch == "stimulus_not_object":
        payload["task_runs"][0]["trials"][0]["stimulus"] = [1, 2]
    else:
        raise AssertionError(patch)
    return payload


@pytest.mark.parametrize(
    "patch",
    [
        {"sleep": 6},
        {"session_index": 16},
        {"started_at": "2027-02-03T09:00:00"},  # saat dilimi yok
        {"ended_at": "2027-02-03T08:00:00+03:00"},  # başlangıçtan önce
        {"tz_offset_minutes": 900},
        {"daily_time": "24:00"},
        {"daily_time": "9:15"},
        {"stimulus_version": ""},
        {"unknown_field": 1},
        "task:stroop",
        "phase:bad",
        "duplicate_trial_index",
        "too_many_trials",
        "too_many_task_runs",
        "negative_rt",
        "stimulus_not_object",
    ],
)
def test_invalid_payload_rejected(client, db, headers, patch):
    r = upload(client, headers, _apply(session_payload(1), patch))
    assert r.status_code == 422, r.text
    assert count(db, StudySession) == 0


def test_non_finite_numbers_rejected(client, db, headers):
    for place in ("rt_ms", "stimulus"):
        payload = session_payload(1)
        trial = payload["task_runs"][0]["trials"][0]
        if place == "rt_ms":
            trial["rt_ms"] = float("nan")
        else:
            trial["stimulus"] = {"x": float("inf")}
        r = client.post(
            "/api/v1/sessions",
            content=json.dumps(payload),
            headers={**headers, "Content-Type": "application/json"},
        )
        assert r.status_code == 422, (place, r.text)
    assert count(db, StudySession) == 0


def test_near_midnight_local_date_preserved(client, db, headers):
    payload = session_payload(
        1,
        started_at="2027-02-03T00:30:00+03:00",
        ended_at="2027-02-03T00:50:00+03:00",
        local_date="2027-02-03",
        tz_offset_minutes=180,
    )
    assert upload(client, headers, payload).status_code == 200
    s = db.scalar(select(StudySession))
    assert s.started_at == datetime(2027, 2, 2, 21, 30, tzinfo=UTC)
    assert s.local_date == date(2027, 2, 3)
    assert s.tz_offset_minutes == 180


def test_status_transitions(client, db, headers, participant):
    assert upload(client, headers, session_payload(0)).status_code == 200
    db.refresh(participant)
    assert participant.status == "enrolled" and participant.session1_date is None

    assert upload(client, headers, session_payload(1, local_date="2027-02-05")).status_code == 200
    db.refresh(participant)
    assert participant.status == "active"
    assert participant.session1_date == date(2027, 2, 5)

    last = session_payload(15, completed=False)
    assert upload(client, headers, last).status_code == 200
    db.refresh(participant)
    assert participant.status == "active"

    last["completed"] = True
    assert upload(client, headers, last).status_code == 200
    db.refresh(participant)
    assert participant.status == "completed"
    assert participant.session1_date == date(2027, 2, 5)


def test_withdrawn_cannot_upload(client, db, headers, participant):
    participant.status = "withdrawn"
    db.commit()
    r = upload(client, headers, session_payload(1))
    assert r.status_code == 403
    assert r.json()["detail"]["code"] == "participant_withdrawn"
    assert count(db, StudySession) == 0


def test_daily_time_only_when_sent(client, db, headers, participant):
    assert upload(client, headers, session_payload(0, daily_time="09:15")).status_code == 200
    db.refresh(participant)
    assert participant.daily_time == time(9, 15)

    assert upload(client, headers, session_payload(1)).status_code == 200
    db.refresh(participant)
    assert participant.daily_time == time(9, 15)


def test_calibration_stored(client, db, headers):
    payload = session_payload(0, calibration=CALIBRATION)
    assert upload(client, headers, payload).status_code == 200
    assert count(db, CalibrationResult) == 1

    payload["calibration"] = {**CALIBRATION, "refresh_rate_hz": 120.0}
    assert upload(client, headers, payload).status_code == 200
    assert count(db, CalibrationResult) == 1
    assert db.scalar(select(CalibrationResult.refresh_rate_hz)) == 120.0


def test_me_lists_uploaded_sessions(client, headers):
    for index in (1, 0):
        assert upload(client, headers, session_payload(index)).status_code == 200
    r = client.get("/api/v1/me", headers=headers)
    assert r.json()["completed_session_indices"] == [0, 1]


def test_revoked_device_cannot_upload(client, db, headers, participant):
    revoke_active_device(db, participant, now=datetime.now(UTC))
    r = upload(client, headers, session_payload(1))
    assert r.status_code == 401
    assert r.json()["detail"]["code"] == "device_revoked"


def test_reupload_from_new_device_moves_session(client, db, headers, participant):
    payload = session_payload(1)
    assert upload(client, headers, payload).status_code == 200
    revoke_active_device(db, participant, now=datetime.now(UTC))
    new_headers = auth(enroll(client))
    assert upload(client, new_headers, payload).status_code == 200
    new_device = db.scalar(select(Device).where(Device.revoked_at.is_(None)))
    s = db.scalar(select(StudySession))
    db.refresh(s)
    assert s.device_id == new_device.id


def test_upload_requires_token(client, participant):
    r = client.post("/api/v1/sessions", json=session_payload(1))
    assert r.status_code == 401
    assert r.json()["detail"]["code"] == "invalid_token"


def _post_raw(client, headers, payload):
    return client.post(
        "/api/v1/sessions",
        content=json.dumps(payload),
        headers={**headers, "Content-Type": "application/json"},
    )


@pytest.mark.parametrize(
    "mutate",
    [
        lambda p: p.update(gap_days=40000),  # smallint sınırının üstü
        lambda p: p["task_runs"][0]["trials"][0].update(index=3_000_000_000),
        lambda p: p.update(calibration={**CALIBRATION, "frames_measured": 2**31}),
        lambda p: p["task_runs"][0].update(set_id="A\u0000"),
        lambda p: p.update(stimulus_version="1\u0000"),
        lambda p: p["task_runs"][0]["trials"][0].update(stimulus={"kelime": "el\u0000ma"}),
        lambda p: p["task_runs"][0]["trials"][0].update(stimulus={"an\u0000ahtar": 1}),
        lambda p: p["task_runs"][0]["trials"][0].update(response={"liste": ["\u0000"]}),
        lambda p: p["task_runs"][0].update(set_id="A\ud800"),  # UTF-8'e çevrilemez
        lambda p: p["task_runs"][0]["trials"][0].update(stimulus={"x": "\udfff"}),
    ],
)
def test_out_of_range_or_bad_text_is_422_not_500(client, db, headers, mutate):
    payload = session_payload(1)
    mutate(payload)
    r = _post_raw(client, headers, payload)
    assert r.status_code == 422, r.text
    assert count(db, StudySession) == 0
