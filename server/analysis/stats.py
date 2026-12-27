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
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from statsmodels.regression.mixed_linear_model import MixedLM

from analysis.dataset import CODE, Dataset
from analysis.metrics import LAST_DAILY, MIN_SLOPE_POINTS, WEEKLY_METRICS

HEALTHY, IMPAIRED = "saglikli", "hbb"
MIN_PER_GROUP = 10
MIN_PEOPLE = 10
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
    reason: str | None = None  # model hiç kurulmadıysa nedeni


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


def _fit_or_reason(sessions: pd.DataFrame, outcome: str, *, time: Time = "linear") -> MixedResult:
    """Verisi yetmeyen model diğerlerini engellemesin: tahmin yerine neden döner."""
    try:
        return fit_mixed(sessions, outcome, time=time)
    except NotEnoughData as reason:
        rows = sessions.dropna(subset=[outcome, *COVARIATES])
        dropped = len(sessions) - len(rows)
        return MixedResult(outcome, time, rows[CODE].nunique(), len(rows), dropped, None, None, {}, False, str(reason))


def h1(ds: Dataset) -> list[MixedResult]:
    """Öğrenme. İlki asıl analizdir (anlık doğru sayısı); diğer ikisi ek analizdir."""
    table = model_table(ds)
    return [
        fit_mixed(table, "immediate_correct"),
        _fit_or_reason(table, "immediate_correct", time="log"),
        _fit_or_reason(table[table.session_index >= 2], "delayed_correct"),
    ]


def h2(ds: Dataset) -> list[tuple[MixedResult, float | None]]:
    """Kişi içi değişkenlik; grup farkının p değerleri Holm ile düzeltilir."""
    table = model_table(ds)
    results = [_fit_or_reason(table, outcome) for outcome in VARIABILITY]
    if all(r.reason for r in results):
        raise NotEnoughData(results[0].reason)
    return list(zip(results, holm([r.group.p if r.group else None for r in results]), strict=True))


# --- Kişi düzeyi ---

# Oturum ölçümünün kişi ortalaması; gecikmeli hatırlama 2–15, diğerleri 1–14.
_MEANS = {
    "immediate_mean": "immediate_correct",
    "delayed_mean": "delayed_correct",
    "flanker_sd_mean": "flanker_sd_ms",
    "flanker_cv_mean": "flanker_cv",
    "choice_sd_mean": "choice_sd_ms",
    "choice_cv_mean": "choice_cv",
    "span_mean": "span_longest",
}
H3_MODELS = (
    ("a", ("immediate_s1",)),
    ("b", ("immediate_mean",)),
    ("c", ("immediate_mean", "immediate_slope", "flanker_cv_mean")),
)
VALIDITY = ("immediate_mean", "delayed_mean", "immediate_slope", "flanker_cv_mean", "choice_cv_mean", "span_mean")
EFFECT_SIZES = ("immediate_s1", "immediate_slope", *_MEANS)


def person_table(ds: Dataset) -> pd.DataFrame:
    """Kişi başına bir satır; dizin katılımcı kodudur."""
    people = ds.participants.set_index(CODE)
    table = people[["group", "age", "education_years", "moca_total"]].copy()
    table["immediate_slope"] = people.immediate_slope_linear
    first = ds.sessions[ds.sessions.session_index == 1].set_index(CODE)
    table["immediate_s1"] = first.immediate_correct
    daily = ds.sessions[ds.sessions.session_index <= LAST_DAILY]
    for name, column in _MEANS.items():
        rows = ds.sessions if column == "delayed_correct" else daily
        table[name] = rows.groupby(CODE)[column].mean()
    return table


@dataclass(frozen=True)
class EffectSize:
    metric: str
    n_healthy: int  # bu ölçümde verisi olan kişi
    n_impaired: int
    d: float | None


def effect_sizes(ds: Dataset) -> list[EffectSize]:
    """Kişi düzeyindeki ölçümlerde Cohen d (hbb − saglikli); her grupta verisi olan 10 kişi yoksa boş."""
    people = person_table(ds).dropna(subset=list(EFFECT_SIZES), how="all")
    _require_groups(people)
    out = []
    for name in EFFECT_SIZES:
        healthy, impaired = (people.loc[people.group == group, name].dropna() for group in (HEALTHY, IMPAIRED))
        enough = min(len(healthy), len(impaired)) >= MIN_PER_GROUP
        out.append(EffectSize(name, len(healthy), len(impaired), cohen_d(healthy, impaired) if enough else None))
    return out


# --- H3: grupları ayırt etme ---


@dataclass(frozen=True)
class AucResult:
    name: str
    features: tuple[str, ...]  # yaş ve eğitim her modelde ayrıca vardır
    n_people: int
    n_dropped: int
    auc: float
    low: float
    high: float
    y: np.ndarray  # 1: hbb
    scores: np.ndarray  # kişinin verisi olmadan kurulan modelin tahmini


def loo_predictions(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """Her kişi için, o kişi dışarıda bırakılarak kurulan modelin olasılık tahmini.

    Standartlaştırma da yalnızca eğitim kümesinden hesaplanır. Lojistik regresyon varsayılan
    ayardadır: L2 cezası, C = 1.
    """
    out = np.empty(len(y))
    for i in range(len(y)):
        train = np.arange(len(y)) != i
        model = make_pipeline(StandardScaler(), LogisticRegression()).fit(x[train], y[train])
        out[i] = model.predict_proba(x[i : i + 1])[0, 1]
    return out


def auc_with_ci(
    y: np.ndarray, scores: np.ndarray, *, n_boot: int = 2000, seed: int = 5
) -> tuple[float, float, float]:
    """AUC ve grup içinde yeniden örneklemeyle %95 aralığı."""
    positive, negative = scores[y == 1], scores[y == 0]
    difference = positive[:, None] - negative[None, :]
    wins = (difference > 0) + 0.5 * (difference == 0)
    rng = np.random.default_rng(seed)
    p, n = len(positive), len(negative)
    weights_p = rng.multinomial(p, np.full(p, 1 / p), size=n_boot) / p
    weights_n = rng.multinomial(n, np.full(n, 1 / n), size=n_boot) / n
    samples = np.einsum("bi,ij,bj->b", weights_p, wins, weights_n, optimize=True)
    low, high = np.percentile(samples, [2.5, 97.5])
    return float(wins.mean()), float(min(low, wins.mean())), float(min(max(high, wins.mean()), 1.0))


def h3(ds: Dataset) -> list[AucResult]:
    """Üç model aynı kişilerle kurulur: (a) oturum 1, (b) ortalama, (c) ortalama + eğim + değişkenlik."""
    people = person_table(ds)
    people = people[people.group.isin([HEALTHY, IMPAIRED])]
    needed = ["age", "education_years", *dict.fromkeys(f for _, features in H3_MODELS for f in features)]
    complete = people.dropna(subset=needed)
    _require_groups(complete)
    y = (complete.group == IMPAIRED).to_numpy(dtype=int)
    results = []
    for name, features in H3_MODELS:
        scores = loo_predictions(complete[["age", "education_years", *features]].to_numpy(dtype=float), y)
        results.append(
            AucResult(name, features, len(complete), len(people) - len(complete), *auc_with_ci(y, scores), y, scores)
        )
    return results


# --- H4: güvenirlik ---


@dataclass(frozen=True)
class IccResult:
    metric: str
    n_people: int
    n_dropped: int  # iki haftadan birinde verisi olmayan kişi
    icc: float | None
    low: float | None
    high: float | None
    mean_change: float | None  # hafta 2 − hafta 1


@dataclass(frozen=True)
class SlopeReliability:
    n_people: int
    n_dropped: int
    r: float | None  # tek ve çift oturumlardan hesaplanan eğimlerin korelasyonu
    corrected: float | None  # Spearman-Brown


def icc_consistency(table: np.ndarray) -> tuple[float, float, float] | None:
    """Tutarlılık ICC'si, ICC(3,1), ve %95 aralığı; satırlar kişi, sütunlar ölçümdür."""
    n, k = table.shape
    rows, columns, mean = table.mean(axis=1), table.mean(axis=0), table.mean()
    between = k * ((rows - mean) ** 2).sum() / (n - 1)
    error = ((table - rows[:, None] - columns[None, :] + mean) ** 2).sum() / ((n - 1) * (k - 1))
    tiny = 1e-12 * max(1.0, mean**2)
    if between <= tiny and error <= tiny:
        return None
    if error <= tiny:
        return 1.0, 1.0, 1.0

    def icc(f: float) -> float:
        return float((f - 1) / (f + k - 1))

    f, df_people, df_error = between / error, n - 1, (n - 1) * (k - 1)
    return (
        icc(f),
        icc(f / sp.f.ppf(0.975, df_people, df_error)),
        icc(f * sp.f.ppf(0.975, df_error, df_people)),
    )


def spearman_brown(r: float) -> float:
    """İki yarının korelasyonundan bütünün güvenirliği."""
    return 2 * r / (1 + r)


def _half_slopes(ds: Dataset, remainder: int) -> pd.Series:
    rows = ds.sessions[(ds.sessions.session_index <= LAST_DAILY) & (ds.sessions.session_index % 2 == remainder)]
    rows = rows.dropna(subset=["immediate_correct"])
    slopes = {
        code: np.polyfit(t.session_index, t.immediate_correct, 1)[0]
        for code, t in rows.groupby(CODE)
        if len(t) >= MIN_SLOPE_POINTS
    }
    return pd.Series(slopes, dtype=float)


def h4(ds: Dataset) -> tuple[list[IccResult], SlopeReliability]:
    people = ds.participants
    with_both = people.dropna(subset=["immediate_correct_week1", "immediate_correct_week2"])
    if len(with_both) < MIN_PEOPLE:
        raise NotEnoughData(f"İki haftada da verisi olan en az {MIN_PEOPLE} kişi gerekir (şu an {len(with_both)}).")
    weeks = []
    for metric in WEEKLY_METRICS:
        table = people[[f"{metric}_week1", f"{metric}_week2"]].dropna().to_numpy(dtype=float)
        icc = icc_consistency(table) if len(table) >= MIN_PEOPLE else None
        change = float((table[:, 1] - table[:, 0]).mean()) if len(table) else None
        weeks.append(IccResult(metric, len(table), len(people) - len(table), *(icc or (None, None, None)), change))

    halves = pd.concat([_half_slopes(ds, 1), _half_slopes(ds, 0)], axis=1).dropna()
    r = None
    if len(halves) >= MIN_PEOPLE and (halves.std() > 1e-9).all():
        r = float(np.corrcoef(halves[0], halves[1])[0, 1])
    corrected = spearman_brown(r) if r is not None and r > -1 else None
    return weeks, SlopeReliability(len(halves), len(people) - len(halves), r, corrected)


# --- MoCA ile ilişki ---


@dataclass(frozen=True)
class Correlation:
    metric: str
    n_people: int
    n_dropped: int  # MoCA'sı ya da ölçümü olmayan kişi
    rho: float | None
    p: float | None
    p_holm: float | None


def validity(ds: Dataset) -> list[Correlation]:
    """Ölçümlerin MoCA ile Spearman korelasyonu; p değerleri Holm ile düzeltilir."""
    everyone = person_table(ds)
    people = everyone.dropna(subset=["moca_total"])
    if len(people) < MIN_PEOPLE:
        raise NotEnoughData(f"MoCA puanı olan en az {MIN_PEOPLE} kişi gerekir (şu an {len(people)}).")
    found = []
    for metric in VALIDITY:
        pairs = people[["moca_total", metric]].dropna()
        rho = p = None
        if len(pairs) >= MIN_PEOPLE and (pairs.nunique() > 1).all():
            rho, p = map(float, sp.spearmanr(pairs.moca_total, pairs[metric]))
        found.append((metric, len(pairs), len(everyone) - len(pairs), rho, p))
    adjusted = holm([p for *_, p in found])
    return [Correlation(*row, p_holm) for row, p_holm in zip(found, adjusted, strict=True)]
