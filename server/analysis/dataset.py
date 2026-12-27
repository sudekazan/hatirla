"""Analizlerin girdisi: kişi ve oturum tabloları.

Tablolar panelin dışa aktarım ZIP'inden ya da simüle kohorttan (`cohort.py`) gelir;
analizler hangisinden geldiğini bilmez. Eksik değer `NaN`'dır.
"""

import zipfile
import zlib
from collections.abc import Iterable, Sequence
from dataclasses import dataclass
from pathlib import Path

import pandas as pd

from analysis.metrics import CLOSING
from analysis.tables import PARTICIPANT_METRIC_COLUMNS, SESSION_METRIC_COLUMNS

CODE = "participant_code"
PARTICIPANT_COLUMNS = (CODE, "group", "age", "education_years", "moca_total", *PARTICIPANT_METRIC_COLUMNS)
SESSION_COLUMNS = (
    CODE, "session_index", "gap_days", "sleep", "fatigue", "start_hour", *SESSION_METRIC_COLUMNS,
)  # fmt: skip
TEXT_COLUMNS = (CODE, "group")


class DatasetError(ValueError):
    """Dosya okunamadı; iletisi kullanıcıya gösterilir."""


@dataclass(frozen=True)
class Dataset:
    participants: pd.DataFrame  # PARTICIPANT_COLUMNS, kişi başına bir satır
    sessions: pd.DataFrame  # SESSION_COLUMNS, oturum 1–15
    simulated: bool


def _tidy(table: pd.DataFrame, columns: Sequence[str], order: list[str]) -> pd.DataFrame:
    table = table.loc[:, list(columns)].copy()
    for column in columns:
        if column not in TEXT_COLUMNS:
            table[column] = pd.to_numeric(table[column]).astype(float)
    return table.sort_values(order).reset_index(drop=True)


def make_dataset(participants: pd.DataFrame, sessions: pd.DataFrame, *, simulated: bool) -> Dataset:
    """Sütunları seçer, sayıya çevirir ve sıralar; oturum 0'ı çıkarır."""
    people = _tidy(participants, PARTICIPANT_COLUMNS, [CODE])
    rows = _tidy(sessions, SESSION_COLUMNS, [CODE, "session_index"])
    return Dataset(people, rows[rows.session_index.between(1, CLOSING)].reset_index(drop=True), simulated)


def _read_tables(path: Path, names: Iterable[str]) -> dict[str, pd.DataFrame]:
    with zipfile.ZipFile(path) as archive:
        tables = {}
        for name in names:
            with archive.open(f"{name}.csv") as file:
                # Metin olarak okunur; "NA" gibi bir kod eksik değer sanılmasın.
                tables[name] = pd.read_csv(file, dtype=str, keep_default_na=False, na_values=[""])
        return tables


# zlib.error ve EOFError: bozuk içerik; RuntimeError: şifreli ZIP; diğerleri: ZIP değil ya da tablolar farklı
UNREADABLE = (
    OSError, zipfile.BadZipFile, zlib.error, EOFError, RuntimeError, KeyError, AttributeError, ValueError,
)  # fmt: skip


def _start_hour(sessions: pd.DataFrame) -> pd.Series:
    utc = pd.to_datetime(sessions.started_at_utc, format="ISO8601", utc=True)
    local = utc + pd.to_timedelta(pd.to_numeric(sessions.tz_offset_minutes), unit="min")
    return local.dt.hour + local.dt.minute / 60 + local.dt.second / 3600


def read_export(path: Path, *, demo: bool = False) -> Dataset:
    """Panelin dışa aktarımını okur: ya yalnızca gerçek ya da (`demo`) yalnızca örnek katılımcılar."""
    try:
        t = _read_tables(path, ("participants", "sessions", "session_metrics", "participant_metrics"))
        people = t["participants"]
        people = people[people.is_demo == ("true" if demo else "false")]
        people = people.merge(t["participant_metrics"], on=CODE, validate="one_to_one")
        sessions = t["sessions"].assign(start_hour=_start_hour(t["sessions"]))
        sessions = sessions.merge(t["session_metrics"], on=[CODE, "session_index"], validate="one_to_one")
        sessions = sessions[sessions[CODE].isin(people[CODE])]
        return make_dataset(people, sessions, simulated=demo)
    except FileNotFoundError as error:
        raise DatasetError(f"{path.name} bulunamadı.") from error
    except UNREADABLE as error:
        raise DatasetError(f"{path.name} okunamadı: panelden indirilen bir dışa aktarım ZIP'i değil.") from error
