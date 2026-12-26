"""Panel: katılımcı sayfaları."""

from fastapi import APIRouter, Depends, Request
from fastapi.responses import HTMLResponse
from sqlalchemy.orm import Session

from app.db import get_db
from app.models import User
from app.panel.auth import current_user
from app.panel.common import render
from app.services.participants import progress_of, visible_participants
from app.services.progress import panel_today

router = APIRouter()


@router.get("/", response_class=HTMLResponse)
def participant_list(
    request: Request, user: User = Depends(current_user), db: Session = Depends(get_db)
):
    today = panel_today()
    rows = [(p, progress_of(p, today)) for p in visible_participants(db, user)]
    return render(request, user, "katilimcilar.html", {"rows": rows})
