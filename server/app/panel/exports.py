"""Panel: veri dışa aktarımı (yalnızca yönetici)."""

from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Form, Request
from fastapi.responses import HTMLResponse, Response
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import User
from app.panel.auth import check_csrf, require_admin
from app.panel.common import render
from app.panel.participants import no_store
from app.services.audit import log_action
from app.services.export import build_export, file_name

router = APIRouter()


@router.get("/disa-aktar", response_class=HTMLResponse)
def export_page(request: Request, admin: User = Depends(require_admin)):
    return render(request, admin, "disa_aktar.html")


@router.post("/disa-aktar")
def export_download(
    request: Request,
    token: str = Form("", alias="csrf_token"),
    exclude_demo: str = Form(""),
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    check_csrf(request, token)
    now = datetime.now(UTC)
    content = build_export(db, include_demo=not exclude_demo, now=now)
    log_action(db, user=admin, action="export_csv")
    db.commit()
    return no_store(
        Response(
            content,
            media_type="application/zip",
            headers={"Content-Disposition": f'attachment; filename="{file_name(now)}"'},
        )
    )
