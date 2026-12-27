"""Uçtan uca test: uygulamanın gerçek veri katmanı, gerçek sunucu ve gerçek veritabanı.

`mobile/e2e/calistir.sh` sırayla şunları yapar:
1. `prepare`: veritabanını sıfırlar; katılımcıyı ve 16 oturumluk simüle veriyi hazırlar (`girdi.json`).
2. Dart testi oturumları uygulamanın kendi deposundan gönderir, gönderdiğini `gonderilen.json`'a yazar.
3. `check`: girdiyi, telefondakini ve sunucudakini alan alan karşılaştırır; paneli, PDF'i ve
   dışa aktarımı açar.

`prepare` veritabanındaki her şeyi siler. Bu yüzden iki komut da yalnızca adında "e2e" geçen bir
veritabanında çalışır.
"""

import argparse
import json
import re
import sys
import zipfile
from datetime import date, timedelta
from pathlib import Path
from typing import Any

from alembic import command
from alembic.config import Config
from sqlalchemy import select, text
from sqlalchemy.engine import make_url
from sqlalchemy.orm import Session, sessionmaker

from analysis.simulate import DEMO_PROFILES, simulate_sessions
from app.api.schemas import CalibrationIn, SessionUpload, TaskRunIn, TrialIn
from app.config import get_settings
from app.db import make_engine
from app.models import Participant, StudySession
from app.services.participants import create_participant
from app.services.users import create_user
from tools.generate_stimuli import generate

SERVER_DIR = Path(__file__).resolve().parent.parent
MAX_PRINTED = 50
INPUT, SENT = "girdi.json", "gonderilen.json"
# Yalnızca bu geçici veritabanındaki yönetici; gerçek bir hesap değildir.
ADMIN_EMAIL, ADMIN_PASSWORD = "e2e@example.org", "yalnizca-e2e-testi"
# Gün kaçıran, görevi kesilen ve bir oturumu yarım bırakan profil: en çok özel durum bunda.
PROFILE = DEMO_PROFILES[2]


def is_e2e_database(url: str) -> bool:
    return "e2e" in (make_url(url).database or "")


# --- Hazırlık ---


def prepare_data(db: Session, out: Path) -> None:
    admin = create_user(db, email=ADMIN_EMAIL, password=ADMIN_PASSWORD, role="admin")
    participant, _ = create_participant(
        db, created_by=admin, age=PROFILE.age, sex=PROFILE.sex, education_years=PROFILE.education_years
    )
    sessions = simulate_sessions(PROFILE, generate(), last_date=date.today() - timedelta(days=1))
    out.mkdir(parents=True, exist_ok=True)
    (out / INPUT).write_text(json.dumps({"code": participant.code, "sessions": sessions}, ensure_ascii=False))


def _reset_schema(engine, url: str) -> None:
    with engine.begin() as connection:
        connection.execute(text("DROP SCHEMA public CASCADE"))
        connection.execute(text("CREATE SCHEMA public"))
    config = Config(str(SERVER_DIR / "alembic.ini"))
    config.set_main_option("script_location", str(SERVER_DIR / "migrations"))
    config.set_main_option("sqlalchemy.url", url.replace("%", "%%"))
    command.upgrade(config, "head")


# --- Karşılaştırma ---


def _normal(body: dict) -> dict[str, Any]:
    """Saat biçimi ve tam/ondalık sayı farkı gider; değerler kalır."""
    return SessionUpload.model_validate(body).model_dump(exclude={"id", "daily_time"})


def _stored(session: StudySession) -> dict[str, Any]:
    """Sunucudaki oturum, `SessionUpload` alanlarıyla."""

    def fields(row, model, **rest) -> dict:
        return {name: getattr(row, name) for name in model.model_fields if hasattr(row, name)} | rest

    runs = [
        fields(
            run,
            TaskRunIn,
            trials=[fields(t, TrialIn, index=t.trial_index) for t in run.trials],
        )
        for run in session.task_runs
    ]
    calibration = fields(session.calibration, CalibrationIn) if session.calibration else None
    return fields(session, SessionUpload, calibration=calibration, task_runs=runs)


def _field_differences(where: str, a: dict, b: dict, names: tuple[str, str]) -> list[str]:
    return [
        f"{where}: {key} {names[0]} {a[key]}, {names[1]} {b[key]}"
        for key in a
        if key not in ("task_runs", "trials") and a[key] != b[key]
    ]


def _differences(first: dict[int, dict], second: dict[int, dict], names: tuple[str, str]) -> list[str]:
    """İki oturum kümesi arasındaki bütün farklar; `names` "telefonda" gibi yer adlarıdır."""
    out = []
    for index in sorted(first.keys() | second.keys()):
        where = f"Oturum {index}"
        if index not in first or index not in second:
            out.append(f"{where}: {names[0] if index not in first else names[1]} yok")
            continue
        a, b = first[index], second[index]
        out += _field_differences(where, a, b, names)
        runs = [a["task_runs"], b["task_runs"]]
        if len(runs[0]) != len(runs[1]):
            out.append(f"{where}: görev kaydı {names[0]} {len(runs[0])}, {names[1]} {len(runs[1])}")
            continue
        tasks = [run["task"] for run in runs[0]]
        for n, (run_a, run_b) in enumerate(zip(*runs)):
            again = tasks[:n].count(tasks[n])
            place = f"{where}, {tasks[n]}" + (f" ({again + 1}. kayıt)" if again else "")
            out += _field_differences(place, run_a, run_b, names)
            trials_a, trials_b = ({t["index"]: t for t in run["trials"]} for run in (run_a, run_b))
            for i in sorted(trials_a.keys() | trials_b.keys()):
                if i not in trials_a or i not in trials_b:
                    out.append(f"{place}, deneme {i}: {names[0] if i not in trials_a else names[1]} yok")
                else:
                    out += _field_differences(f"{place}, deneme {i}", trials_a[i], trials_b[i], names)
    return out


def _trials(session: dict) -> int:
    return sum(len(run["trials"]) for run in session["task_runs"])


# --- Panel ---


def _csrf(html: str) -> str:
    return re.search(r'name="csrf_token" value="([^"]+)"', html).group(1)


def _panel_problems(client, code: str, sessions: int, trials: int, directory: Path) -> list[str]:
    """Panel sayfası, rapor, PDF ve dışa aktarım gerçekten açılıyor mu, sayılar tutuyor mu?"""
    from analysis.dataset import DatasetError, read_export  # pandas yalnızca burada gerekir

    login = {"email": ADMIN_EMAIL, "password": ADMIN_PASSWORD, "csrf_token": _csrf(client.get("/panel/giris").text)}
    client.post("/panel/giris", data=login, follow_redirects=False)
    problems = []
    page = client.get(f"/panel/katilimci/{code}")
    if f"Toplam: {sessions} oturum, {trials} deneme" not in page.text:
        problems.append(f"Panel sayfası {sessions} oturum ve {trials} deneme göstermiyor ({page.status_code})")
    if (report := client.get(f"/panel/katilimci/{code}/rapor")).status_code != 200:
        problems.append(f"Rapor açılmadı ({report.status_code})")
    pdf = client.get(f"/panel/katilimci/{code}/rapor.pdf")
    if pdf.status_code != 200 or not pdf.content.startswith(b"%PDF"):
        problems.append(f"PDF üretilmedi ({pdf.status_code})")

    form = {"csrf_token": _csrf(client.get("/panel/disa-aktar").text)}
    export = directory / "disa-aktarim.zip"
    export.write_bytes(client.post("/panel/disa-aktar", data=form).content)
    try:
        with zipfile.ZipFile(export) as archive:
            rows = {name: archive.read(f"{name}.csv").count(b"\n") - 1 for name in ("sessions", "trials")}
        if rows != {"sessions": sessions, "trials": trials}:
            problems.append(f"Dışa aktarımda {rows['sessions']} oturum ve {rows['trials']} deneme var")
        analysed = len(read_export(export).sessions)
        if analysed != sessions - 1:  # kurulum oturumu analize girmez
            problems.append(f"Analiz {analysed} oturum okudu, {sessions - 1} beklenirdi")
    except (zipfile.BadZipFile, DatasetError) as error:
        problems.append(f"Dışa aktarım okunamadı: {error}")
    return problems


def check(client, db: Session, directory: Path) -> int:
    """Farkları yazar; fark yoksa 0, varsa 1 döner."""
    given = json.loads((directory / INPUT).read_text())
    sent = json.loads((directory / SENT).read_text())
    db.expire_all()
    participant = db.scalar(select(Participant).where(Participant.code == given["code"]))
    # Kimlikler birebir aynı olmalı: aynı oturum iki kez gönderilince ikinci bir kayıt açılmaz.
    stored_rows = {str(s.id): s for s in participant.sessions}
    problems = []
    if stored_rows.keys() != {s["id"] for s in sent["sessions"]}:
        problems.append("Telefondaki ve sunucudaki oturum kimlikleri aynı değil")

    source, phone = ({s["session_index"]: _normal(s) for s in part["sessions"]} for part in (given, sent))
    server = {s.session_index: _stored(s) for s in stored_rows.values()}
    problems += _differences(source, phone, ("girdide", "telefonda"))
    problems += _differences(phone, server, ("telefonda", "sunucuda"))
    screen = {c["index"]: c["trials"] for c in sent["counts"]}
    for index, session in server.items():
        if screen.get(index) != _trials(session):
            problems.append(
                f"Oturum {index}: telefon ekranında {screen.get(index)} deneme, sunucuda {_trials(session)}"
            )
    total = sum(_trials(s) for s in phone.values())
    problems += _panel_problems(client, participant.code, len(phone), total, directory)
    for problem in problems[:MAX_PRINTED]:
        print(problem)
    print(f"{len(phone)} oturum, {total} deneme: " + (f"{len(problems)} fark var" if problems else "fark yok"))
    return 1 if problems else 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m tools.e2e", description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("prepare").add_argument("--out", type=Path, required=True)
    commands.add_parser("check").add_argument("--dir", type=Path, required=True)
    args = parser.parse_args(argv)

    get_settings.cache_clear()
    settings = get_settings()
    if not is_e2e_database(settings.database_url):
        print('Hata: veritabanının adında "e2e" geçmeli. Hiçbir şey yapılmadı.', file=sys.stderr)
        return 2
    engine = make_engine(settings.database_url)
    try:
        with sessionmaker(bind=engine, expire_on_commit=False)() as db:
            if args.command == "prepare":
                _reset_schema(engine, settings.database_url)
                prepare_data(db, args.out)
                return 0
            from fastapi.testclient import TestClient  # yalnızca geliştirme ortamında var

            from app.main import create_app

            with TestClient(create_app(settings), base_url="https://testserver") as client:
                return check(client, db, args.dir)
    finally:
        engine.dispose()


if __name__ == "__main__":
    raise SystemExit(main())
