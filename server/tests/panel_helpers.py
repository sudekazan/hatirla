"""Panel testleri için ortak yardımcılar."""

import re

from app.models import User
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


def login_as(client, db, *, role: str = "clinician", email: str = "doktor@example.org") -> User:
    """Kullanıcıyı oluşturur ve onunla giriş yapar (önceki oturum çerezi silinir)."""
    user = create_user(db, email=email, password=PASSWORD, role=role)
    client.cookies.clear()
    r = login(client, email, PASSWORD)
    assert r.status_code == 303, r.text
    return user


def post_form(client, url: str, data: dict, *, page_url: str = "/panel/"):
    """Önce page_url'den CSRF belirtecini alır, sonra formu gönderir."""
    token = csrf_from(client.get(page_url).text)
    return client.post(url, data={"csrf_token": token, **data})
