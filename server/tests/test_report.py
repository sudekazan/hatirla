import re
from datetime import timedelta

import pytest
from sqlalchemy import event, select

from analysis.metrics import participant_metrics
from app.models import AuditLog
from app.panel.common import format_number, format_percent
from app.services.report import load_for_report, to_session_rows
from tests.factories import add_device, add_participant, add_session, add_user, trial_payload
from tests.panel_helpers import csrf_from, login_as
from tests.report_helpers import (
    DEMO_LABEL,
    SECTIONS,
    WARNING,
    add_demo,
    choice_run,
    timeout_trial,
    upload,
    visible_text,
)

NO_DAILY = "Rapor için en az bir günlük oturum gerekir."
URL = "/panel/katilimci/K7M4QX/rapor"


def _actions(db):
    return list(db.scalars(select(AuditLog.action)))


def test_number_formats():
    assert format_number(0.3149, 2, True) == "+0,31"
    assert format_number(-0.3149, 2, True) == "−0,31"
    assert format_number(-0.001, 2, True) == "0,00"
    assert format_number(639.6) == "640"
    assert format_percent(0.966) == "%97"
    assert format_percent(0.0) == "%0"
    for empty in (None, float("nan"), float("inf")):
        assert format_number(empty, 2) == "—"
        assert format_percent(empty) == "—"


def test_report_shows_sections_and_warning(client, db):
    p = add_demo(db, login_as(client, db))
    html = client.get(f"/panel/katilimci/{p.code}/rapor").text
    text = visible_text(html)
    assert WARNING in text
    positions = [text.index(s) for s in SECTIONS]
    assert positions == sorted(positions)
    assert "14/14 oturum (uyum %100)" in text
    assert "68 yaş" in text and "Kadın" in text and "8 yıl eğitim" in text
    assert text.count(DEMO_LABEL) == 1
    images = re.findall(r'<img[^>]*src="data:image/svg\+xml;base64,[^"]+"[^>]*alt="([^"]+)"', html)
    assert len(images) == 4 and all(images)
    for banned in ("HBB", "MoCA", "normal", "risk", "Bilinmiyor"):
        assert banned.lower() not in text.lower(), banned


def test_participant_page_links_to_report(client, db):
    add_participant(db, login_as(client, db))
    assert 'href="/panel/katilimci/K7M4QX/rapor"' in client.get("/panel/katilimci/K7M4QX").text


def test_report_values_match_metrics(client, db):
    p = add_demo(db, login_as(client, db))
    load_for_report(db, [p])
    m = participant_metrics(to_session_rows(p))
    text = visible_text(client.get(f"/panel/katilimci/{p.code}/rapor").text)
    assert f"{format_number(m.slopes.immediate_linear, 2, True)} doğru/oturum" in text
    assert f"{format_number(m.slopes.delayed_linear, 2, True)} doğru/oturum" in text
    first = m.sessions[0].flanker
    row = f"1 {format_percent(first.rt.accuracy)} {format_number(first.rt.mean_ms)} {format_number(first.rt.sd_ms)}"
    assert row in text


@pytest.mark.parametrize("indices", [(), (0,), (1,)])
def test_report_with_little_data(client, db, indices):
    p = add_participant(db, login_as(client, db))
    if indices:
        device = add_device(db, p)
        for i in indices:
            upload(db, device, i)
    r = client.get(URL)
    assert r.status_code == 200
    text = visible_text(r.text)
    assert WARNING in text
    if indices == (1,):
        assert NO_DAILY not in text
        assert "Anlık öğrenme eğimi —" in text
    else:
        assert NO_DAILY in text
        assert "data:image" not in r.text


def test_session_row_without_any_task(client, db):
    p = add_participant(db, login_as(client, db))
    add_session(db, p, add_device(db, p), 1, completed=False)
    assert client.get(URL).status_code == 200


def test_report_never_shows_nan(client, db):
    p = add_participant(db, login_as(client, db))
    upload(db, add_device(db, p), 1, [choice_run([timeout_trial(i) for i in range(24)])])
    text = visible_text(client.get(URL).text)
    assert not re.search(r"\b(nan|none|inf)\b", text, re.I)
    assert "1 %0 — — — 24" in text


def test_interrupted_task_shows_dash(client, db):
    p = add_participant(db, login_as(client, db))
    cut = choice_run([trial_payload(i) for i in range(5)], interrupted=True)
    upload(db, add_device(db, p), 1, [cut, {**cut, "restarted": True}])
    load_for_report(db, [p])
    assert participant_metrics(to_session_rows(p)).sessions[0].choice is None
    html = client.get(URL).text
    context = html[html.index("Bağlam") :]
    cells = re.findall(r"<td[^>]*>\s*(.*?)\s*</td>", context[: context.index("</table>")])
    assert cells[0] == "1" and cells[6] == "2"


def test_missed_days_and_help_are_listed(client, db):
    user = login_as(client, db)
    html = client.get(f"/panel/katilimci/{add_demo(db, user, 2).code}/rapor").text
    text = visible_text(html)
    assert "Kaçırılan gün: 4" in text
    text = visible_text(client.get(f"/panel/katilimci/{add_demo(db, user, 1).code}/rapor").text)
    assert "Yardım alınan oturum: 1" in text


def test_calibration_is_shown(client, db):
    p = add_demo(db, login_as(client, db))
    load_for_report(db, [p])
    setup = min(p.sessions, key=lambda s: s.session_index)
    text = visible_text(client.get(f"/panel/katilimci/{p.code}/rapor").text)
    assert f"{format_number(setup.calibration.refresh_rate_hz, 1)} Hz" in text
    assert re.search(r"Basit tepki süresi \d{3} ms", text)
    assert "Örnek telefon (simüle)" in text


def test_report_uses_last_session_device(client, db):
    p = add_participant(db, login_as(client, db))
    old = add_device(db, p, revoked=True)
    old.model = "Eski telefon"
    new = add_device(db, p)
    new.model = "Yeni telefon"
    db.commit()
    upload(db, old, 1)
    assert "Eski telefon" in visible_text(client.get(URL).text)
    upload(db, new, 2)
    assert "Yeni telefon" in visible_text(client.get(URL).text)


def test_report_writes_audit(client, db):
    p = add_participant(db, login_as(client, db))
    r = client.get(URL)
    assert r.headers["cache-control"] == "no-store"
    row = db.scalars(select(AuditLog)).one()
    assert (row.action, row.participant_code) == ("view_report", p.code)


def test_other_clinician_gets_404_without_audit(client, db):
    add_participant(db, add_user(db, email="diger@example.org"))
    login_as(client, db)
    assert client.get(URL).status_code == 404
    assert _actions(db) == []
    login_as(client, db, role="admin", email="admin@example.org")
    assert client.get(URL).status_code == 200


def test_report_requires_login(client, db):
    add_participant(db, add_user(db))
    assert client.get(URL).status_code == 303


def test_real_participant_has_no_demo_label(client, db):
    p = add_participant(db, login_as(client, db))
    upload(db, add_device(db, p), 1)
    assert "simüle" not in client.get(URL).text


def test_report_query_count_is_constant(client, db):
    user = login_as(client, db)
    counts = []
    for code, n in (("K7M4QX", 3), ("TEST01", 15)):
        p = add_participant(db, user, code=code)
        device = add_device(db, p)
        for i in range(1, n + 1):
            upload(db, device, i)
        queries = []

        def on_query(conn, cursor, statement, *args):
            queries.append(statement)

        engine = client.app.state.engine
        event.listen(engine, "before_cursor_execute", on_query)
        assert client.get(f"/panel/katilimci/{code}/rapor").status_code == 200
        event.remove(engine, "before_cursor_execute", on_query)
        counts.append(len(queries))
    assert counts[0] == counts[1]


def test_first_and_last_dates(client, db):
    p = add_demo(db, login_as(client, db))
    days = sorted(s.local_date for s in p.sessions if 1 <= s.session_index <= 14)
    assert days[-1] - days[0] == timedelta(days=13)
    text = visible_text(client.get(f"/panel/katilimci/{p.code}/rapor").text)
    assert f"{days[0]:%d.%m.%Y} – {days[-1]:%d.%m.%Y}" in text


# --- Son incelemede bulunan durumlar ---


def _span_trial(index: int, stimulus: dict) -> dict:
    return {**trial_payload(index), "stimulus": stimulus, "response": {"taps": [1, 2]}, "correct": True}


@pytest.mark.parametrize(
    "runs",
    [
        [{**choice_run([_span_trial(0, s)]), "task": "spatial_span"}]
        for s in ({"sequence": [1, 2]}, {"length": None}, {"length": "üç"}, {"length": True}, {})
    ]
    + [
        [choice_run([{**trial_payload(1), "rt_ms": 1e200}, {**trial_payload(3), "rt_ms": rt}])]
        for rt in (1e200, 1e308, 450.0)
    ],
)
def test_odd_upload_does_not_break_outputs(client, db, runs):
    p = add_participant(db, login_as(client, db, role="admin"))
    upload(db, add_device(db, p), 1, runs)
    page = client.get(URL)
    assert page.status_code == 200
    assert not re.search(r"\b(nan|none|inf)\b", visible_text(page.text), re.I)
    assert client.get(f"{URL}.pdf").status_code == 200
    export = client.post("/panel/disa-aktar", data={"csrf_token": csrf_from(client.get("/panel/disa-aktar").text)})
    assert export.status_code == 200


def _context_cells(html: str) -> list[str]:
    context = html[html.index("Oturumların koşulları") :]
    return re.findall(r"<td[^>]*>\s*(.*?)\s*</td>", context[: context.index("</table>")])


def test_unfinished_run_counts_as_interrupted(client, db):
    """Uygulama görev ortasında kapatılırsa kayıt açık kalır: bitişi yok, kesildi işareti de yok."""
    p = add_participant(db, login_as(client, db))
    open_run = {**choice_run([trial_payload(0)]), "ended_at": None}
    upload(db, add_device(db, p), 1, [open_run], completed=False, ended_at=None)
    html = client.get(URL).text
    cells = _context_cells(html)
    assert cells[0] == "1 (yarım)" and cells[6] == "1"
    assert "Kesilen görev kaydı: 1" in visible_text(html)
    load_for_report(db, [p])
    assert participant_metrics(to_session_rows(p)).sessions[0].interrupted_runs == 1


CALIBRATION = {
    "refresh_rate_hz": 120.0,
    "frame_interval_mean_ms": 8.33,
    "frame_interval_sd_ms": 0.2,
    "frame_interval_max_ms": 9.0,
    "frames_measured": 240,
}


def test_calibration_of_previous_phone_is_named(client, db):
    p = add_participant(db, login_as(client, db))
    old = add_device(db, p, revoked=True)
    old.model = "Eski telefon"
    new = add_device(db, p)
    new.model = "Yeni telefon"
    db.commit()
    upload(db, old, 0, calibration=CALIBRATION)
    upload(db, old, 1)
    note = "Kalibrasyon önceki telefonda yapıldı: Eski telefon."
    assert note not in visible_text(client.get(URL).text)
    upload(db, new, 2)
    text = visible_text(client.get(URL).text)
    assert "120,0 Hz" in text and note in text


def test_delayed_recall_after_restudy_is_noted(client, db):
    p = add_participant(db, login_as(client, db))
    device = add_device(db, p)

    def objects(phases, **flags):
        trials = [
            {**trial_payload(i, phase), "stimulus": {"object": "elma", "cell": i}} for i, phase in enumerate(phases)
        ]
        return {**choice_run(trials, **flags), "task": "object_location"}

    full = ["delayed_recall", "study", "immediate_recall"]
    before_study = objects(["delayed_recall"], interrupted=True)
    after_study = objects(["delayed_recall", "study"], interrupted=True)
    upload(db, device, 1, [before_study, objects(full, restarted=True)])
    note = "nesneler o gün yeniden gösterildikten sonra"
    assert note not in visible_text(client.get(URL).text)
    upload(db, device, 2, [after_study, objects(full, restarted=True)])
    upload(db, device, 3, [after_study, objects(full, restarted=True)])
    text = visible_text(client.get(URL).text)
    assert note in text and "Oturum 2, 3:" in text
