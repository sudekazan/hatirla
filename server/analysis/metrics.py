"""Oturum ve katılımcı düzeyindeki ölçümler (tasarım Bölüm 8 ve 13).

Boş ölçüm `None`'dır ve "veri yok" demektir; 0 ise ölçülmüş bir sonuçtur.
"""

import math
from collections.abc import Callable, Iterable, Sequence
from dataclasses import dataclass

import numpy as np

from analysis.cleaning import clean_rts
from analysis.records import RunRow, SessionRow, TrialRow

LAST_DAILY = 14
CLOSING = 15
MIN_SLOPE_POINTS = 3


@dataclass(frozen=True)
class RtMetrics:
    n_test: int
    accuracy: float | None
    timeouts: int
    mean_ms: float | None
    sd_ms: float | None
    cv: float | None
    dropped_fast: int
    dropped_outlier: int


@dataclass(frozen=True)
class FlankerMetrics:
    rt: RtMetrics
    distractor_ms: float | None


@dataclass(frozen=True)
class ObjectMetrics:
    immediate_correct: int | None
    delayed_correct: int | None
    immediate_rt_ms: float | None
    delayed_rt_ms: float | None


@dataclass(frozen=True)
class SpanMetrics:
    longest: int
    correct_count: int


@dataclass(frozen=True)
class SessionMetrics:
    index: int
    objects: ObjectMetrics | None
    flanker: FlankerMetrics | None
    choice: RtMetrics | None
    span: SpanMetrics | None
    interrupted_runs: int  # kesilen ya da bitirilmeden kapanan görev kaydı
    delayed_after_restudy: bool  # gecikmeli soru, nesneler o gün yeniden gösterildikten sonra mı soruldu


@dataclass(frozen=True)
class Slopes:
    """Doğru sayısının oturum sırasına göre eğimi: doğrusal ve ln(oturum) ile."""

    immediate_linear: float | None
    immediate_log: float | None
    delayed_linear: float | None
    delayed_log: float | None


@dataclass(frozen=True)
class ParticipantMetrics:
    sessions: tuple[SessionMetrics, ...]
    slopes: Slopes
    weekly: dict[str, tuple[float | None, float | None]]


def _mean(values: Sequence[float]) -> float | None:
    return float(np.mean(values)) if values else None


def pick_run(session: SessionRow, task: str) -> RunRow | None:
    """Görevin kesilmeden biten son kaydı; yoksa o oturumda bu görevin ölçümü yoktur."""
    usable = [r for r in session.runs if r.task == task and r.finished and not r.interrupted]
    return usable[-1] if usable else None


def _test_trials(trials: Iterable[TrialRow]) -> list[TrialRow]:
    return [t for t in trials if t.phase == "test"]


def _is_valid_rt(t: TrialRow) -> bool:
    return bool(t.correct) and not t.timed_out and t.rt_ms is not None


def _kept_trials(trials: Iterable[TrialRow]) -> tuple[list[TrialRow], int, int]:
    """Temizlemeden geçen doğru denemeler ve atılan sayıları."""
    valid = [t for t in _test_trials(trials) if _is_valid_rt(t)]
    clean = clean_rts(t.rt_ms for t in valid)
    allowed = set(clean.kept)
    return [t for t in valid if t.rt_ms in allowed], clean.dropped_fast, clean.dropped_outlier


def rt_metrics(trials: Iterable[TrialRow]) -> RtMetrics:
    tests = _test_trials(trials)
    kept, fast, outlier = _kept_trials(tests)
    rts = [t.rt_ms for t in kept]
    mean = _mean(rts)
    sd = float(np.std(rts, ddof=1)) if len(rts) >= 2 else None
    return RtMetrics(
        n_test=len(tests),
        accuracy=sum(1 for t in tests if t.correct) / len(tests) if tests else None,
        timeouts=sum(1 for t in tests if t.timed_out),
        mean_ms=mean,
        sd_ms=sd,
        cv=sd / mean if sd is not None and mean else None,
        dropped_fast=fast,
        dropped_outlier=outlier,
    )


def _flanker(run: RunRow) -> FlankerMetrics:
    kept, _, _ = _kept_trials(run.trials)
    congruent = _mean([t.rt_ms for t in kept if t.stimulus.get("congruent") is True])
    incongruent = _mean([t.rt_ms for t in kept if t.stimulus.get("congruent") is False])
    effect = None if congruent is None or incongruent is None else incongruent - congruent
    return FlankerMetrics(rt=rt_metrics(run.trials), distractor_ms=effect)


def _objects(run: RunRow) -> ObjectMetrics:
    def part(phase: str) -> tuple[int | None, float | None]:
        trials = [t for t in run.trials if t.phase == phase]
        if not trials:
            return None, None
        times = [t.rt_ms for t in trials if not t.timed_out and t.rt_ms is not None]
        return sum(1 for t in trials if t.correct), _mean(times)

    immediate, immediate_rt = part("immediate_recall")
    delayed, delayed_rt = part("delayed_recall")
    return ObjectMetrics(immediate, delayed, immediate_rt, delayed_rt)


def _span_length(t: TrialRow) -> int:
    """Dizinin uzunluğu. Uyaran serbest biçimlidir: alan eksik ya da bozuksa dizinin kendisi sayılır."""
    length = t.stimulus.get("length")
    if type(length) is int:
        return length
    sequence = t.stimulus.get("sequence")
    return len(sequence) if isinstance(sequence, list) else 0


def _span(run: RunRow) -> SpanMetrics:
    lengths = [_span_length(t) for t in _test_trials(run.trials) if t.correct]
    return SpanMetrics(longest=max(lengths, default=0), correct_count=len(lengths))


def _delayed_after_restudy(session: SessionRow) -> bool:
    """Görev, nesneler gösterildikten sonra kesilip baştan yapıldıysa gecikmeli soru kısa süre sonra
    yeniden sorulmuştur; sonuç bir önceki günün hatırlanması değildir."""
    chosen = pick_run(session, "object_location")
    if chosen is None or not any(t.phase == "delayed_recall" for t in chosen.trials):
        return False
    position = next(i for i, r in enumerate(session.runs) if r is chosen)
    earlier = session.runs[:position]
    return any(r.task == "object_location" and any(t.phase == "study" for t in r.trials) for r in earlier)


def session_metrics(session: SessionRow) -> SessionMetrics:
    def measure(task: str, phases: tuple[str, ...], build: Callable):
        run = pick_run(session, task)
        if run is None or not any(t.phase in phases for t in run.trials):
            return None
        return build(run)

    return SessionMetrics(
        index=session.index,
        objects=measure("object_location", ("immediate_recall", "delayed_recall"), _objects),
        flanker=measure("flanker", ("test",), _flanker),
        choice=measure("choice_rt", ("test",), lambda r: rt_metrics(r.trials)),
        span=measure("spatial_span", ("test",), _span),
        interrupted_runs=sum(1 for r in session.runs if r.interrupted or not r.finished),
        delayed_after_restudy=_delayed_after_restudy(session),
    )


def _slope(points: list[tuple[float, float]]) -> float | None:
    if len(points) < MIN_SLOPE_POINTS:
        return None
    x, y = np.array(points, dtype=float).T
    dx = x - x.mean()
    return float((dx * (y - y.mean())).sum() / (dx**2).sum())


def _slopes(sessions: Sequence[SessionMetrics]) -> Slopes:
    immediate = [
        (s.index, s.objects.immediate_correct)
        for s in sessions
        if s.index <= LAST_DAILY and s.objects and s.objects.immediate_correct is not None
    ]
    delayed = [
        (s.index, s.objects.delayed_correct)
        for s in sessions
        if s.objects and s.objects.delayed_correct is not None
    ]

    def log(points: list[tuple[int, int]]) -> list[tuple[float, float]]:
        return [(math.log(x), y) for x, y in points]

    return Slopes(_slope(immediate), _slope(log(immediate)), _slope(delayed), _slope(log(delayed)))


# Haftalık ortalaması alınan ölçümler; değeri olmayan oturum ortalamaya girmez.
_WEEKLY: dict[str, Callable[[SessionMetrics], float | None]] = {
    "immediate_correct": lambda s: s.objects and s.objects.immediate_correct,
    "delayed_correct": lambda s: s.objects and s.objects.delayed_correct,
    "flanker_mean_ms": lambda s: s.flanker and s.flanker.rt.mean_ms,
    "flanker_cv": lambda s: s.flanker and s.flanker.rt.cv,
    "distractor_ms": lambda s: s.flanker and s.flanker.distractor_ms,
    "choice_mean_ms": lambda s: s.choice and s.choice.mean_ms,
    "choice_cv": lambda s: s.choice and s.choice.cv,
    "span_longest": lambda s: s.span and s.span.longest,
}
WEEKLY_METRICS = tuple(_WEEKLY)


def _weekly(sessions: Sequence[SessionMetrics]) -> dict[str, tuple[float | None, float | None]]:
    def mean_of(get: Callable, first: int, last: int) -> float | None:
        values = [get(s) for s in sessions if first <= s.index <= last]
        return _mean([v for v in values if v is not None])

    return {name: (mean_of(get, 1, 7), mean_of(get, 8, LAST_DAILY)) for name, get in _WEEKLY.items()}


def participant_metrics(sessions: Iterable[SessionRow]) -> ParticipantMetrics:
    """Oturum 1–15'in ölçümleri; oturum 0 (kurulum ve alıştırma) hesaba girmez."""
    rows = sorted((s for s in sessions if 1 <= s.index <= CLOSING), key=lambda s: s.index)
    measured = tuple(session_metrics(s) for s in rows)
    return ParticipantMetrics(sessions=measured, slopes=_slopes(measured), weekly=_weekly(measured))
