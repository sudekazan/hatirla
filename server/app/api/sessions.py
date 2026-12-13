"""Oturum gönderimi (/sessions)."""

from datetime import UTC, datetime

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.api.deps import api_error, current_device
from app.api.schemas import SessionUpload, SessionUploadResponse
from app.db import get_db
from app.models import Device
from app.services.sessions import ApiConflict, ApiForbidden, store_session

router = APIRouter()


@router.post(
    "/sessions",
    response_model=SessionUploadResponse,
    responses={401: {}, 403: {}, 409: {}, 426: {}},
)
def upload_session(
    payload: SessionUpload,
    device: Device = Depends(current_device),
    db: Session = Depends(get_db),
) -> SessionUploadResponse:
    """Bir oturumu bütün görev kayıtları ve denemeleriyle birlikte kaydeder.

    Aynı oturum kimliği yeniden gönderilirse eski görev kayıtları, denemeler ve kalibrasyon
    silinip yenileriyle değiştirilir; cihaz her seferinde oturumun tamamını gönderir.
    """
    try:
        trial_count = store_session(db, device, payload, now=datetime.now(UTC))
    except ApiConflict as exc:
        raise api_error(409, exc.code) from None
    except ApiForbidden as exc:
        raise api_error(403, exc.code) from None
    return SessionUploadResponse(session_id=payload.id, trial_count=trial_count)
