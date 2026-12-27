"""Ölçümlerin tablo hâli: dışa aktarım ve analiz aynı sütunları, aynı sırayla kullanır."""

from analysis.metrics import WEEKLY_METRICS, ParticipantMetrics, RtMetrics, SessionMetrics

_OBJECTS = ("immediate_correct", "delayed_correct", "immediate_rt_ms", "delayed_rt_ms")
_RT = ("accuracy", "mean_ms", "sd_ms", "cv")
_RT_COUNTS = ("timeouts", "dropped_fast", "dropped_outlier")
_SLOPES = ("immediate_linear", "immediate_log", "delayed_linear", "delayed_log")

SESSION_METRIC_COLUMNS: tuple[str, ...] = (
    *_OBJECTS,
    *(f"flanker_{c}" for c in _RT),
    "flanker_distractor_ms",
    *(f"flanker_{c}" for c in _RT_COUNTS),
    *(f"choice_{c}" for c in (*_RT, *_RT_COUNTS)),
    "span_longest",
    "span_correct_count",
    "interrupted_runs",
)
PARTICIPANT_METRIC_COLUMNS: tuple[str, ...] = (
    "immediate_slope_linear",
    "immediate_slope_log",
    "delayed_slope_linear",
    "delayed_slope_log",
    *(f"{name}_week{week}" for name in WEEKLY_METRICS for week in (1, 2)),
)


def _values(source: object | None, names: tuple[str, ...]) -> tuple:
    return tuple(getattr(source, n) if source is not None else None for n in names)


def session_metric_values(m: SessionMetrics) -> tuple:
    flanker: RtMetrics | None = m.flanker.rt if m.flanker else None
    return (
        *_values(m.objects, _OBJECTS),
        *_values(flanker, _RT),
        *_values(m.flanker, ("distractor_ms",)),
        *_values(flanker, _RT_COUNTS),
        *_values(m.choice, (*_RT, *_RT_COUNTS)),
        *_values(m.span, ("longest", "correct_count")),
        m.interrupted_runs,
    )


def participant_metric_values(m: ParticipantMetrics) -> tuple:
    return (*_values(m.slopes, _SLOPES), *(value for name in WEEKLY_METRICS for value in m.weekly[name]))
