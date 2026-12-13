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
