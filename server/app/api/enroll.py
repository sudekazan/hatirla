"""Kayıt (/enroll) ve katılımcı ayarları (/me)."""

from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Request
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import api_error, current_device
from app.api.schemas import EnrollRequest, EnrollResponse, MeResponse, build_participant_settings
from app.db import get_db
from app.models import Device, Participant
from app.security import hash_token, new_device_token, normalize_code
from app.services.participants import active_device, completed_session_indices

router = APIRouter()


def enroll_rate_limit(request: Request) -> None:
    key = request.client.host if request.client else "bilinmiyor"
    if not request.app.state.enroll_limiter.hit(key):
        raise api_error(429, "rate_limited")


@router.post(
    "/enroll",
    response_model=EnrollResponse,
    dependencies=[Depends(enroll_rate_limit)],
    responses={403: {}, 404: {}, 409: {}, 426: {}, 429: {}},
)
def enroll(body: EnrollRequest, db: Session = Depends(get_db)) -> EnrollResponse:
    """Telefonu katılımcı koduyla kaydeder ve cihaz anahtarını verir.

    Katılımcının iptal edilmemiş bir cihazı varsa 409 döner; önce eski cihaz iptal edilmelidir.
    """
    participant = db.scalar(
        select(Participant)
        .where(Participant.code == normalize_code(body.code))
        .with_for_update()
    )
    if participant is None:
        raise api_error(404, "invalid_code")
    if participant.status == "withdrawn":
        raise api_error(403, "participant_withdrawn")
    if active_device(db, participant) is not None:
        raise api_error(409, "device_already_enrolled")

    token = new_device_token()
    info = body.device_info
    db.add(
        Device(
            participant_id=participant.id,
            token_hash=hash_token(token),
            platform=info.platform,
            os_version=info.os_version,
            model=info.model,
            app_version=info.app_version,
            refresh_rate_hz=info.refresh_rate_hz,
        )
    )
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise api_error(409, "device_already_enrolled") from None

    return EnrollResponse(
        device_token=token,
        participant_settings=build_participant_settings(participant),
        completed_session_indices=completed_session_indices(db, participant),
        server_time=datetime.now(UTC),
    )


@router.get("/me", response_model=MeResponse, responses={401: {}, 426: {}})
def me(device: Device = Depends(current_device), db: Session = Depends(get_db)) -> MeResponse:
    """Katılımcının güncel ayarlarını ve sunucuda kayıtlı oturum sıralarını döner.

    Geri çekilmiş katılımcı için de çalışır; uygulama durumu buradan öğrenir.
    """
    participant = device.participant
    return MeResponse(
        participant_settings=build_participant_settings(participant),
        completed_session_indices=completed_session_indices(db, participant),
        server_time=datetime.now(UTC),
    )
