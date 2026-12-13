import re
import time

from fastapi import Depends

from app.panel import auth as panel_auth
from app.panel.auth import require_admin
from app.services.users import create_user

PASSWORD = "uzun-bir-parola-123"
CSRF_RE = re.compile(r'name="csrf_token" value="([^"]+)"')


def csrf_from(html: str) -> str:
    m = CSRF_RE.search(html)
    assert m, "sayfada csrf_token yok"
    return m.group(1)


def login(client, email, password):
    page = client.get("/panel/giris")
    return client.post(
        "/panel/giris",
        data={"email": email, "password": password, "csrf_token": csrf_from(page.text)},
    )


def make_user(db, role="clinician", email="doktor@example.org"):
    return create_user(db, email=email, password=PASSWORD, role=role)


def test_login_page_renders(client):
    r = client.get("/panel/giris")
    assert r.status_code == 200
    html = r.text
    assert 'lang="tr"' in html
    assert "<title>Hatırla Paneli</title>" in html
    assert 'name="csrf_token"' in html
    assert re.search(r"<label[^>]*>\s*E-posta\s*</label>", html)
    assert re.search(r"<label[^>]*>\s*Parola\s*</label>", html)
    assert 'autocomplete="current-password"' in html
    assert "/panel/static/panel.css" in html
    assert "disabled" not in html


def test_static_css_served(client):
    r = client.get("/panel/static/panel.css")
    assert r.status_code == 200
    assert "text/css" in r.headers["content-type"]


def test_login_success_sets_secure_cookie(client, db):
    make_user(db)
    r = login(client, "doktor@example.org", PASSWORD)
    assert r.status_code == 303
    assert r.headers["location"] == "/panel/"
    cookie = r.headers["set-cookie"].lower()
    assert cookie.startswith("hatirla_panel=")
    for part in ("secure", "httponly", "samesite=strict", "path=/panel"):
        assert part in cookie, part

    r = client.get("/panel/")
    assert r.status_code == 200
    assert "doktor@example.org" in r.text
    assert "Araştırmacı" in r.text


def test_admin_role_label(client, db):
    make_user(db, role="admin", email="admin@example.org")
    login(client, "Admin@Example.org", PASSWORD)
    assert "Yönetici" in client.get("/panel/").text


def test_login_wrong_password(client, db):
    make_user(db)
    r = login(client, "doktor@example.org", "yanlis-parola")
    assert r.status_code == 400
    assert "E-posta veya parola hatalı." in r.text
    assert 'value="doktor@example.org"' in r.text  # girilen e-posta korunur

    r = client.get("/panel/")
    assert r.status_code == 303
    assert r.headers["location"] == "/panel/giris"


def test_login_page_escapes_input(client, db):
    r = login(client, '<script>alert(1)</script>@example.org', "yanlis-parola")
    assert r.status_code == 400
    assert "<script>alert(1)</script>" not in r.text
    assert "&lt;script&gt;" in r.text


def test_login_without_csrf_rejected(client, db):
    make_user(db)
    client.get("/panel/giris")
    r = client.post("/panel/giris", data={"email": "doktor@example.org", "password": PASSWORD})
    assert r.status_code == 403
    r = client.post(
        "/panel/giris",
        data={"email": "doktor@example.org", "password": PASSWORD, "csrf_token": "yanlis"},
    )
    assert r.status_code == 403


def test_logout(client, db):
    make_user(db)
    login(client, "doktor@example.org", PASSWORD)
    home = client.get("/panel/")
    assert home.status_code == 200

    assert client.post("/panel/cikis").status_code == 403
    r = client.post("/panel/cikis", data={"csrf_token": csrf_from(home.text)})
    assert r.status_code == 303
    assert r.headers["location"] == "/panel/giris"

    r = client.get("/panel/")
    assert r.status_code == 303


def test_lockout_message(client, db):
    make_user(db)
    for _ in range(5):
        assert login(client, "doktor@example.org", "yanlis-parola").status_code == 400
    r = login(client, "doktor@example.org", PASSWORD)
    assert r.status_code == 400
    assert "Hesap geçici olarak kilitlendi. Lütfen 15 dakika sonra tekrar deneyin." in r.text


def test_deactivated_user_logged_out(client, db):
    user = make_user(db)
    login(client, "doktor@example.org", PASSWORD)
    user.is_active = False
    db.commit()
    r = client.get("/panel/")
    assert r.status_code == 303
    assert r.headers["location"] == "/panel/giris"


def test_session_expires_after_max_age(client, db, settings, monkeypatch):
    make_user(db)
    login(client, "doktor@example.org", PASSWORD)
    assert client.get("/panel/").status_code == 200
    later = time.time() + settings.session_max_age_seconds + 1
    monkeypatch.setattr(panel_auth, "_now", lambda: later)
    r = client.get("/panel/")
    assert r.status_code == 303
    assert r.headers["location"] == "/panel/giris"


def test_require_admin(app, client, db):
    @app.get("/panel/yonetici-deneme")
    def admin_only(user=Depends(require_admin)):
        return {"email": user.email}

    make_user(db)
    make_user(db, role="admin", email="admin@example.org")

    login(client, "doktor@example.org", PASSWORD)
    assert client.get("/panel/yonetici-deneme").status_code == 403

    client.cookies.clear()
    login(client, "admin@example.org", PASSWORD)
    r = client.get("/panel/yonetici-deneme")
    assert r.status_code == 200
    assert r.json() == {"email": "admin@example.org"}


def test_root_redirects_to_panel(client):
    r = client.get("/")
    assert r.status_code == 303
    assert r.headers["location"] == "/panel/"


def test_login_with_stale_form_shows_message(client, db):
    make_user(db)
    page = client.get("/panel/giris")
    token = csrf_from(page.text)
    client.cookies.clear()  # çerezin süresi doldu ya da silindi
    r = client.post(
        "/panel/giris",
        data={"email": "doktor@example.org", "password": PASSWORD, "csrf_token": token},
    )
    assert r.status_code == 403
    assert "text/html" in r.headers["content-type"]
    assert "Sayfanın süresi doldu. Lütfen tekrar giriş yapın." in r.text
    assert 'value="doktor@example.org"' in r.text
    assert 'name="csrf_token"' in r.text


def test_login_with_nul_in_email_is_400_not_500(client, db):
    make_user(db)
    r = login(client, "doktor\u0000@example.org", PASSWORD)
    assert r.status_code == 400
    assert "E-posta veya parola hatalı." in r.text


def test_login_rate_limited_per_ip(settings, db):
    """Her deneme argon2 ile ~64 MB bellek kullanır; tek kaynaktan gelen yağmur sınırlanır."""
    from fastapi.testclient import TestClient

    from app.main import create_app

    make_user(db)
    limited = create_app(settings.model_copy(update={"login_rate_limit_per_minute": 2}))
    with TestClient(limited, base_url="https://testserver", follow_redirects=False) as c:
        responses = [login(c, "doktor@example.org", "yanlis-parola") for _ in range(3)]
        assert c.get("/panel/giris").status_code == 200  # sayfayı görmek sınırlanmaz
    assert [r.status_code for r in responses] == [400, 400, 429]
    assert "Çok fazla giriş denemesi yapıldı. Lütfen bir dakika sonra tekrar deneyin." in responses[2].text
