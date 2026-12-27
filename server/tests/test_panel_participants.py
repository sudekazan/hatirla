from datetime import timedelta

from app.services.progress import panel_today
from tests.factories import add_device, add_participant, add_session
from tests.panel_helpers import login_as


def _with_sessions(db, p, days_ago_by_index, *, completed=True):
    device = add_device(db, p)
    today = panel_today()
    for index, days_ago in days_ago_by_index.items():
        add_session(db, p, device, index, local_date=today - timedelta(days=days_ago), completed=completed)
    return today


def test_clinician_sees_only_own_participants(client, db):
    from tests.factories import add_user

    other = add_user(db, email="diger@example.org")
    add_participant(db, other, code="TEST01")
    me = login_as(client, db)
    add_participant(db, me, code="K7M4QX")
    html = client.get("/panel/").text
    assert "K7M4QX" in html
    assert "TEST01" not in html
    assert "Oluşturan" not in html


def test_admin_sees_all_with_creator(client, db):
    from tests.factories import add_user

    a = add_user(db, email="bir@example.org")
    b = add_user(db, email="iki@example.org")
    add_participant(db, a, code="K7M4QX")
    add_participant(db, b, code="TEST01")
    login_as(client, db, role="admin", email="admin@example.org")
    html = client.get("/panel/").text
    for text in ("K7M4QX", "TEST01", "bir@example.org", "iki@example.org", "Oluşturan"):
        assert text in html


def test_list_shows_progress_and_compliance(client, db):
    me = login_as(client, db)
    p = add_participant(db, me, code="K7M4QX", status="active")
    today = _with_sessions(db, p, {1: 2, 2: 1, 3: 0})
    p.session1_date = today - timedelta(days=2)
    db.commit()
    add_participant(db, me, code="TEST01")
    html = client.get("/panel/").text
    assert "3/14" in html
    assert "%100" in html
    assert "0/14" in html
    assert "—" in html


def test_missing_row_is_flagged(client, db):
    me = login_as(client, db)
    late = add_participant(db, me, code="K7M4QX", status="active")
    _with_sessions(db, late, {1: 3})
    fine = add_participant(db, me, code="TEST01", status="active")
    _with_sessions(db, fine, {1: 1})
    html = client.get("/panel/").text
    assert html.count("2 gündür oturum yok") == 1
    assert "En az 2 gündür oturum yok" in html
    row = html[html.index("K7M4QX") - 400 : html.index("K7M4QX")]
    assert "isaretli" in row


def test_empty_list_shows_call_to_action(client, db):
    login_as(client, db)
    html = client.get("/panel/").text
    assert "Henüz katılımcı yok." in html
    assert 'href="/panel/katilimci/yeni"' in html


def test_header_shows_nav_for_role(client, db):
    login_as(client, db)
    html = client.get("/panel/").text
    assert "Katılımcılar" in html
    assert 'href="/panel/kullanicilar"' not in html
    login_as(client, db, role="admin", email="admin@example.org")
    assert 'href="/panel/kullanicilar"' in client.get("/panel/").text


def test_panel_http_errors_are_html(app, client, db):
    from fastapi import Depends

    from app.panel.auth import require_admin

    @app.get("/panel/yonetici-deneme")
    def admin_only(user=Depends(require_admin)):
        return {}

    login_as(client, db)
    r = client.get("/panel/yonetici-deneme")
    assert r.status_code == 403
    assert r.headers["content-type"].startswith("text/html")
    assert "Bu sayfa yalnızca yöneticiler içindir." in r.text
    assert "doktor@example.org" in r.text  # üst şerit
    r = client.get("/panel/boyle-bir-sayfa-yok")
    assert r.status_code == 404
    assert "Aradığınız sayfa bulunamadı." in r.text
    r = client.get("/api/v1/me")
    assert r.status_code == 401
    assert r.headers["content-type"].startswith("application/json")


# --- Yeni katılımcı (Görev 4) ---

import re

import segno
from sqlalchemy import func, select, text

from app.models import AuditLog, Participant
from app.panel.qr import qr_svg
from app.security import verify_pin
from tests.panel_helpers import csrf_from

FORM_ID_RE = re.compile(r'name="form_id" value="([^"]+)"')
NEW_URL = "/panel/katilimci/yeni"


def _new_form(client) -> dict:
    html = client.get(NEW_URL).text
    return {"csrf_token": csrf_from(html), "form_id": FORM_ID_RE.search(html).group(1)}


def _valid(**over) -> dict:
    data = {"age": "70", "sex": "K", "education_years": "8", "group": "bilinmiyor", "moca": ""}
    data.update(over)
    return data


def test_new_participant_form_has_labels(client, db):
    login_as(client, db)
    html = client.get(NEW_URL).text
    for label in ("Yaş", "Cinsiyet", "Eğitim yılı", "Grup", "MoCA puanı"):
        assert re.search(rf"<label[^>]*>\s*{label}", html), label
    form = re.search(r'<form id="katilimci-formu".*?</form>', html, re.S).group(0)
    names = set(re.findall(r'name="([^"]+)"', form))
    assert names == {"csrf_token", "form_id", "age", "sex", "education_years", "group", "moca"}


def test_create_participant_shows_code_qr_and_pin_once(client, db):
    me = login_as(client, db)
    r = client.post(NEW_URL, data={**_new_form(client), **_valid()})
    assert r.status_code == 200
    assert "no-store" in r.headers["cache-control"]
    p = db.scalar(select(Participant))
    assert p.created_by_id == me.id
    assert p.age == 70 and p.sex == "K" and p.education_years == 8
    html = r.text
    assert "Katılımcı oluşturuldu" in html
    assert p.code in html
    assert qr_svg(p.code) in html
    assert "Bu PIN bir daha gösterilmeyecek." in html
    pin = re.search(r'<p class="pin"[^>]*>(\d{4})</p>', html).group(1)
    assert verify_pin(pin, p.researcher_pin_hash)
    row = db.scalar(select(AuditLog))
    assert row.action == "create_participant" and row.participant_code == p.code
    dump = " ".join(str(v) for v in db.execute(text("SELECT * FROM audit_log")).one())
    assert pin not in dump
    assert pin not in r.headers.get("set-cookie", "")


def test_invalid_values_rerender_form(client, db):
    login_as(client, db)
    cases = [
        ({"age": "yetmiş"}, "Yaş bir sayı olmalı."),
        ({"age": "15"}, "Yaş 18 ile 120 arasında olmalı."),
        ({"education_years": "31"}, "Eğitim yılı 0 ile 30 arasında olmalı."),
        ({"moca": "31"}, "MoCA puanı 0 ile 30 arasında olmalı."),
        ({"sex": "X"}, "Cinsiyet seçin."),
    ]
    for over, message in cases:
        r = client.post(NEW_URL, data={**_new_form(client), **_valid(**{"education_years": "12", **over})})
        assert r.status_code == 400, over
        assert r.headers["content-type"].startswith("text/html")
        assert message in r.text, over
        if "education_years" not in over:
            assert 'value="12"' in r.text  # girilen değer korunur
    assert db.scalar(select(Participant)) is None


def test_resubmitting_the_form_creates_one_participant(client, db):
    login_as(client, db)
    data = {**_new_form(client), **_valid()}
    assert client.post(NEW_URL, data=data).status_code == 200
    r = client.post(NEW_URL, data=data)
    assert r.status_code == 303
    assert r.headers["location"] == "/panel/"
    assert "Bu form zaten gönderildi." in client.get("/panel/").text
    assert len(db.scalars(select(Participant)).all()) == 1


def test_moca_and_group_optional(client, db):
    login_as(client, db)
    data = {**_new_form(client), "age": "70", "sex": "E", "education_years": "5", "moca": ""}
    assert client.post(NEW_URL, data=data).status_code == 200
    p = db.scalar(select(Participant))
    assert p.moca_total is None
    assert p.group == "bilinmiyor"


def test_qr_svg_encodes_only_code():
    expected = segno.make_qr("K7M4QX", error="m").svg_inline(scale=8, border=4, omitsize=True)
    assert qr_svg("K7M4QX") == expected
    assert qr_svg("K7M4QX").startswith("<svg")


def test_qr_is_a_regular_qr_code_not_micro():
    # Telefondaki okuyucu yalnızca normal QR'ı (BarcodeFormat.qrCode) okur; Micro QR okunmaz.
    svg = qr_svg("K7M4QX")
    m = re.search(r'viewBox="0 0 (\d+) (\d+)"', svg)
    assert m, "SVG ölçeklenebilmeli (viewBox)"
    modules = int(m.group(1)) // 8 - 2 * 4
    assert modules >= 21  # QR sürüm 1 en az 21x21; Micro QR en çok 17x17


def test_double_click_creates_one_participant(client, db):
    # Çift tıklama: iki istek de ilk cevaptan önceki çerezle gelir.
    login_as(client, db)
    data = {**_new_form(client), **_valid()}
    saved = dict(client.cookies)
    assert client.post(NEW_URL, data=data).status_code == 200
    client.cookies.clear()
    for k, v in saved.items():
        client.cookies.set(k, v, path="/panel")
    r = client.post(NEW_URL, data=data)
    assert r.status_code == 303
    assert len(db.scalars(select(Participant)).all()) == 1
    assert db.scalar(select(func.count()).select_from(AuditLog)) == 1


def test_missing_flag_says_at_least(client, db):
    me = login_as(client, db)
    late = add_participant(db, me, code="K7M4QX", status="active")
    _with_sessions(db, late, {1: 10})
    html = client.get("/panel/").text
    assert "En az 2 gündür oturum yok" in html


DEMO_LABEL = "Örnek (simüle) veri"


def test_demo_label_in_list_and_page(client, db):
    me = login_as(client, db)
    add_participant(db, me, code="K7M4QX", is_demo=True)
    add_participant(db, me, code="TEST01")
    html = client.get("/panel/").text
    assert html.count(DEMO_LABEL) == 1
    row = html[html.index("/panel/katilimci/K7M4QX") :]
    assert DEMO_LABEL in row[: row.index("</tr>")]
    assert client.get("/panel/katilimci/K7M4QX").text.count(DEMO_LABEL) == 1
    assert DEMO_LABEL not in client.get("/panel/katilimci/TEST01").text


def test_new_participant_form_cannot_set_demo(client, db):
    login_as(client, db)
    r = client.post(NEW_URL, data={**_new_form(client), **_valid(), "is_demo": "1"})
    assert r.status_code == 200
    assert db.scalars(select(Participant)).one().is_demo is False
