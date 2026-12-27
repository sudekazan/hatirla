"""Rapor, PDF ve dışa aktarım testleri için ortak yardımcılar."""

import re
import uuid
from datetime import timedelta

from analysis.simulate import DEMO_PROFILES
from app.api.schemas import SessionUpload
from app.models import Participant, User
from app.services.demo import create_demo_participant
from app.services.progress import panel_today
from app.services.sessions import store_session
from tests.factories import session_payload, trial_payload
from tools.generate_stimuli import generate

STIMULI = generate()
WARNING = (
    "Bu rapor tanı amaçlı değildir. Ölçümler henüz klinik olarak doğrulanmamıştır; "
    "referans değer bulunmamaktadır."
)
DEMO_LABEL = "Örnek (simüle) veri"
SECTIONS = (
    "Nesne–konum öğrenme eğrisi",
    "Tepki süresi ve değişkenliği",
    "Uzamsal bellek dizisi",
    "Bağlam",
    "Cihaz ve kalibrasyon",
)


def add_demo(db, user: User, profile: int = 0) -> Participant:
    """14 oturumu dolu bir örnek katılımcı."""
    return create_demo_participant(
        db, DEMO_PROFILES[profile], STIMULI, by=user, last_date=panel_today() - timedelta(days=1)
    )


def upload(db, device, index: int, runs: list[dict] | None = None, **overrides) -> None:
    """Bir oturumu telefonla aynı yoldan kaydeder."""
    body = session_payload(index, **overrides)
    if runs is not None:
        body["task_runs"] = runs
    body["id"] = str(uuid.uuid4())
    payload = SessionUpload.model_validate(body)
    store_session(db, device, payload, now=payload.ended_at or payload.started_at)


def choice_run(trials: list[dict], **flags) -> dict:
    return {
        "task": "choice_rt",
        "set_id": "v1-s01-choice_rt",
        "started_at": "2027-02-03T09:01:00+03:00",
        "ended_at": "2027-02-03T09:05:00+03:00",
        **flags,
        "trials": trials,
    }


def timeout_trial(index: int) -> dict:
    return {
        **trial_payload(index),
        "response": None,
        "correct": False,
        "response_ms": None,
        "rt_ms": None,
        "raw_event_ms": None,
        "timed_out": True,
    }


def visible_text(html: str) -> str:
    """Etiketler ve gömülü resimler olmadan sayfadaki yazı."""
    body = html[html.index("<body") :]
    return re.sub(r"\s+", " ", re.sub(r"<[^>]*>", " ", body))
