"""Araştırma verisinin dışa aktarımı: CSV dosyalarından oluşan bir ZIP.

PIN özeti, cihaz anahtarı özeti, form kimliği, kullanıcı e-postası ve denetim kaydı girmez;
katılımcı yalnızca koduyla geçer. Sütun adlarını analiz kodu okur, değiştirilmemelidir.
"""

import csv
import io
import json
import zipfile
from collections.abc import Iterator
from datetime import UTC, date, datetime, time
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from analysis.metrics import WEEKLY_METRICS, ParticipantMetrics, RtMetrics, SessionMetrics, participant_metrics
from app.models import Participant, StudySession, TaskRun, Trial
from app.services.participants import progress_of
from app.services.progress import PANEL_TZ, panel_today
from app.services.report import load_for_report, ordered_sessions, to_session_rows

_RT_COLUMNS = ("accuracy", "mean_ms", "sd_ms", "cv")
_RT_COUNTS = ("timeouts", "dropped_fast", "dropped_outlier")

COLUMNS: dict[str, tuple[str, ...]] = {
    "participants.csv": (
        "participant_code", "is_demo", "status", "age", "sex", "education_years", "group", "moca_total",
        "clinical_mci_diagnosis", "daily_time", "session1_date", "created_date",
    ),
    "sessions.csv": (
        "participant_code", "session_index", "local_date", "started_at_utc", "ended_at_utc",
        "tz_offset_minutes", "gap_days", "sleep", "fatigue", "alone", "completed", "stimulus_version",
        "app_version", "device_platform", "device_model", "os_version", "refresh_rate_hz",
        "frame_interval_mean_ms", "frame_interval_sd_ms", "frame_interval_max_ms", "frames_measured",
    ),
    "task_runs.csv": (
        "participant_code", "session_index", "run_index", "task", "set_id", "started_at_utc",
        "ended_at_utc", "interrupted", "restarted",
    ),
    "trials.csv": (
        "participant_code", "session_index", "run_index", "trial_index", "phase", "stimulus_json",
        "response_json", "correct", "onset_ms", "response_ms", "rt_ms", "raw_event_ms", "timed_out",
    ),
    "session_metrics.csv": (
        "participant_code", "session_index", "immediate_correct", "delayed_correct", "immediate_rt_ms",
        "delayed_rt_ms",
        *(f"flanker_{c}" for c in _RT_COLUMNS), "flanker_distractor_ms", *(f"flanker_{c}" for c in _RT_COUNTS),
        *(f"choice_{c}" for c in (*_RT_COLUMNS, *_RT_COUNTS)),
        "span_longest", "span_correct_count", "interrupted_runs",
    ),
    "participant_metrics.csv": (
        "participant_code", "sessions_done", "compliance_pct", "immediate_slope_linear",
        "immediate_slope_log", "delayed_slope_linear", "delayed_slope_log",
        *(f"{name}_week{week}" for name in WEEKLY_METRICS for week in (1, 2)),
    ),
}

README = """Hatırla araştırma verisi

Dosyalar UTF-8 ve virgülle ayrılmıştır. Ondalık ayırıcı noktadır. Boş hücre "veri yok" demektir;
0 ölçülmüş bir değerdir. Evet/hayır alanları true/false yazılır. _ms ile biten sütunlar milisaniye,
_utc ile bitenler evrensel saattir (UTC). Metin hücresi =, +, - ya da @ ile başlıyorsa başına '
konmuştur; böylece tablo programları onu formül sanmaz.
participant_code bütün dosyalarda aynıdır ve dosyaları birbirine bağlar.
Bu ölçümler tanı amaçlı değildir; klinik olarak doğrulanmamıştır.

participants.csv — her satır bir katılımcı
  participant_code: katılımcı kodu
  is_demo: true ise simüle örnek katılımcı (gerçek kişi değildir)
  status: enrolled (kayıtlı), active (devam ediyor), completed (tamamlandı), expired (süresi doldu),
    withdrawn (geri çekildi)
  age, sex (K/E), education_years: yaş, cinsiyet, eğitim yılı
  group: saglikli, hbb ya da bilinmiyor; moca_total: MoCA puanı
  clinical_mci_diagnosis: klinik HBB tanısı (girildiyse)
  daily_time: günlük oturum saati; session1_date: oturum 1'in tarihi
  created_date: kaydın oluşturulduğu gün (İstanbul)

sessions.csv — her satır bir oturum
  session_index: 0 kurulum, 1–14 günlük oturumlar, 15 kapanış
  local_date: telefonun takvimine göre gün; started_at_utc, ended_at_utc: başlama ve bitiş
  tz_offset_minutes: telefonun saatinin UTC'den farkı (dakika)
  gap_days: önceki oturumdan bu yana geçen gün (1 = ardışık gün)
  sleep, fatigue: uyku ve yorgunluk yanıtı (1–5); alone: tek başına yapıldı mı
  completed: oturum sonuna kadar yapıldı mı; stimulus_version: uyaran setinin sürümü
  app_version, device_platform, device_model, os_version: uygulama ve telefon
  refresh_rate_hz: ekran yenileme hızı; frame_interval_mean_ms, frame_interval_sd_ms,
    frame_interval_max_ms, frames_measured: kalibrasyondaki kare aralığı ölçümü

task_runs.csv — her satır bir görev kaydı
  run_index: oturum içindeki sıra (0'dan başlar)
  task: object_location (nesne–konum), flanker (oklu dikkat), choice_rt (seçimli tepki),
    spatial_span (uzamsal dizi), calibration (kalibrasyon)
  set_id: uyaran setinin adı; interrupted: görev yarıda kesildi mi; restarted: baştan mı yapıldı

trials.csv — her satır bir deneme
  trial_index: görev kaydı içindeki sıra
  phase: practice (alıştırma), warmup (ısınma), test, study (çalışma), immediate_recall (anlık
    hatırlama), delayed_recall (gecikmeli hatırlama)
  stimulus_json, response_json: uyaran ve yanıt (JSON); correct: doğru mu
  onset_ms, response_ms: uyaranın ve yanıtın oturum saatine göre anı
  rt_ms: tepki süresi; raw_event_ms: dokunmanın işletim sisteminden gelen anı; timed_out: zaman aşımı

session_metrics.csv — oturum 1–15 için hesaplanan ölçümler (kesilmeden biten son görev kaydından)
  immediate_correct, delayed_correct: anlık ve gecikmeli doğru sayısı (0–8)
  immediate_rt_ms, delayed_rt_ms: ortalama yerleştirme süresi
  flanker_accuracy, choice_accuracy: doğru oranı (0–1; zaman aşımı yanlış sayılır)
  flanker_mean_ms, flanker_sd_ms, flanker_cv, choice_mean_ms, choice_sd_ms, choice_cv: doğru
    yanıtların temizlenmiş tepki süresi ortalaması, standart sapması, değişim katsayısı
  flanker_distractor_ms: dikkat dağıtıcı etkisi (uyumsuz − uyumlu)
  flanker_timeouts, choice_timeouts: zaman aşımı sayısı
  flanker_dropped_fast, choice_dropped_fast: 150 ms'den kısa olduğu için atılan
  flanker_dropped_outlier, choice_dropped_outlier: ortalamadan 3 SS'den uzak olduğu için atılan
  span_longest: en uzun doğru dizi; span_correct_count: doğru dizi sayısı
  interrupted_runs: o oturumda kesilen ya da bitirilmeden kapanan görev kaydı sayısı
  Not: nesne–konum, nesneler gösterildikten sonra kesilip baştan yapıldıysa delayed_correct o gün
    ikinci kez sorulan sonuçtur ve olduğundan yüksek çıkabilir (task_runs.csv: restarted = true).

participant_metrics.csv — her satır bir katılımcı
  sessions_done: yapılan günlük oturum sayısı (0–14); compliance_pct: uyum yüzdesi
  immediate_slope_linear, delayed_slope_linear: doğru sayısının oturuma göre eğimi
  immediate_slope_log, delayed_slope_log: aynı eğim, ln(oturum) ile
  _week1 (oturum 1–7) ve _week2 (oturum 8–14) ile biten sütunlar o haftanın ortalamasıdır:
"""


def file_name(now: datetime) -> str:
    return f"hatirla-veri-{panel_today(now):%Y%m%d}.zip"


def _cell(value: Any) -> Any:
    if value is None:
        return ""
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, datetime):
        return value.astimezone(UTC).isoformat()
    if isinstance(value, time):
        return value.strftime("%H:%M")
    if isinstance(value, date):
        return value.isoformat()
    if isinstance(value, dict):
        return json.dumps(value, ensure_ascii=False, sort_keys=True)
    if isinstance(value, str) and value.startswith(("=", "+", "-", "@", "\t", "\r")):
        return "'" + value
    return value


def _participant(p: Participant) -> tuple:
    return (
        p.code, p.is_demo, p.status, p.age, p.sex, p.education_years, p.group, p.moca_total,
        p.clinical_mci_diagnosis, p.daily_time, p.session1_date, p.created_at.astimezone(PANEL_TZ).date(),
    )


def _session(p: Participant, s: StudySession) -> tuple:
    device = next((d for d in p.devices if d.id == s.device_id), None)
    c = s.calibration
    return (
        p.code, s.session_index, s.local_date, s.started_at, s.ended_at, s.tz_offset_minutes, s.gap_days,
        s.sleep, s.fatigue, s.alone, s.completed, s.stimulus_version, s.app_version,
        *((device.platform, device.model, device.os_version) if device else (None,) * 3),
        *(
            (c.refresh_rate_hz, c.frame_interval_mean_ms, c.frame_interval_sd_ms, c.frame_interval_max_ms,
             c.frames_measured)
            if c
            else (None,) * 5
        ),
    )


def _task_run(key: tuple, r: TaskRun) -> tuple:
    return (*key, r.task, r.set_id, r.started_at, r.ended_at, r.interrupted, r.restarted)


def _trial(key: tuple, t: Trial) -> tuple:
    return (
        *key, t.trial_index, t.phase, t.stimulus, t.response, t.correct, t.onset_ms, t.response_ms, t.rt_ms,
        t.raw_event_ms, t.timed_out,
    )


def _values(source: object | None, names: tuple[str, ...]) -> tuple:
    return tuple(getattr(source, n) if source is not None else None for n in names)


def _session_metrics(code: str, m: SessionMetrics) -> tuple:
    flanker: RtMetrics | None = m.flanker.rt if m.flanker else None
    return (
        code, m.index,
        *_values(m.objects, ("immediate_correct", "delayed_correct", "immediate_rt_ms", "delayed_rt_ms")),
        *_values(flanker, _RT_COLUMNS), *_values(m.flanker, ("distractor_ms",)), *_values(flanker, _RT_COUNTS),
        *_values(m.choice, (*_RT_COLUMNS, *_RT_COUNTS)),
        *_values(m.span, ("longest", "correct_count")), m.interrupted_runs,
    )


def _participant_metrics(p: Participant, m: ParticipantMetrics, today: date) -> tuple:
    progress = progress_of(p, today)
    return (
        p.code, progress.done, progress.compliance_pct,
        *_values(m.slopes, ("immediate_linear", "immediate_log", "delayed_linear", "delayed_log")),
        *(value for name in WEEKLY_METRICS for value in m.weekly[name]),
    )


def _rows(p: Participant, today: date) -> Iterator[tuple[str, tuple]]:
    """Bir katılımcının bütün satırları: (dosya adı, değerler)."""
    yield "participants.csv", _participant(p)
    for s in ordered_sessions(p):
        yield "sessions.csv", _session(p, s)
        for i, r in enumerate(s.task_runs):
            key = (p.code, s.session_index, i)
            yield "task_runs.csv", _task_run(key, r)
            for t in r.trials:
                yield "trials.csv", _trial(key, t)
    metrics = participant_metrics(to_session_rows(p))
    for m in metrics.sessions:
        yield "session_metrics.csv", _session_metrics(p.code, m)
    yield "participant_metrics.csv", _participant_metrics(p, metrics, today)


def build_export(db: Session, *, include_demo: bool, now: datetime) -> bytes:
    query = select(Participant).order_by(Participant.code)
    if not include_demo:
        query = query.where(Participant.is_demo.is_(False))

    buffers = {name: io.StringIO(newline="") for name in COLUMNS}
    writers = {name: csv.writer(buffer) for name, buffer in buffers.items()}
    for name, columns in COLUMNS.items():
        writers[name].writerow(columns)

    today = panel_today(now)
    for p in db.scalars(query).all():
        load_for_report(db, [p])
        for name, values in _rows(p, today):
            writers[name].writerow([_cell(v) for v in values])
        db.expunge(p)  # denemeler bellekte birikmesin

    week_columns = "".join(f"    {c}\n" for c in COLUMNS["participant_metrics.csv"] if "_week" in c)
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as archive:
        for name, buffer in buffers.items():
            archive.writestr(name, buffer.getvalue())
        archive.writestr("OKUBENI.txt", README + week_columns)
    return out.getvalue()
