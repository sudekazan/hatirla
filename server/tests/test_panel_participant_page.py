import re
from datetime import time

from sqlalchemy import event, func, select

from app.models import AuditLog, Device, Participant, StudySession, TaskRun, Trial
from app.security import hash_pin, verify_pin
from tests.factories import add_device, add_participant, add_session, add_user, auth, enroll
from tests.panel_helpers import csrf_from, login_as

URL = "/panel/katilimci/K7M4QX"


def _post(client, action: str, data: dict | None = None, *, page: str = URL):
    token = csrf_from(client.get("/panel/").text)
    return client.post(f"{page}/{action}", data={"csrf_token": token, **(data or {})})


def _audit_actions(db) -> list[str]:
    return list(db.scalars(select(AuditLog.action).order_by(AuditLog.id)))


def _participant(db, user, **kw) -> Participant:
    return add_participant(db, user, pin_hash=hash_pin("1234"), **kw)


def test_page_shows_info_device_and_sessions(client, db):
    me = login_as(client, db)
    p = _participant(db, me)
    device = add_device(db, p)
    add_session(db, p, device, 0)
    s1 = add_session(db, p, device, 1)
    s1.sleep, s1.fatigue, s1.alone = 4, 2, True
    db.commit()
    html = client.get(URL).text
    for text in ("K7M4QX", "67", "Kadın", "Bilinmiyor", "Pixel 7", "Kurulum", "01.03.2027", "12:00"):
        assert text in html, text
    assert "Cihazı iptal et" in html
    assert client.get("/panel/katilimci/k7m4qx").status_code == 200


def _add_trials(db, session, *per_run: int) -> None:
    for n in per_run:
        run = TaskRun(
            session_id=session.id, task="flanker", set_id="v1-s01-flanker",
            started_at=session.started_at, interrupted=False, restarted=False,
        )
        run.trials = [
            Trial(trial_index=i, phase="test", stimulus={}, timed_out=False) for i in range(n)
        ]
        db.add(run)
    db.commit()


def _session_table(html: str) -> list[list[str]]:
    body = html.split('id="oturumlar"')[1].split("<tbody>")[1].split("</tbody>")[0]
    return [re.findall(r"<td[^>]*>(.*?)</td>", row, re.S) for row in body.split("<tr>")[1:]]


def test_page_shows_trial_counts_and_totals(client, db):
    me = login_as(client, db)
    p = _participant(db, me)
    device = add_device(db, p)
    _add_trials(db, add_session(db, p, device, 0), 5)
    _add_trials(db, add_session(db, p, device, 1), 3, 4)
    add_session(db, p, device, 2)
    html = client.get(URL).text
    assert [row[4] for row in _session_table(html)] == ["5", "7", "0"]
    assert "Toplam: 3 oturum, 12 deneme" in html


def test_trial_counts_do_not_add_queries_per_session(client, db):
    me = login_as(client, db)
    p = _participant(db, me)
    device = add_device(db, p)

    def queries() -> int:
        seen = []
        listener = lambda *a: seen.append(a[2])  # noqa: E731
        event.listen(client.app.state.engine, "before_cursor_execute", listener)
        try:
            assert client.get(URL).status_code == 200
        finally:
            event.remove(client.app.state.engine, "before_cursor_execute", listener)
        return len(seen)

    _add_trials(db, add_session(db, p, device, 0), 1)
    one = queries()
    for i in range(1, 6):
        _add_trials(db, add_session(db, p, device, i), 1, 1)
    assert one > 0
    assert queries() == one


def test_page_without_device(client, db):
    me = login_as(client, db)
    _participant(db, me)
    html = client.get(URL).text
    assert "Etkin cihaz yok. Telefon bu kodla kurulabilir." in html
    assert "Cihazı iptal et" not in html


def test_update_settings(client, db):
    me = login_as(client, db)
    p = _participant(db, me)
    r = _post(client, "ayarlar", {"daily_time": "09:30", "group": "hbb", "moca": "24"})
    assert r.status_code == 303
    assert r.headers["location"] == URL
    db.refresh(p)
    assert (p.daily_time, p.group, p.moca_total) == (time(9, 30), "hbb", 24)
    assert "Ayarlar kaydedildi." in client.get(URL).text
    assert _audit_actions(db) == ["update_participant"]

    assert _post(client, "ayarlar", {"daily_time": "", "group": "hbb", "moca": ""}).status_code == 303
    db.refresh(p)
    assert p.daily_time == time(9, 30)
    assert p.moca_total is None

    r = _post(client, "ayarlar", {"daily_time": "25:00", "group": "hbb", "moca": ""})
    assert r.status_code == 400
    assert "Saat SS:DD biçiminde olmalı." in r.text
    r = _post(client, "ayarlar", {"daily_time": "", "group": "hbb", "moca": "40"})
    assert r.status_code == 400
    assert "MoCA puanı 0 ile 30 arasında olmalı." in r.text
    db.refresh(p)
    assert p.daily_time == time(9, 30)
    assert len(_audit_actions(db)) == 2


def test_revoke_device_allows_reenroll(client, db):
    me = login_as(client, db)
    p = _participant(db, me)
    device = add_device(db, p)
    r = _post(client, "cihaz-iptal")
    assert r.status_code == 303
    db.refresh(device)
    assert device.revoked_at is not None
    assert _audit_actions(db) == ["revoke_device"]
    enroll(client, "K7M4QX")
    # Cihaz yokken yeniden iptal: kayıt eklenmez.
    db.query(Device).update({Device.revoked_at: func.now()})
    db.commit()
    assert _post(client, "cihaz-iptal").status_code == 303
    assert _audit_actions(db) == ["revoke_device"]


def test_withdraw_needs_confirmation(client, db):
    me = login_as(client, db)
    p = _participant(db, me)
    token = enroll(client, "K7M4QX")
    r = _post(client, "geri-cek")
    assert r.status_code == 400
    assert "onaylayın" in r.text
    db.refresh(p)
    assert p.status == "enrolled"

    assert _post(client, "geri-cek", {"onay": "1"}).status_code == 303
    db.refresh(p)
    assert p.status == "withdrawn"
    assert _audit_actions(db) == ["withdraw_participant"]
    html = client.get(URL).text
    assert "Katılımcı geri çekildi." in html
    assert 'action="/panel/katilimci/K7M4QX/ayarlar"' not in html
    assert 'action="/panel/katilimci/K7M4QX/geri-cek"' not in html
    for action, data in (("ayarlar", {"daily_time": "", "group": "hbb", "moca": ""}), ("geri-cek", {"onay": "1"})):
        r = _post(client, action, data)
        assert r.status_code == 400
        assert "Geri çekilen katılımcıda bu işlem yapılamaz." in r.text
    me_json = client.get("/api/v1/me", headers=auth(token)).json()
    assert me_json["participant_settings"]["status"] == "withdrawn"


def test_reset_pin_invalidates_old_pin(client, db):
    me = login_as(client, db)
    p = _participant(db, me)
    r = _post(client, "pin")
    assert r.status_code == 200
    assert "no-store" in r.headers["cache-control"]
    pin = re.search(r'<p class="pin"[^>]*>(\d{4})</p>', r.text).group(1)
    db.refresh(p)
    assert verify_pin(pin, p.researcher_pin_hash)
    if pin != "1234":
        assert not verify_pin("1234", p.researcher_pin_hash)
    assert _audit_actions(db) == ["reset_pin"]
    row = db.scalar(select(AuditLog))
    assert pin not in f"{row.participant_code}{row.action}"


def test_delete_requires_admin(client, db):
    me = login_as(client, db)
    _participant(db, me)
    assert "Silmek için katılımcı kodunu yazın" not in client.get(URL).text
    r = _post(client, "sil", {"onay_kodu": "K7M4QX"})
    assert r.status_code == 403
    assert db.scalar(select(Participant)) is not None


def _full_participant(db, owner):
    from app.models import TaskRun

    p = _participant(db, owner)
    device = add_device(db, p)
    s = add_session(db, p, device, 1)
    run = TaskRun(session_id=s.id, task="choice_rt", set_id="A", started_at=s.started_at, interrupted=False, restarted=False)
    run.trials = [Trial(trial_index=0, phase="test", stimulus={"side": "left"}, correct=True, timed_out=False)]
    db.add(run)
    db.commit()
    return p


def test_delete_accepts_code_in_any_case(client, db):
    owner = add_user(db)
    _full_participant(db, owner)
    login_as(client, db, role="admin", email="admin@example.org")
    assert "Silmek için katılımcı kodunu yazın" in client.get(URL).text
    r = _post(client, "sil", {"onay_kodu": " k7m4qx "})
    assert r.status_code == 303
    assert r.headers["location"] == "/panel/"
    assert "K7M4QX kalıcı olarak silindi." in client.get("/panel/").text
    for model in (Participant, Device, StudySession, Trial):
        assert db.scalar(select(func.count()).select_from(model)) == 0, model
    row = db.scalar(select(AuditLog))
    assert row.action == "delete_participant"
    assert row.participant_code == "K7M4QX"
    assert row.participant_id is None


def test_delete_with_wrong_code_deletes_nothing(client, db):
    owner = add_user(db)
    _participant(db, owner)
    login_as(client, db, role="admin", email="admin@example.org")
    r = _post(client, "sil", {"onay_kodu": "TEST01"})
    assert r.status_code == 400
    assert "Kod eşleşmedi; hiçbir şey silinmedi." in r.text
    assert db.scalar(select(Participant)) is not None
    assert _audit_actions(db) == []


def test_other_clinicians_participant_is_404_everywhere(client, db):
    other = add_user(db, email="diger@example.org")
    p = _participant(db, other)
    add_device(db, p)
    login_as(client, db)
    assert client.get(URL).status_code == 404
    posts = {
        "ayarlar": {"daily_time": "08:00", "group": "hbb", "moca": "20"},
        "cihaz-iptal": {},
        "geri-cek": {"onay": "1"},
        "pin": {},
        "sil": {"onay_kodu": "K7M4QX"},
    }
    for action, data in posts.items():
        assert _post(client, action, data).status_code == 404, action
    db.refresh(p)
    assert (p.status, p.group, p.moca_total, p.daily_time) == ("enrolled", "bilinmiyor", None, None)
    assert verify_pin("1234", p.researcher_pin_hash)
    assert db.scalar(select(Device)).revoked_at is None
    assert _audit_actions(db) == []


def test_unknown_code_is_404(client, db):
    login_as(client, db)
    r = client.get("/panel/katilimci/ZZZZZZ")
    assert r.status_code == 404
    assert r.headers["content-type"].startswith("text/html")
    assert "Katılımcı bulunamadı." in r.text


def test_post_without_csrf_rejected(client, db):
    me = login_as(client, db)
    p = _participant(db, me)
    r = client.post(f"{URL}/ayarlar", data={"daily_time": "08:00", "group": "hbb", "moca": ""})
    assert r.status_code == 403
    db.refresh(p)
    assert p.group == "bilinmiyor"


def test_pin_copy_says_phone_switches_on_next_connection(client, db):
    me = login_as(client, db)
    _participant(db, me)
    page = client.get(URL).text
    assert "hemen geçersiz" not in page
    assert "Telefon yeni PIN'e bir sonraki bağlantıda geçer." in page
    r = _post(client, "pin")
    assert "Telefon yeni PIN'e bir sonraki bağlantıda geçer." in r.text
    assert "Eski PIN artık geçersiz" not in r.text
