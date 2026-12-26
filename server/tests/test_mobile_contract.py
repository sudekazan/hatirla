"""Mobil uygulamanın gönderdiği oturum biçimi sunucu şemasına uyar."""

from pathlib import Path

from app.api.schemas import SessionUpload

FIXTURE = Path(__file__).resolve().parents[2] / "mobile/test/fixtures/session_upload_v1.json"


def test_mobile_fixture_is_valid_session_upload():
    payload = SessionUpload.model_validate_json(FIXTURE.read_text(encoding="utf-8"))
    assert payload.session_index == 0
    assert payload.calibration is not None
    assert payload.task_runs[0].task == "calibration"
    assert len(payload.task_runs[0].trials) == 2


DAILY_FIXTURE = FIXTURE.with_name("session_upload_daily_v1.json")


def test_daily_fixture_is_valid_session_upload():
    payload = SessionUpload.model_validate_json(DAILY_FIXTURE.read_text(encoding="utf-8"))
    assert payload.session_index == 3
    flanker, *runs = payload.task_runs
    assert flanker.task == "flanker" and flanker.set_id == "v1-s03-flanker"
    assert flanker.trials[1].stimulus == {"target": "right", "congruent": False, "iti_ms": 650}
    assert [r.task for r in runs] == ["choice_rt", "choice_rt"]
    assert [(r.interrupted, r.restarted) for r in runs] == [(True, False), (False, True)]
    assert all(r.set_id == "v1-s03-choice_rt" for r in runs)
    trials = runs[1].trials
    assert [t.phase for t in trials] == ["warmup", "test", "test"]
    assert trials[0].response == {"side": "left"}
    assert trials[1].correct is False
    assert trials[2].timed_out is True and trials[2].rt_ms is None


FULL_FIXTURE = FIXTURE.with_name("session_upload_full_v1.json")


def test_full_daily_fixture_is_valid():
    payload = SessionUpload.model_validate_json(FULL_FIXTURE.read_text(encoding="utf-8"))
    assert [r.task for r in payload.task_runs] == [
        "object_location",
        "flanker",
        "choice_rt",
        "spatial_span",
    ]
    ol, *_, span = payload.task_runs
    assert [t.phase for t in ol.trials] == [
        "delayed_recall",
        "delayed_recall",
        "study",
        "immediate_recall",
    ]
    assert ol.trials[0].response == {"cell": 1}
    assert ol.trials[2].response is None and ol.trials[2].correct is None
    assert span.trials[0].stimulus == {"sequence": [0, 1], "length": 2}
    assert span.trials[1].response == {"taps": [3]} and span.trials[1].timed_out is True
