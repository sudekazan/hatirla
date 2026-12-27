"""Uçtan uca denetim aracı: farkı gerçekten görüyor mu, yanlış veritabanına dokunuyor mu?"""

import copy
import json

import pytest
from sqlalchemy import select, update

from app.models import Participant, StudySession, TaskRun, Trial
from tests.factories import auth, enroll
from tools import e2e


@pytest.fixture
def sent(client, db, tmp_path):
    """Telefonun yaptığını yapar: bütün oturumları gönderir, gönderdiğini dosyaya yazar."""
    e2e.prepare_data(db, tmp_path)
    given = json.loads((tmp_path / "girdi.json").read_text())
    token = enroll(client, given["code"])
    counts = []
    for body in given["sessions"]:
        response = client.post("/api/v1/sessions", json=body, headers=auth(token))
        assert response.status_code == 200, response.text
        counts.append({"index": body["session_index"], "trials": response.json()["trial_count"]})
    (tmp_path / "gonderilen.json").write_text(json.dumps({"sessions": given["sessions"], "counts": counts}))
    return tmp_path


def _rewrite(directory, change) -> None:
    path = directory / "gonderilen.json"
    data = copy.deepcopy(json.loads(path.read_text()))
    change(data)
    path.write_text(json.dumps(data))


def _trial(db, session_index: int, task: str, trial_index: int) -> Trial:
    return db.scalars(
        select(Trial)
        .join(TaskRun)
        .join(StudySession)
        .where(
            StudySession.session_index == session_index,
            TaskRun.task == task,
            Trial.trial_index == trial_index,
        )
        .order_by(Trial.id)
    ).first()


def test_input_has_all_sessions_and_hard_cases(db, tmp_path):
    e2e.prepare_data(db, tmp_path)
    sessions = json.loads((tmp_path / "girdi.json").read_text())["sessions"]
    assert [s["session_index"] for s in sessions] == list(range(16))
    assert any(not s["completed"] for s in sessions)
    assert any(r["interrupted"] for s in sessions for r in s["task_runs"])
    assert any(t["timed_out"] for s in sessions for r in s["task_runs"] for t in r["trials"])


def test_check_passes(client, db, sent, capsys):
    assert e2e.check(client, db, sent) == 0
    trials = db.query(Trial).count()
    assert f"16 oturum, {trials} deneme: fark yok" in capsys.readouterr().out


def test_check_finds_a_lost_trial(client, db, sent, capsys):
    db.delete(_trial(db, 3, "flanker", 7))
    db.commit()
    assert e2e.check(client, db, sent) == 1
    out = capsys.readouterr().out
    assert "Oturum 3, flanker, deneme 7: sunucuda yok" in out


def test_check_finds_a_changed_field(client, db, sent, capsys):
    trial = _trial(db, 4, "choice_rt", 9)
    old = trial.rt_ms
    db.execute(update(Trial).where(Trial.id == trial.id).values(rt_ms=1234.5))
    db.commit()
    assert e2e.check(client, db, sent) == 1
    assert f"Oturum 4, choice_rt, deneme 9: rt_ms telefonda {old}, sunucuda 1234.5" in capsys.readouterr().out


def test_check_finds_a_missing_session(client, db, sent, capsys):
    db.delete(db.scalar(select(StudySession).where(StudySession.session_index == 5)))
    db.commit()
    assert e2e.check(client, db, sent) == 1
    assert "Oturum 5: sunucuda yok" in capsys.readouterr().out


def test_check_finds_what_the_phone_lost(client, db, sent, capsys):
    _rewrite(sent, lambda d: d["sessions"][2]["task_runs"][0]["trials"].pop())
    assert e2e.check(client, db, sent) == 1
    assert "telefonda yok" in capsys.readouterr().out


def test_check_finds_a_wrong_count_on_the_phone_screen(client, db, sent, capsys):
    _rewrite(sent, lambda d: d["counts"][6].update(trials=1))
    assert e2e.check(client, db, sent) == 1
    assert "Oturum 6: telefon ekranında 1 deneme" in capsys.readouterr().out


def test_refuses_other_databases(settings, client, db, tmp_path, monkeypatch, capsys):
    e2e.prepare_data(db, tmp_path)
    monkeypatch.setenv("HATIRLA_DATABASE_URL", settings.database_url)
    monkeypatch.setenv("HATIRLA_SECRET_KEY", "x" * 40)
    out = tmp_path / "yeni"
    for args in (["prepare", "--out", str(out)], ["check", "--dir", str(tmp_path)]):
        assert e2e.main(args) == 2
    assert "e2e" in capsys.readouterr().err
    assert not out.exists()
    assert db.query(Participant).count() == 1


@pytest.mark.parametrize(
    ("name", "allowed"),
    [("hatirla_e2e", True), ("hatirla", False), ("", False), ("e2e", True)],
)
def test_database_name_rule(name, allowed):
    # Sunucu adında "e2e" geçmesi yetmez; veritabanının adına bakılır.
    url = f"postgresql+psycopg://e2e:e2e@e2e.example.org:5432/{name}"
    assert e2e.is_e2e_database(url) is allowed
