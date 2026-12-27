"""Dışa aktarım ZIP'inin analiz için okunması."""

import io
import subprocess
import sys
import zipfile
from datetime import UTC, datetime
from pathlib import Path

import pytest

from analysis.dataset import DatasetError, read_export
from analysis.metrics import participant_metrics
from app.services import export
from app.services.report import load_for_report, to_session_rows
from tests.factories import add_device, add_participant, add_user
from tests.report_helpers import add_demo, upload

NOW = datetime(2027, 2, 20, 9, 0, tzinfo=UTC)


@pytest.fixture
def user(db):
    return add_user(db, role="admin", email="admin@example.org")


def _save(db, path: Path) -> Path:
    file = path / "hatirla-veri.zip"
    file.write_bytes(export.build_export(db, include_demo=True, now=NOW))
    return file


def test_export_columns_unchanged():
    rt = ["accuracy", "mean_ms", "sd_ms", "cv"]
    counts = ["timeouts", "dropped_fast", "dropped_outlier"]
    assert list(export.COLUMNS["session_metrics.csv"]) == [
        "participant_code", "session_index", "immediate_correct", "delayed_correct", "immediate_rt_ms",
        "delayed_rt_ms", *(f"flanker_{c}" for c in rt), "flanker_distractor_ms", *(f"flanker_{c}" for c in counts),
        *(f"choice_{c}" for c in rt + counts), "span_longest", "span_correct_count", "interrupted_runs",
    ]
    weekly = [
        "immediate_correct", "delayed_correct", "flanker_mean_ms", "flanker_cv", "distractor_ms",
        "choice_mean_ms", "choice_cv", "span_longest",
    ]
    assert list(export.COLUMNS["participant_metrics.csv"]) == [
        "participant_code", "sessions_done", "compliance_pct", "immediate_slope_linear", "immediate_slope_log",
        "delayed_slope_linear", "delayed_slope_log", *(f"{m}_week{w}" for m in weekly for w in (1, 2)),
    ]


def test_read_export(db, user, tmp_path):
    people = [add_demo(db, user, i) for i in range(3)]
    ds = read_export(_save(db, tmp_path), demo=True)
    assert ds.simulated is True
    assert len(ds.participants) == 3 and len(ds.sessions) == 45
    assert ds.sessions.session_index.min() == 1 and ds.sessions.session_index.max() == 15

    first = people[0]
    load_for_report(db, [first])
    row = ds.participants.set_index("participant_code").loc[first.code]
    assert row.immediate_slope_linear == participant_metrics(to_session_rows(first)).slopes.immediate_linear
    assert (row.group, row.age, row.education_years) == ("bilinmiyor", 68, 8)

    session = next(s for s in first.sessions if s.session_index == 4)
    local = session.started_at.astimezone(UTC).hour + session.tz_offset_minutes / 60 + session.started_at.minute / 60
    got = ds.sessions[(ds.sessions.participant_code == first.code) & (ds.sessions.session_index == 4)].iloc[0]
    assert got.start_hour == pytest.approx(local, abs=1 / 60)
    assert (got.sleep, got.fatigue, got.gap_days) == (session.sleep, session.fatigue, session.gap_days)


def test_demo_and_real_never_mix(db, user, tmp_path):
    demo = add_demo(db, user)
    real = add_participant(db, user, code="K7M4QX")
    upload(db, add_device(db, real), 1)
    file = _save(db, tmp_path)
    only_real, only_demo = read_export(file), read_export(file, demo=True)
    assert set(only_real.participants.participant_code) == set(only_real.sessions.participant_code) == {"K7M4QX"}
    assert only_real.simulated is False
    assert set(only_demo.participants.participant_code) == set(only_demo.sessions.participant_code) == {demo.code}


def test_missing_values_are_nan(db, user, tmp_path):
    p = add_participant(db, user, code="K7M4QX")
    upload(db, add_device(db, p), 1, sleep=None)
    ds = read_export(_save(db, tmp_path))
    assert ds.participants.moca_total.isna().all() and ds.participants.immediate_slope_linear.isna().all()
    assert ds.sessions.sleep.isna().all() and len(ds.sessions) == 1


def _zip(**files: str) -> bytes:
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w") as archive:
        for name, text in files.items():
            archive.writestr(name.replace("_csv", ".csv"), text)
    return out.getvalue()


@pytest.mark.parametrize(
    "content",
    [b"merhaba", _zip(), _zip(participants_csv="participant_code\n"), _zip(**{
        f"{n}_csv": "a,b\n1,2\n" for n in ("participants", "sessions", "session_metrics", "participant_metrics")
    })],
    ids=["zip-degil", "bos", "eksik-dosya", "yanlis-sutun"],
)
def test_bad_file(tmp_path, content):
    file = tmp_path / "baska.zip"
    file.write_bytes(content)
    with pytest.raises(DatasetError, match="baska.zip.*dışa aktarım"):
        read_export(file)


def test_missing_file(tmp_path):
    with pytest.raises(DatasetError, match="yok.zip bulunamadı"):
        read_export(tmp_path / "yok.zip")


def test_app_does_not_import_stats():
    """İstatistik kitaplıkları sunucu imajında yoktur."""
    code = (
        "import sys, app.main, app.cli; "
        "print([m for m in ('pandas', 'scipy', 'statsmodels', 'sklearn') if m in sys.modules])"
    )
    root = Path(__file__).parents[1]
    out = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, cwd=root)
    assert out.stdout.strip() == "[]", out.stderr


def _damaged(db, user, tmp_path, *, encrypted: bool) -> Path:
    """Gerçek bir dışa aktarımın bozulmuş kopyası."""
    add_participant(db, user, code="K7M4QX")
    file = _save(db, tmp_path)
    data = bytearray(file.read_bytes())
    with zipfile.ZipFile(file) as archive:
        info = archive.getinfo("participants.csv")
    if encrypted:
        data[data.index(b"PK\x01\x02") + 8] |= 1  # merkezi dizindeki şifre işareti
        data[info.header_offset + 6] |= 1
    else:
        start = info.header_offset + 30 + len(info.filename)
        data[start : start + 4] = b"\xff" * 4
    file.write_bytes(data)
    return file


@pytest.mark.parametrize("encrypted", [False, True])
def test_damaged_or_encrypted_file(db, user, tmp_path, encrypted):
    with pytest.raises(DatasetError, match="dışa aktarım"):
        read_export(_damaged(db, user, tmp_path, encrypted=encrypted))
