"""Mobil API gövde ve cevap şemaları."""

from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.models import Participant


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid")


class DeviceInfo(StrictModel):
    platform: Literal["ios", "android"] = Field(description="İşletim sistemi")
    os_version: str = Field(min_length=1, max_length=64, description="İşletim sistemi sürümü")
    model: str = Field(min_length=1, max_length=128, description="Cihaz modeli")
    app_version: str = Field(min_length=1, max_length=32, description="Uygulama sürümü")
    refresh_rate_hz: float | None = Field(
        default=None, gt=0, le=1000, description="Ekran yenileme hızı (Hz)"
    )


class EnrollRequest(StrictModel):
    code: str = Field(
        min_length=1,
        max_length=32,
        description="Katılımcı kodu. Büyük/küçük harf, boşluk ve tire önemli değildir.",
    )
    device_info: DeviceInfo


class ParticipantSettings(StrictModel):
    status: Literal["enrolled", "active", "completed", "expired", "withdrawn"] = Field(
        description="Katılımcının durumu"
    )
    daily_time: str | None = Field(description="Günlük hatırlatma saati, \"HH:MM\"")
    researcher_pin_hash: str = Field(
        description="Araştırmacı PIN'inin özeti: pbkdf2_sha256$<tur>$<tuz_b64>$<özet_b64>"
    )
    session1_date: date | None = Field(description="1. oturumun cihazdaki takvim günü")


class MeResponse(StrictModel):
    participant_settings: ParticipantSettings
    completed_session_indices: list[int] = Field(
        description="Sunucuda kaydı olan oturum sıraları, artan"
    )
    server_time: datetime = Field(description="Sunucu saati (UTC)")


class EnrollResponse(MeResponse):
    device_token: str = Field(description="Cihaz anahtarı. Yalnızca bir kez verilir.")


def build_participant_settings(p: Participant) -> ParticipantSettings:
    return ParticipantSettings(
        status=p.status,
        daily_time=p.daily_time.strftime("%H:%M") if p.daily_time else None,
        researcher_pin_hash=p.researcher_pin_hash,
        session1_date=p.session1_date,
    )
