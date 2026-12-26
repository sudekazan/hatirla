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
