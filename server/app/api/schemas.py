"""Mobil API gövde ve cevap şemaları."""

import math
import uuid
from datetime import date, datetime
from typing import Any, Literal, Self

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, field_validator, model_validator

from app.models import Participant

TaskName = Literal[
    "object_location", "flanker", "choice_rt", "spatial_span", "calibration", "shape_copy"
]
PhaseName = Literal["practice", "warmup", "test", "study", "immediate_recall", "delayed_recall"]

MAX_TASK_RUNS = 12
MAX_TRIALS_PER_RUN = 400


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid", allow_inf_nan=False)


def _has_non_finite(value: Any) -> bool:
    if isinstance(value, float):
        return not math.isfinite(value)
    if isinstance(value, dict):
        return any(_has_non_finite(v) for v in value.values())
    if isinstance(value, list):
        return any(_has_non_finite(v) for v in value)
    return False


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


class CalibrationIn(StrictModel):
    refresh_rate_hz: float = Field(ge=1, le=1000, description="Ölçülen ekran yenileme hızı (Hz)")
    frame_interval_mean_ms: float = Field(ge=0, description="Kare aralığı ortalaması (ms)")
    frame_interval_sd_ms: float = Field(ge=0, description="Kare aralığı standart sapması (ms)")
    frame_interval_max_ms: float = Field(ge=0, description="En uzun kare aralığı (ms)")
    frames_measured: int = Field(ge=1, description="Ölçülen kare sayısı")


class TrialIn(StrictModel):
    index: int = Field(ge=0, description="Görev kaydı içindeki sıra; benzersiz")
    phase: PhaseName
    stimulus: dict[str, Any] = Field(description="Gösterilen uyaran")
    response: dict[str, Any] | None = Field(default=None, description="Verilen cevap")
    correct: bool | None = None
    onset_ms: float | None = Field(default=None, description="Uyaranın ekrana geldiği an (ms)")
    response_ms: float | None = Field(default=None, description="Cevabın verildiği an (ms)")
    rt_ms: float | None = Field(default=None, ge=0, description="Tepki süresi (ms)")
    raw_event_ms: float | None = Field(default=None, description="Dokunma olayının ham zamanı (ms)")
    timed_out: bool = False

    @field_validator("stimulus", "response")
    @classmethod
    def _finite_json(cls, v: dict[str, Any] | None) -> dict[str, Any] | None:
        if v is not None and _has_non_finite(v):
            raise ValueError("NaN ya da sonsuz sayı içeremez")
        return v


class TaskRunIn(StrictModel):
    task: TaskName
    set_id: str = Field(min_length=1, max_length=64, description="Uyaran setinin kimliği")
    started_at: AwareDatetime
    ended_at: AwareDatetime | None = None
    interrupted: bool = False
    restarted: bool = False
    trials: list[TrialIn] = Field(max_length=MAX_TRIALS_PER_RUN)

    @model_validator(mode="after")
    def _unique_trial_index(self) -> Self:
        indices = [t.index for t in self.trials]
        if len(indices) != len(set(indices)):
            raise ValueError("Deneme sıraları görev kaydı içinde benzersiz olmalı")
        return self


class SessionUpload(StrictModel):
    id: uuid.UUID = Field(description="Oturum kimliği; cihazda üretilir")
    session_index: int = Field(ge=0, le=15, description="Oturum sırası (0 = tanışma)")
    local_date: date = Field(description="Cihazın takvim günü")
    started_at: AwareDatetime
    ended_at: AwareDatetime | None = None
    tz_offset_minutes: int = Field(ge=-720, le=840, description="Cihazın UTC farkı (dakika)")
    gap_days: int | None = Field(default=None, ge=0, description="Önceki oturumdan bu yana gün")
    sleep: int | None = Field(default=None, ge=1, le=5, description="Uyku kalitesi (1–5)")
    fatigue: int | None = Field(default=None, ge=1, le=5, description="Yorgunluk (1–5)")
    alone: bool | None = Field(default=None, description="Test sırasında yalnız mıydı")
    completed: bool
    stimulus_version: str = Field(min_length=1, max_length=16)
    app_version: str = Field(min_length=1, max_length=32)
    daily_time: str | None = Field(
        default=None,
        pattern=r"^([01]\d|2[0-3]):[0-5]\d$",
        description="\"HH:MM\". Yalnızca saat seçildiğinde ya da değiştiğinde gönderilir.",
    )
    calibration: CalibrationIn | None = None
    task_runs: list[TaskRunIn] = Field(max_length=MAX_TASK_RUNS)

    @model_validator(mode="after")
    def _ended_after_started(self) -> Self:
        if self.ended_at is not None and self.ended_at < self.started_at:
            raise ValueError("ended_at, started_at'ten önce olamaz")
        return self


class SessionUploadResponse(StrictModel):
    session_id: uuid.UUID
    trial_count: int = Field(description="Kaydedilen deneme sayısı")
