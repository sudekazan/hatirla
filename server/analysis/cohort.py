"""Bilinen farklarla üretilmiş iki sahte grup: analiz paketini sınamak için.

Buradaki bütün değerler VARSAYIMDIR; literatürden ya da hastalardan gelmez. Analizin,
bilerek konan bir farkı bulup bulmadığını ve fark yokken uydurup uydurmadığını görmeye yarar.
"""

from collections.abc import Iterable, Mapping
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from typing import Any

import numpy as np
import pandas as pd

from analysis.dataset import CODE, Dataset, make_dataset
from analysis.metrics import LAST_DAILY, participant_metrics
from analysis.records import RunRow, SessionRow, TrialRow
from analysis.simulate import CLOSING, Profile, RtModel, simulate_sessions
from analysis.tables import (
    PARTICIPANT_METRIC_COLUMNS,
    SESSION_METRIC_COLUMNS,
    participant_metric_values,
    session_metric_values,
)

LAST_DATE = date(2027, 1, 15)
DROPOUT_P = 0.10
STATE_P = 0.012  # (uyku − yorgunluk) puanı başına doğru yanıt olasılığı
STATE_RT_MS = 6.0  # aynı puan başına tepki süresinin kısalması
MOCA_PER_GAIN = 8.0


@dataclass(frozen=True)
class GroupEffect:
    """HBB gibi davranan grubun sağlıklı gibi davranan gruptan farkı."""

    gain: float  # oturum 1'den 14'e doğru olasılığındaki artış
    rt_mean_ms: float
    rt_sd_ms: float  # kişi içi oynaklık
    moca: float


EFFECT = GroupEffect(gain=-0.197, rt_mean_ms=40, rt_sd_ms=25, moca=-4.5)
NO_EFFECT = GroupEffect(gain=0, rt_mean_ms=0, rt_sd_ms=0, moca=0)
START, GAIN = (0.36, 0.07), (0.45, 0.15)
RT_MEAN, RT_SD = (660.0, 60.0), (60.0, 15.0)
MOCA = (26.0, 2.0)


@dataclass(frozen=True)
class Person:
    code: str
    group: str
    moca_total: int
    profile: Profile


def _person(rng: np.random.Generator, number: int, group: str, effect: GroupEffect, seed: int) -> Person:
    start = float(np.clip(rng.normal(*START), 0.15, 0.6))
    mean_gain = GAIN[0] + effect.gain
    gain = float(np.clip(rng.normal(mean_gain, GAIN[1]), 0, 0.62))
    mean = float(rng.normal(RT_MEAN[0] + effect.rt_mean_ms, RT_MEAN[1]))
    sd = float(np.clip(rng.normal(RT_SD[0] + effect.rt_sd_ms, RT_SD[1]), 25, 200))
    moca = rng.normal(MOCA[0] + effect.moca, MOCA[1]) + MOCA_PER_GAIN * (gain - mean_gain)
    gaps = rng.choice(np.arange(2, LAST_DAILY + 1), size=rng.integers(0, 4), replace=False)
    last = int(rng.integers(6, LAST_DAILY)) if rng.random() < DROPOUT_P else CLOSING
    states = rng.integers(1, 6, size=(LAST_DAILY, 2))
    profile = Profile(
        name="Simüle kişi",
        seed=seed,
        age=int(rng.integers(60, 81)),
        sex=str(rng.choice(["K", "E"])),
        education_years=int(rng.integers(5, 16)),
        immediate_p=(start, start + gain),
        delayed_p=(0.7 * start, 0.7 * start + gain),
        flanker=RtModel(mean, sd, 0.8 * sd),
        incongruent_extra_ms=80,
        choice=RtModel(mean - 200, 0.7 * sd, 0.56 * sd),
        accuracy=0.96,
        timeout_p=0.005,
        span_limit=int(rng.integers(4, 7)),
        sleep=(3,),
        fatigue=(3,),
        start_hour=int(rng.integers(9, 20)),
        missed_days={int(s): 1 for s in gaps},
        last_session=last,
        states={i + 1: (int(s), int(f)) for i, (s, f) in enumerate(states)},
        state_p=STATE_P,
        state_rt_ms=STATE_RT_MS,
    )
    return Person(f"SIM{number:03d}", group, int(np.clip(round(moca), 0, 30)), profile)


def make_cohort(seed: int, effect: GroupEffect = EFFECT, *, per_group: int = 26) -> list[Person]:
    """Önce `saglikli`, sonra `hbb` grubu. Aynı girdi aynı kişileri verir."""
    rng = np.random.default_rng(seed)
    return [
        _person(rng, i + 1, "saglikli" if i < per_group else "hbb", NO_EFFECT if i < per_group else effect,
                seed * 100_000 + i)
        for i in range(2 * per_group)
    ]  # fmt: skip


def session_rows(bodies: Iterable[Mapping[str, Any]]) -> list[SessionRow]:
    """Telefonun gönderdiği biçimdeki oturumlardan ölçümlerin girdisi."""

    def trial(t: Mapping[str, Any]) -> TrialRow:
        return TrialRow(t["phase"], t["stimulus"], t["response"], t["correct"], t["rt_ms"], t["timed_out"])

    def run(r: Mapping[str, Any]) -> RunRow:
        finished = r["ended_at"] is not None
        return RunRow(r["task"], finished, r["interrupted"], r["restarted"], tuple(map(trial, r["trials"])))

    return [SessionRow(b["session_index"], b["completed"], tuple(map(run, b["task_runs"]))) for b in bodies]


def _start_hour(body: Mapping[str, Any]) -> float:
    local = datetime.fromisoformat(body["started_at"]) + timedelta(minutes=body["tz_offset_minutes"])
    return local.hour + local.minute / 60 + local.second / 3600


def cohort_dataset(people: Iterable[Person], stimuli: dict[int, dict]) -> Dataset:
    participants, sessions = [], []
    for person in people:
        bodies = simulate_sessions(person.profile, stimuli, last_date=LAST_DATE)
        metrics = participant_metrics(session_rows(bodies))
        participants.append(
            (person.code, person.group, person.profile.age, person.profile.education_years, person.moca_total,
             *participant_metric_values(metrics))
        )  # fmt: skip
        by_index = {b["session_index"]: b for b in bodies}
        for m in metrics.sessions:
            body = by_index[m.index]
            sessions.append(
                (person.code, m.index, body["gap_days"], body["sleep"], body["fatigue"], _start_hour(body),
                 *session_metric_values(m))
            )  # fmt: skip
    return make_dataset(
        pd.DataFrame(
            participants,
            columns=[CODE, "group", "age", "education_years", "moca_total", *PARTICIPANT_METRIC_COLUMNS],
        ),
        pd.DataFrame(
            sessions,
            columns=[CODE, "session_index", "gap_days", "sleep", "fatigue", "start_hour", *SESSION_METRIC_COLUMNS],
        ),
        simulated=True,
    )
