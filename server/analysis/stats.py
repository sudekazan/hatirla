"""Tasarım Bölüm 13'teki istatistiksel analizler.

- H1: öğrenme, H2: değişkenlik — karma etkili modeller
- H3: grupları ayırt etme — birini dışarıda bırak çapraz doğrulamalı lojistik regresyon
- H4: güvenirlik — ICC ve eğim güvenirliği; MoCA ile Spearman korelasyonu

Boş sonuç `None`'dır. Analiz yapılamıyorsa `NotEnoughData` verilir.
"""

import math
import warnings
from collections.abc import Sequence
from dataclasses import dataclass
from typing import Literal

import numpy as np
import pandas as pd
from scipy import stats as sp
from statsmodels.regression.mixed_linear_model import MixedLM

from analysis.dataset import CODE, Dataset
from analysis.metrics import LAST_DAILY

HEALTHY, IMPAIRED = "saglikli", "hbb"
MIN_PER_GROUP = 10
MIDDLE = (1 + LAST_DAILY) / 2  # grup farkının okunduğu yer: dönemin ortası
COVARIATES = ("age", "education_years", "sleep", "fatigue", "start_hour", "missed_days")
VARIABILITY = ("flanker_sd_ms", "flanker_cv", "choice_sd_ms", "choice_cv")
Time = Literal["linear", "log"]


class NotEnoughData(ValueError):
    """Analiz için veri yetersiz; iletisi sonuç sayfasında gösterilir."""


@dataclass(frozen=True)
class Estimate:
    value: float
    low: float  # %95 güven aralığı
    high: float
    p: float


@dataclass(frozen=True)
class MixedResult:
    outcome: str
    time: Time
    n_people: int
    n_sessions: int
    n_dropped: int  # değeri eksik olduğu için çıkarılan oturum
    interaction: Estimate | None  # hbb eğimi − saglikli eğimi
    group: Estimate | None  # hbb − saglikli, dönemin ortasında
    covariates: dict[str, Estimate]
    converged: bool


# --- Küçük hesaplar ---


def _finite(values: Sequence[float]) -> np.ndarray:
    array = np.asarray(values, dtype=float)
    return array[np.isfinite(array)]


def holm(ps: Sequence[float | None]) -> list[float | None]:
    """Holm düzeltmesi; boş p değeri sayılmaz ve boş kalır."""
    order = sorted((p, i) for i, p in enumerate(ps) if p is not None)
    out: list[float | None] = [None] * len(ps)
    highest = 0.0
    for rank, (p, i) in enumerate(order):
        highest = max(highest, min(p * (len(order) - rank), 1.0))
        out[i] = highest
    return out


def cohen_d(a: Sequence[float], b: Sequence[float]) -> float | None:
    """(b − a) ÷ birleşik standart sapma."""
    a, b = _finite(a), _finite(b)
    if len(a) < 2 or len(b) < 2:
        return None
    pooled = ((len(a) - 1) * a.var(ddof=1) + (len(b) - 1) * b.var(ddof=1)) / (len(a) + len(b) - 2)
    return float((b.mean() - a.mean()) / math.sqrt(pooled)) if pooled > 0 else None


def _require_groups(people: pd.DataFrame) -> None:
    counts = people.group.value_counts()
    healthy, impaired = int(counts.get(HEALTHY, 0)), int(counts.get(IMPAIRED, 0))
    if min(healthy, impaired) < MIN_PER_GROUP:
        raise NotEnoughData(
            f"Her grupta verisi tam en az {MIN_PER_GROUP} kişi gerekir (sağlıklı: {healthy}, HBB: {impaired})."
        )


# --- H1 ve H2: karma etkili modeller ---


def model_table(ds: Dataset) -> pd.DataFrame:
    """İki grubun günlük oturumları (1–14) ve kişi özellikleri."""
    people = ds.participants.loc[ds.participants.group.isin([HEALTHY, IMPAIRED])]
    table = ds.sessions.merge(people[[CODE, "group", "age", "education_years"]], on=CODE)
    table = table[table.session_index <= LAST_DAILY]
    return table.assign(missed_days=(table.gap_days - 1).clip(lower=0))


def fit_mixed(sessions: pd.DataFrame, outcome: str, *, time: Time = "linear") -> MixedResult:
    """`outcome ~ oturum × grup + ortak değişkenler`; kişi başına rastgele sabit ve eğim.

    p değerleri ve aralıklar, serbestlik derecesi kişi sayısı − 2 olan t dağılımındandır:
    grup karşılaştırmasında bilgi oturum değil kişi sayısı kadardır.
    """
    rows = sessions.dropna(subset=[outcome, *COVARIATES])
    people = rows.drop_duplicates(CODE)
    _require_groups(people)

    def result(converged: bool, interaction=None, group=None, covariates=None) -> MixedResult:
        return MixedResult(
            outcome, time, len(people), len(rows), len(sessions) - len(rows), interaction, group,
            covariates or {}, converged,
        )  # fmt: skip

    y = rows[outcome].to_numpy(dtype=float)
    y_scale = y.std()
    if y_scale <= 1e-12 * max(1.0, abs(y.mean())):
        return result(False)  # hiç değişmeyen ölçümün modeli yoktur

    # Çözüm kararlı olsun diye her değişken ölçeklenir; sonuçlar özgün birime çevrilir.
    x = rows.session_index.to_numpy(dtype=float) - MIDDLE
    if time == "log":
        x = np.log(rows.session_index.to_numpy(dtype=float)) - math.log(MIDDLE)
    x_scale = x.std()
    x = x / x_scale
    group = (rows.group == IMPAIRED).to_numpy(dtype=float)
    columns = [np.ones_like(x), x, group, x * group]
    kept = {}
    for name in COVARIATES:
        values = rows[name].to_numpy(dtype=float)
        if values.std() > 0:
            kept[name] = (len(columns), values.std())
            columns.append((values - values.mean()) / values.std())

    model = MixedLM(
        (y - y.mean()) / y_scale, np.column_stack(columns), rows[CODE].to_numpy(),
        exog_re=np.column_stack([np.ones_like(x), x]),
    )  # fmt: skip
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")  # yakınsama ayrıca denetlenir
            fit = model.fit(reml=True, method=["powell", "lbfgs"])
            effects, errors = np.asarray(fit.fe_params), np.asarray(fit.bse_fe)
    except np.linalg.LinAlgError:
        return result(False)
    if not fit.converged or not np.all(np.isfinite(errors)) or np.any(errors <= 0):
        return result(False)

    df = len(people) - 2
    margin = sp.t.ppf(0.975, df)

    def estimate(i: int, unit: float) -> Estimate:
        value, error = float(effects[i]), float(errors[i])
        k = float(y_scale / unit)
        return Estimate(
            value * k, float(value - margin * error) * k, float(value + margin * error) * k,
            float(2 * sp.t.sf(abs(value / error), df)),
        )  # fmt: skip

    return result(
        True, estimate(3, x_scale), estimate(2, 1.0), {name: estimate(i, unit) for name, (i, unit) in kept.items()}
    )


def h1(ds: Dataset) -> list[MixedResult]:
    """Öğrenme. İlki asıl analizdir (anlık doğru sayısı); diğer ikisi ek analizdir."""
    table = model_table(ds)
    return [
        fit_mixed(table, "immediate_correct"),
        fit_mixed(table, "immediate_correct", time="log"),
        fit_mixed(table[table.session_index >= 2], "delayed_correct"),
    ]


def h2(ds: Dataset) -> list[tuple[MixedResult, float | None]]:
    """Kişi içi değişkenlik; grup farkının p değerleri Holm ile düzeltilir."""
    table = model_table(ds)
    results = [fit_mixed(table, outcome) for outcome in VARIABILITY]
    return list(zip(results, holm([r.group.p if r.group else None for r in results]), strict=True))
