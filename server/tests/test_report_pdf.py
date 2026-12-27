import io
import re
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

from pypdf import PdfReader
from sqlalchemy import select

from analysis.metrics import participant_metrics
from app.models import AuditLog
from app.panel.common import format_number
from app.panel.pdf import html_to_pdf
from app.services.report import load_for_report, to_session_rows
from tests.factories import add_device, add_participant, add_user
from tests.panel_helpers import login_as
from tests.report_helpers import DEMO_LABEL, SECTIONS, WARNING, add_demo, upload

URL = "/panel/katilimci/K7M4QX/rapor.pdf"


def _pages(content: bytes) -> list[str]:
    assert content.startswith(b"%PDF")
    return [re.sub(r"\s+", " ", page.extract_text()) for page in PdfReader(io.BytesIO(content)).pages]


def test_pdf_has_same_content(client, db):
    p = add_demo(db, login_as(client, db))
    r = client.get(f"/panel/katilimci/{p.code}/rapor.pdf")
    assert r.status_code == 200
    assert r.headers["content-type"] == "application/pdf"
    assert r.headers["content-disposition"] == f'attachment; filename="hatirla-rapor-{p.code}.pdf"'
    assert r.headers["cache-control"] == "no-store"
    pages = _pages(r.content)
    text = " ".join(pages)
    assert WARNING in text
    positions = [text.index(s) for s in SECTIONS]
    assert positions == sorted(positions)
    load_for_report(db, [p])
    slopes = participant_metrics(to_session_rows(p)).slopes
    assert f"{format_number(slopes.immediate_linear, 2, True)} doğru/oturum" in text
    for number, page in enumerate(pages, start=1):
        assert f"Sayfa {number}/{len(pages)}" in page
        assert p.code in page
    assert "Katılımcıya dön" not in text


def test_pdf_turkish_letters():
    sentence = "Öğrenme eğimi, değişkenliği, Çalışma, ışık, İstanbul, ŞĞÜ şğü"
    assert sentence in _pages(html_to_pdf(f"<p>{sentence}</p>"))[0]


def test_demo_label_on_every_page(client, db):
    user = login_as(client, db)
    pages = _pages(client.get(f"/panel/katilimci/{add_demo(db, user).code}/rapor.pdf").content)
    assert len(pages) >= 2
    assert all(DEMO_LABEL in page for page in pages)
    real_person = add_participant(db, user)
    upload(db, add_device(db, real_person), 1)
    assert not any(DEMO_LABEL in page for page in _pages(client.get(URL).content))


def test_pdf_without_sessions(client, db):
    add_participant(db, login_as(client, db))
    r = client.get(URL)
    assert r.status_code == 200
    assert "Rapor için en az bir günlük oturum gerekir." in " ".join(_pages(r.content))


def test_pdf_does_not_fetch(tmp_path):
    hits = []

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            hits.append(self.path)
            self.send_response(404)
            self.end_headers()

        def log_message(self, *args):
            pass

    secret = tmp_path / "gizli.css"
    secret.write_text('p::after { content: "SIZINTI" }')
    server = HTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        base = f"http://127.0.0.1:{server.server_port}"
        pages = _pages(
            html_to_pdf(
                f'<link rel="stylesheet" href="{base}/a.css"><link rel="stylesheet" href="{secret.as_uri()}">'
                f'<p>merhaba</p><img src="{base}/x.png"><img src="file:///etc/passwd">'
                f'<img src="/etc/passwd"><p style="background:url({base}/y.png)">son</p>'
            )
        )
    finally:
        server.shutdown()
        server.server_close()
    assert "merhaba" in pages[0] and "SIZINTI" not in pages[0]
    assert hits == []


def test_pdf_audit_and_access(client, db):
    add_participant(db, add_user(db, email="diger@example.org"))
    login_as(client, db)
    assert client.get(URL).status_code == 404
    assert db.scalars(select(AuditLog)).all() == []
    login_as(client, db, role="admin", email="admin@example.org")
    assert client.get(URL).status_code == 200
    row = db.scalars(select(AuditLog)).one()
    assert (row.action, row.participant_code) == ("download_pdf", "K7M4QX")


def test_report_page_links_to_pdf(client, db):
    add_participant(db, login_as(client, db))
    assert 'href="/panel/katilimci/K7M4QX/rapor.pdf"' in client.get("/panel/katilimci/K7M4QX/rapor").text
