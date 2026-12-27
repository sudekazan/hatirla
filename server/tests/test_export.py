import csv
import io
import json
import zipfile
from datetime import UTC, datetime

import pytest
from sqlalchemy import func, select

from analysis.metrics import participant_metrics
from app.models import AuditLog, Participant, StudySession, TaskRun, Trial
from app.services import export
from app.services.progress import panel_today
from app.services.report import load_for_report, to_session_rows
from tests.factories import add_device, add_participant, add_user, trial_payload
from tests.panel_helpers import csrf_from, login_as
from tests.report_helpers import add_demo, choice_run, timeout_trial, upload

URL = "/panel/disa-aktar"
NOW = datetime(2027, 3, 1, 22, 30, tzinfo=UTC)  # İstanbul'da 2 Mart


def _open(content: bytes) -> dict[str, str]:
    with zipfile.ZipFile(io.BytesIO(content)) as z:
        assert z.testzip() is None
        return {name: z.read(name).decode("utf-8") for name in z.namelist()}


def _rows(files: dict[str, str], name: str) -> list[dict[str, str]]:
    return list(csv.DictReader(io.StringIO(files[name])))


def _real(db, user, **kw) -> Participant:
    p = add_participant(db, user, code="K7M4QX", **kw)
    upload(db, add_device(db, p), 1, [choice_run([trial_payload(0), timeout_trial(1), trial_payload(3)])])
    return p


@pytest.fixture
def user(db):
    return add_user(db, role="admin", email="admin@example.org")


def test_zip_contents(db, user):
    _real(db, user)
    add_demo(db, user, 2)
    files = _open(export.build_export(db, include_demo=True, now=NOW))
    assert set(files) == {*export.COLUMNS, "OKUBENI.txt"} and len(files) == 7
    for name, columns in export.COLUMNS.items():
        assert next(csv.reader(io.StringIO(files[name]))) == list(columns)
        for column in columns:
            assert column in files["OKUBENI.txt"], f"{name}: {column} açıklanmamış"

    def count(model):
        return db.scalar(select(func.count()).select_from(model))

    assert len(_rows(files, "participants.csv")) == 2
    assert len(_rows(files, "sessions.csv")) == count(StudySession) == 17
    assert len(_rows(files, "task_runs.csv")) == count(TaskRun)
    assert len(_rows(files, "trials.csv")) == count(Trial)
    assert len(_rows(files, "session_metrics.csv")) == 16
    assert len(_rows(files, "participant_metrics.csv")) == 2


def test_trial_values_round_trip(db, user):
    _real(db, user)
    files = _open(export.build_export(db, include_demo=True, now=NOW))
    first, timeout, _ = _rows(files, "trials.csv")
    stored = db.scalars(select(Trial).where(Trial.trial_index == 0)).one()
    assert float(first["rt_ms"]) == stored.rt_ms
    assert json.loads(first["stimulus_json"]) == stored.stimulus
    assert json.loads(first["response_json"]) == stored.response
    assert (first["correct"], first["timed_out"]) == ("false", "false")
    assert (first["run_index"], first["session_index"]) == ("0", "1")
    assert (timeout["rt_ms"], timeout["response_json"], timeout["timed_out"]) == ("", "", "true")
    session = _rows(files, "sessions.csv")[0]
    assert session["started_at_utc"] == "2027-02-03T06:00:00+00:00"
    assert (session["device_model"], session["refresh_rate_hz"]) == ("Pixel 7", "")


def test_metrics_match_report(db, user):
    p = add_demo(db, user)
    files = _open(export.build_export(db, include_demo=True, now=NOW))
    load_for_report(db, [p])
    metrics = participant_metrics(to_session_rows(p))
    for row, s in zip(_rows(files, "session_metrics.csv"), metrics.sessions, strict=True):
        assert row["session_index"] == str(s.index)
        if s.flanker is None:
            assert row["flanker_mean_ms"] == ""
            continue
        assert float(row["flanker_mean_ms"]) == s.flanker.rt.mean_ms
        assert float(row["flanker_distractor_ms"]) == s.flanker.distractor_ms
        assert float(row["choice_cv"]) == s.choice.cv
        assert row["immediate_correct"] == str(s.objects.immediate_correct)
        assert row["span_longest"] == str(s.span.longest)
    row = _rows(files, "participant_metrics.csv")[0]
    assert float(row["immediate_slope_linear"]) == metrics.slopes.immediate_linear
    assert float(row["delayed_slope_log"]) == metrics.slopes.delayed_log
    assert float(row["choice_mean_ms_week2"]) == metrics.weekly["choice_mean_ms"][1]
    assert (row["sessions_done"], row["compliance_pct"]) == ("14", "100")


def test_no_secrets(db, user):
    p = _real(db, user, pin_hash="pbkdf2_sha256$gizli-ozet")
    p.creation_form_id = "gizli-form-kimligi"
    db.commit()
    add_demo(db, user)
    db.refresh(p)
    everything = "\n".join(_open(export.build_export(db, include_demo=True, now=NOW)).values())
    secrets = [p.researcher_pin_hash, p.creation_form_id, p.devices[0].token_hash, user.email, str(p.id)]
    for secret in secrets:
        assert secret not in everything
    assert "example.org" not in everything


def test_exclude_demo(db, user):
    _real(db, user)
    demo = add_demo(db, user)
    without = _open(export.build_export(db, include_demo=False, now=NOW))
    assert all(demo.code not in text for text in without.values())
    assert len(_rows(without, "participants.csv")) == 1
    rows = _rows(_open(export.build_export(db, include_demo=True, now=NOW)), "participants.csv")
    assert {r["participant_code"]: r["is_demo"] for r in rows} == {demo.code: "true", "K7M4QX": "false"}


def test_formula_cells_are_escaped(db, user):
    p = _real(db, user)
    p.devices[0].model = "=1+1"
    p.devices[0].os_version = "\t@SUM(A1)"
    db.commit()
    upload(db, p.devices[0], 2, tz_offset_minutes=-180)
    rows = _rows(_open(export.build_export(db, include_demo=True, now=NOW)), "sessions.csv")
    assert rows[0]["device_model"] == "'=1+1"
    assert rows[0]["os_version"] == "'\t@SUM(A1)"
    assert rows[1]["tz_offset_minutes"] == "-180"


def test_export_requires_admin_and_csrf(client, db):
    login_as(client, db)
    assert client.get(URL).status_code == 403
    assert client.post(URL, data={"csrf_token": "x"}).status_code == 403
    assert "/panel/disa-aktar" not in client.get("/panel/").text
    login_as(client, db, role="admin", email="admin@example.org")
    assert client.post(URL, data={"csrf_token": "yanlis"}).status_code == 403
    assert db.scalars(select(AuditLog)).all() == []


def test_export_requires_login(client):
    assert client.get(URL).status_code == 303


def test_export_audit_and_headers(client, db):
    admin = login_as(client, db, role="admin", email="admin@example.org")
    _real(db, admin)
    demo = add_demo(db, admin)
    page = client.get(URL)
    assert "Örnek (simüle) katılımcıları dışarıda bırak" in page.text
    assert " checked" not in page.text
    assert 'href="/panel/disa-aktar"' in client.get("/panel/").text
    r = client.post(URL, data={"csrf_token": csrf_from(page.text), "exclude_demo": "1"})
    assert r.status_code == 200
    assert r.headers["content-type"] == "application/zip"
    assert r.headers["cache-control"] == "no-store"
    name = f"hatirla-veri-{panel_today():%Y%m%d}.zip"
    assert r.headers["content-disposition"] == f'attachment; filename="{name}"'
    assert demo.code not in _open(r.content)["participants.csv"]
    row = db.scalars(select(AuditLog)).one()
    assert (row.action, row.user_id, row.participant_id) == ("export_csv", admin.id, None)
    everyone = client.post(URL, data={"csrf_token": csrf_from(client.get(URL).text)})
    assert demo.code in _open(everyone.content)["participants.csv"]


def test_file_name_uses_istanbul_date():
    assert export.file_name(NOW) == "hatirla-veri-20270302.zip"


def test_empty_database(db):
    files = _open(export.build_export(db, include_demo=True, now=NOW))
    assert all(_rows(files, name) == [] and files[name].strip() for name in export.COLUMNS)
