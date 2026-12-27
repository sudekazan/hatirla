"""Panel: katılımcı raporu (ekran ve PDF)."""

from datetime import UTC, datetime

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import HTMLResponse, Response
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import User
from app.panel.auth import current_user, templates
from app.panel.charts import report_charts
from app.panel.common import DEMO_LABEL, SEX_LABELS, device_local_time, render
from app.panel.participants import no_store
from app.panel.pdf import html_to_pdf, panel_css
from app.services.audit import log_action
from app.services.participants import get_visible
from app.services.report import build_report

router = APIRouter()


def _report_context(db: Session, user: User, code: str) -> dict:
    """Rapor gövdesinin (`rapor_govde.html`) beklediği değerler; katılımcı görünmüyorsa 404."""
    participant = get_visible(db, user, code)
    if participant is None:
        raise HTTPException(status_code=404)
    data = build_report(db, participant, now=datetime.now(UTC))
    return {
        "r": data,
        "charts": report_charts(data) if data.has_daily else {},
        "local_time": device_local_time,
    }


@router.get("/katilimci/{code}/rapor", response_class=HTMLResponse)
def report_page(
    code: str,
    request: Request,
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    context = _report_context(db, user, code)
    response = render(request, user, "rapor.html", context)
    log_action(db, user=user, action="view_report", participant=context["r"].participant)
    db.commit()
    return no_store(response)


@router.get("/katilimci/{code}/rapor.pdf")
def report_pdf(code: str, user: User = Depends(current_user), db: Session = Depends(get_db)):
    context = _report_context(db, user, code)
    participant = context["r"].participant
    html = templates.get_template("rapor_pdf.html").render(
        context, css=panel_css(), DEMO_LABEL=DEMO_LABEL, SEX_LABELS=SEX_LABELS
    )
    content = html_to_pdf(html)
    log_action(db, user=user, action="download_pdf", participant=participant)
    db.commit()
    filename = f"hatirla-rapor-{participant.code}.pdf"
    return no_store(
        Response(
            content,
            media_type="application/pdf",
            headers={"Content-Disposition": f'attachment; filename="{filename}"'},
        )
    )
