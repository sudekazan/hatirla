"""Panelde gösterilen ilerleme, uyum ve "oturum yapmayan" işareti.

Veritabanından bağımsız saf fonksiyonlardır. "Bugün" her zaman İstanbul takvim günüdür.
"""

from collections.abc import Sequence
from dataclasses import dataclass
from datetime import UTC, date, datetime, timedelta
from zoneinfo import ZoneInfo

PANEL_TZ = ZoneInfo("Europe/Istanbul")
DAILY_SESSIONS = 14
MISSING_AFTER_DAYS = 3  # dün ve evvelsi gün oturum yoksa


def panel_today(now: datetime | None = None) -> date:
    return (now or datetime.now(UTC)).astimezone(PANEL_TZ).date()


@dataclass(frozen=True)
class SessionFact:
    index: int
    local_date: date
    completed: bool


@dataclass(frozen=True)
class ParticipantProgress:
    done: int
    compliance_pct: int | None
    last_session: date | None
    missing: bool


def compute_progress(
    sessions: Sequence[SessionFact],
    *,
    status: str,
    session1_date: date | None,
    today: date,
) -> ParticipantProgress:
    daily = [s for s in sessions if 1 <= s.index <= DAILY_SESSIONS]
    done = len(daily)

    compliance = None
    if session1_date is not None:
        expected = max(1, min(DAILY_SESSIONS, (today - session1_date).days + 1))
        completed = sum(1 for s in daily if s.completed)
        compliance = min(100, round(100 * completed / expected))

    last = max((s.local_date for s in sessions), default=None)
    missing = (
        status in ("enrolled", "active")
        and last is not None
        and last <= today - timedelta(days=MISSING_AFTER_DAYS)
    )
    return ParticipantProgress(done=done, compliance_pct=compliance, last_session=last, missing=missing)
