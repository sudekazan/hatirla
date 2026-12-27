"""Gizlilik sayfası: herkese açık, dışarıdan bir şey yüklemez ve toplanan her alanı anlatır."""

import re
from html import unescape

import pytest
from pydantic import BaseModel

from app.api.schemas import EnrollRequest, SessionUpload
from app.models import (
    AuditLog,
    CalibrationResult,
    Device,
    Participant,
    StudySession,
    TaskRun,
    Trial,
    User,
)


@pytest.fixture
def page(client):
    return client.get("/gizlilik")


def plain(html: str) -> str:
    return " ".join(unescape(re.sub(r"<[^>]+>", " ", html)).split()).lower()


def test_page_is_public_and_sets_no_cookie(page):
    assert page.status_code == 200
    assert page.headers["content-type"].startswith("text/html")
    assert "set-cookie" not in page.headers
    assert "<title>Hatırla: gizlilik metni</title>" in page.text


def test_head_request_works_for_store_link_checks(client):
    assert client.head("/gizlilik").status_code == 200


def test_page_loads_nothing_from_outside(page):
    assert not re.search(r"<(script|iframe|img|form)", page.text)
    outside = set(re.findall(r"https?://[^\"'\s<]+", page.text))
    assert outside == {"https://github.com/sudekazan/hatirla/issues"}
    assert "@" not in page.text


def test_ip_claim_is_limited_to_what_the_server_does(page):
    # Vekil sunucu hata günlüğüne istemci adresini yazabilir; "hiç kaydedilmez" denemez.
    text = plain(page.text)
    assert "ip adresi veritabanına yazılmaz" in text
    assert "hata günlüğünde" in text


def test_refresh_rate_is_described_where_it_is_measured(page):
    # Uygulama yenileme hızını kayıtta değil, kurulumdaki ekran ölçümüyle gönderir.
    items = [plain(i) for i in re.findall(r"<li>.*?</li>", page.text, re.S)]
    assert ["ekran ölçümü:" in i for i in items if "ekran yenileme hızı" in i] == [True]


def test_page_says_it_is_not_a_diagnosis(page):
    text = plain(page.text)
    assert "tanı koymaz" in text
    assert "türkiye" in text


# Toplanan her alanın sayfadaki karşılığı. Yeni alan eklenince test kırılır:
# önce gizlilik metni güncellenir, sonra buraya yazılır.
UPLOADED = {
    "code": "katılımcı kodu",
    "platform": "işletim sistemi",
    "os_version": "işletim sistemi ve sürümü",
    "model": "telefonun modeli",
    "app_version": "uygulama sürümü",
    "refresh_rate_hz": "ekran yenileme hızı",
    "id": "rastgele oturum kimliği",
    "session_index": "oturumun sırası",
    "local_date": "tarihi",
    "started_at": "başlama ve bitiş saati",
    "ended_at": "başlama ve bitiş saati",
    "tz_offset_minutes": "saat dilimi",
    "gap_days": "önceki oturumdan bu yana geçen gün",
    "sleep": "uyku",
    "fatigue": "yorgunluk",
    "alone": "yalnız olup olmadığı",
    "completed": "tamamlanıp tamamlanmadığı",
    "stimulus_version": "görev setinin adı ve sürümü",
    "set_id": "görev setinin adı ve sürümü",
    "daily_time": "günlük hatırlatma saati",
    "frame_interval_mean_ms": "kareler arasındaki süre",
    "frame_interval_sd_ms": "kareler arasındaki süre",
    "frame_interval_max_ms": "kareler arasındaki süre",
    "frames_measured": "ölçülen kare sayısı",
    "task": "hangi görev",
    "interrupted": "yarıda kesilip kesilmediği",
    "restarted": "yeniden başlatılıp başlatılmadığı",
    "index": "denemenin sırası",
    "phase": "bölümü",
    "stimulus": "ekranda gösterilenler",
    "response": "verilen yanıt",
    "correct": "yanıtın doğru olup olmadığı",
    "onset_ms": "gösterilme ve dokunma anı",
    "response_ms": "gösterilme ve dokunma anı",
    "raw_event_ms": "gösterilme ve dokunma anı",
    "rt_ms": "tepki süresi",
    "timed_out": "sürenin dolup dolmadığı",
}
ON_SERVER = {
    Participant: {
        "age": "yaş",
        "sex": "cinsiyet",
        "education_years": "eğitim yılı",
        "group": "grup",
        "moca_total": "moca puanı",
        "clinical_mci_diagnosis": "klinik hbb tanısı",
        "created_at": "oluşturulma zamanı",
        "created_by_id": "oluşturan panel kullanıcısı",
        "status": "çalışmadaki durumu",
        "session1_date": "ilk günlük oturumun tarihi",
        "researcher_pin_hash": "pin'inin özeti",
    },
    Device: {
        "token_hash": "cihaz anahtarının özeti",
        "enrolled_at": "telefonun kayıt zamanı",
        "last_seen_at": "son bağlantı zamanı",
        "revoked_at": "iptal zamanı",
    },
    StudySession: {
        "device_id": "hangi telefondan geldiği",
        "received_at": "sunucuya ulaşma",
        "updated_at": "son güncellenme zamanı",
    },
    TaskRun: {},
    Trial: {"trial_index": "denemenin sırası"},
    CalibrationResult: {},
    User: {
        "email": "e-posta adresi",
        "password_hash": "parolanın özeti",
        "role": "yetkisi",
        "is_active": "hesabın açık olup olmadığı",
        "failed_login_count": "hatalı giriş sayısı",
        "locked_until": "kilitlenme zamanı",
    },
    AuditLog: {
        "action": "yapılan işlem",
        "participant_code": "katılımcı kodu",
        "user_id": "işlemi yapan",
        "target_user_id": "işlemin yapıldığı hesap",
    },
}
# Kişiyle ilgili bilgi taşımayan teknik sütunlar.
TECHNICAL = {
    Participant: {"id", "creation_form_id", "is_demo"},
    Device: {"id", "participant_id"},
    StudySession: {"id", "participant_id"},
    TaskRun: {"id", "session_id"},
    Trial: {"id", "task_run_id"},
    CalibrationResult: {"id", "session_id"},
    User: {"id", "created_at"},
    AuditLog: {"id", "participant_id", "created_at"},
}


def leaf_fields(model: type[BaseModel]) -> set[str]:
    """İç içe şemalardaki bütün alan adları."""
    names = set()
    for name, field in model.model_fields.items():
        nested = [
            t
            for t in (field.annotation, *getattr(field.annotation, "__args__", ()))
            if isinstance(t, type) and issubclass(t, BaseModel)
        ]
        names |= set().union(*map(leaf_fields, nested)) if nested else {name}
    return names


def test_privacy_text_covers_collected_fields(page):
    assert leaf_fields(EnrollRequest) | leaf_fields(SessionUpload) == set(UPLOADED)
    text = plain(page.text)
    missing = {name: words for name, words in UPLOADED.items() if words not in text}
    assert not missing


@pytest.mark.parametrize("model", ON_SERVER, ids=lambda m: m.__name__)
def test_privacy_text_covers_server_columns(page, model):
    described = ON_SERVER[model].keys() | UPLOADED.keys() | TECHNICAL[model]
    assert set(model.__table__.columns.keys()) <= described
    text = plain(page.text)
    missing = {name: words for name, words in ON_SERVER[model].items() if words not in text}
    assert not missing
