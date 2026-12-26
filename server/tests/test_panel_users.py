from sqlalchemy import select

from app.models import AuditLog, User
from app.services.users import create_user
from tests.panel_helpers import PASSWORD, csrf_from, login, login_as

USERS = "/panel/kullanicilar"
NEW_PASSWORD = "yeni-kullanici-parola"


def _post(client, url, data):
    token = csrf_from(client.get("/panel/").text)
    return client.post(url, data={"csrf_token": token, **data})


def _new_user(**over):
    data = {"email": "yeni@example.org", "role": "clinician", "password": NEW_PASSWORD, "password2": NEW_PASSWORD}
    data.update(over)
    return data


def _actions(db):
    return list(db.scalars(select(AuditLog.action).order_by(AuditLog.id)))


def test_users_page_lists_users(client, db):
    create_user(db, email="doktor@example.org", password=PASSWORD, role="clinician")
    login_as(client, db, role="admin", email="admin@example.org")
    html = client.get(USERS).text
    for text in ("doktor@example.org", "admin@example.org", "Araştırmacı", "Yönetici", "Etkin"):
        assert text in html, text
    assert "$argon2" not in html


def test_admin_creates_user(client, db):
    login_as(client, db, role="admin", email="admin@example.org")
    r = _post(client, USERS, _new_user())
    assert r.status_code == 303
    assert r.headers["location"] == USERS
    assert "Kullanıcı oluşturuldu: yeni@example.org" in client.get(USERS).text
    row = db.scalar(select(AuditLog))
    new = db.scalar(select(User).where(User.email == "yeni@example.org"))
    assert row.action == "create_user" and row.target_user_id == new.id
    client.cookies.clear()
    assert login(client, "yeni@example.org", NEW_PASSWORD).status_code == 303


def test_create_user_errors_rerender(client, db):
    login_as(client, db, role="admin", email="admin@example.org")
    cases = [
        (_new_user(role="admin", password2="baska-bir-parola-1"), "Parolalar eşleşmiyor."),
        (_new_user(role="admin", password="kisa-parola", password2="kisa-parola"), "Parola en az 12 karakter olmalı."),
        (_new_user(email="admin@example.org", role="admin"), "Bu e-posta zaten kayıtlı"),
    ]
    for data, message in cases:
        r = _post(client, USERS, data)
        assert r.status_code == 400, message
        assert message in r.text
        assert f'value="{data["email"]}"' in r.text
        assert '<option value="admin" selected' in r.text
        assert NEW_PASSWORD not in r.text and "kisa-parola" not in r.text
    assert db.scalar(select(User).where(User.email == "yeni@example.org")) is None
    assert _actions(db) == []


def test_nul_in_email_is_a_form_error(client, db):
    login_as(client, db, role="admin", email="admin@example.org")
    r = _post(client, USERS, _new_user(email="a\x00@example.org"))
    assert r.status_code == 400
    assert r.headers["content-type"].startswith("text/html")
    assert "Geçerli bir e-posta adresi girin." in r.text


def test_deactivate_and_activate(client, db):
    target = create_user(db, email="doktor@example.org", password=PASSWORD, role="clinician")
    login_as(client, db, role="admin", email="admin@example.org")
    assert _post(client, f"{USERS}/{target.id}/durum", {"active": "0"}).status_code == 303
    assert "Kapalı" in client.get(USERS).text
    db.refresh(target)
    assert target.is_active is False
    assert _post(client, f"{USERS}/{target.id}/durum", {"active": "1"}).status_code == 303
    db.refresh(target)
    assert target.is_active is True
    assert _actions(db) == ["deactivate_user", "activate_user"]

    _post(client, f"{USERS}/{target.id}/durum", {"active": "0"})
    client.cookies.clear()
    assert login(client, "doktor@example.org", PASSWORD).status_code == 400


def test_admin_cannot_deactivate_self(client, db):
    me = login_as(client, db, role="admin", email="admin@example.org")
    r = _post(client, f"{USERS}/{me.id}/durum", {"active": "0"})
    assert r.status_code == 400
    assert "Kendi hesabınızı kapatamazsınız." in r.text
    db.refresh(me)
    assert me.is_active is True
    assert _actions(db) == []


def test_unknown_user_is_404(client, db):
    login_as(client, db, role="admin", email="admin@example.org")
    assert _post(client, f"{USERS}/9999/durum", {"active": "0"}).status_code == 404


def test_clinician_cannot_use_users_pages(client, db):
    admin = create_user(db, email="admin@example.org", password=PASSWORD, role="admin")
    login_as(client, db)
    assert client.get(USERS).status_code == 403
    assert _post(client, USERS, _new_user()).status_code == 403
    assert _post(client, f"{USERS}/{admin.id}/durum", {"active": "0"}).status_code == 403
    db.refresh(admin)
    assert admin.is_active is True
    assert db.scalar(select(User).where(User.email == "yeni@example.org")) is None
    assert _actions(db) == []
