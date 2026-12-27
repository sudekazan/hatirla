"""Ölçümlerin girdisi: bir oturumun, içindeki görev kayıtlarının ve denemelerin sade hâli."""

from dataclasses import dataclass
from typing import Any


@dataclass(frozen=True)
class TrialRow:
    phase: str
    stimulus: dict[str, Any]
    response: dict[str, Any] | None
    correct: bool | None
    rt_ms: float | None
    timed_out: bool


@dataclass(frozen=True)
class RunRow:
    task: str
    finished: bool  # bitiş zamanı var mı
    interrupted: bool
    restarted: bool
    trials: tuple[TrialRow, ...]


@dataclass(frozen=True)
class SessionRow:
    index: int
    completed: bool
    runs: tuple[RunRow, ...]
