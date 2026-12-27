"""Simüle örnek katılımcılar: telefonun `POST /sessions` ile gönderdiği biçimde oturumlar.

Profiller yalnızca raporun nasıl göründüğünü göstermek içindir; bir tanıyı, grubu ya da
gerçek bir kişiyi temsil etmez. Görev kuralları, süreler ve deneme alanları mobil
uygulamadakiyle aynıdır (tasarım Bölüm 7 ve 8).
"""

import math
import random
import uuid
from collections.abc import Mapping
from dataclasses import dataclass, field
from datetime import UTC, date, datetime, time, timedelta
from typing import Any

STIMULUS_VERSION = "v1"
APP_VERSION = "1.0.0"
TZ_OFFSET_MINUTES = 180
CLOSING = 15

# Mobil uygulamadaki süreler (ms).
RESPONSE_TIMEOUT_MS = 3000
FIXATION_MS = 500
STUDY_MS, STUDY_GAP_MS = 3000, 500
RECALL_TIMEOUT_MS, RECALL_GAP_MS = 20000, 500
SPAN_LIT_MS, SPAN_GAP_MS, SPAN_BETWEEN_MS = 1000, 500, 1000
SPAN_IDLE_TIMEOUT_MS, SPAN_TIME_LIMIT_MS = 15000, 120000
CALIBRATION_WAITS_MS = (1500, 2700, 1200, 2100, 2900, 1000, 1800, 2400, 1300, 2600, 2000, 1600)
INTRO_MS = 8000  # görev öncesi yönerge

MIN_RT_MS = 180.0
EARLY_TAP_P = 0.01
TRIALS_BEFORE_CUT = 10  # kesilen görevde kaydedilmiş deneme sayısı
OTHER_SIDE = {"left": "right", "right": "left"}


@dataclass(frozen=True)
class RtModel:
    """Tepki süresi: normal dağılım + üstel kuyruk; `mean` ikisinin toplam ortalamasıdır."""

    mean: float
    sd: float
    tail: float


@dataclass(frozen=True)
class Profile:
    name: str
    seed: int
    age: int
    sex: str
    education_years: int
    immediate_p: tuple[float, float]  # oturum 1 → 14
    delayed_p: tuple[float, float]  # oturum 2 → 15
    flanker: RtModel
    incongruent_extra_ms: float
    choice: RtModel
    accuracy: float
    timeout_p: float
    span_limit: int  # bu uzunluğa kadar 0,9, sonrasında 0,25 olasılıkla doğru
    sleep: tuple[int, ...]
    fatigue: tuple[int, ...]
    start_hour: int = 10
    start_spread_min: int = 20
    missed_days: Mapping[int, int] = field(default_factory=dict)  # oturum → öncesinde kaçırılan gün
    cuts: Mapping[tuple[int, str], int] = field(default_factory=dict)  # (oturum, görev) → kesilme
    helped: frozenset[int] = frozenset()  # "tek başına" sorusuna Hayır denen oturumlar
    incomplete: frozenset[int] = frozenset()  # son görevden önce bırakılan oturumlar
    last_session: int = CLOSING  # katılımcı daha önce bıraktıysa yaptığı son oturum
    states: Mapping[int, tuple[int, int]] = field(default_factory=dict)  # oturum → (uyku, yorgunluk)
    state_p: float = 0.0  # (uyku − yorgunluk) puanı başına nesne–konumda doğru olasılığı
    state_rt_ms: float = 0.0  # aynı puan başına tepki süresinin kısalması

    def state(self, session: int) -> int:
        sleep, fatigue = self.states.get(session, (0, 0))
        return sleep - fatigue


DEMO_PROFILES = (
    Profile(
        name="Düzenli öğrenen",
        seed=101,
        age=68,
        sex="K",
        education_years=8,
        immediate_p=(0.38, 0.97),
        delayed_p=(0.25, 0.92),
        flanker=RtModel(640, 60, 50),
        incongruent_extra_ms=70,
        choice=RtModel(440, 40, 35),
        accuracy=0.97,
        timeout_p=0.002,
        span_limit=5,
        sleep=(4, 4, 4, 5, 3),
        fatigue=(2, 2, 1, 2, 3),
    ),
    Profile(
        name="Değişken tepki süreli",
        seed=202,
        age=72,
        sex="E",
        education_years=5,
        immediate_p=(0.35, 0.75),
        delayed_p=(0.20, 0.65),
        flanker=RtModel(700, 150, 140),
        incongruent_extra_ms=95,
        choice=RtModel(500, 110, 100),
        accuracy=0.92,
        timeout_p=0.02,
        span_limit=4,
        sleep=(1, 2, 3, 4, 5),
        fatigue=(1, 2, 3, 4, 5),
        start_hour=11,
        start_spread_min=90,
        cuts={(5, "flanker"): 1},
        helped=frozenset({10}),
    ),
    Profile(
        name="Gün kaçıran",
        seed=303,
        age=65,
        sex="K",
        education_years=11,
        immediate_p=(0.35, 0.85),
        delayed_p=(0.20, 0.75),
        flanker=RtModel(660, 80, 60),
        incongruent_extra_ms=80,
        choice=RtModel(460, 50, 45),
        accuracy=0.95,
        timeout_p=0.01,
        span_limit=5,
        sleep=(3, 4, 3, 4, 2),
        fatigue=(2, 3, 3, 2, 4),
        start_hour=18,
        start_spread_min=45,
        missed_days={4: 2, 9: 1, 12: 1},
        cuts={(9, "choice_rt"): 2},
        incomplete=frozenset({9}),
    ),
)


def _ms(value: float) -> float:
    return round(value, 2)


class _Clock:
    """Uygulamanın tekdüze saati: oturum başından bu yana geçen ms."""

    def __init__(self, started_at: datetime):
        self.started_at = started_at
        self.now = 2000.0

    def wait(self, ms: float) -> None:
        self.now += ms

    def wall(self) -> str:
        return (self.started_at + timedelta(milliseconds=self.now)).isoformat()


class _Simulator:
    def __init__(self, profile: Profile):
        self.p = profile
        self.rng = random.Random(profile.seed)
        self.clock = _Clock(datetime.now(UTC))

    # --- Denemeler ---

    def _trial(self, index: int, phase: str, stimulus: dict) -> dict[str, Any]:
        return {
            "index": index,
            "phase": phase,
            "stimulus": stimulus,
            "response": None,
            "correct": None,
            "onset_ms": _ms(self.clock.now),
            "response_ms": None,
            "rt_ms": None,
            "raw_event_ms": None,
            "timed_out": False,
        }

    def _answer(self, trial: dict, rt: float, response: dict, correct: bool | None) -> None:
        self.clock.wait(rt)
        at = _ms(self.clock.now)
        trial.update(
            response=response,
            correct=correct,
            response_ms=at,
            rt_ms=_ms(at - trial["onset_ms"]),
            raw_event_ms=_ms(at + self.rng.uniform(1, 5)),
        )

    def _time_out(self, trial: dict, after_ms: float) -> None:
        self.clock.wait(after_ms)
        trial.update(correct=False, timed_out=True)

    def _rt(self, model: RtModel, extra: float = 0.0) -> float:
        if self.rng.random() < EARLY_TAP_P:
            return self.rng.uniform(110, 140)
        rt = self.rng.gauss(model.mean - model.tail + extra, model.sd) + self.rng.expovariate(1 / model.tail)
        return min(max(rt, MIN_RT_MS), RESPONSE_TIMEOUT_MS - 50)

    def _two_choice(self, stimulus_set: dict, session: int, side_key: str, model: RtModel) -> list[dict]:
        """Oklu dikkat ve seçimli tepki: ısınma ve test denemeleri."""
        practice = session == 0
        warmup = len(stimulus_set["warmup"])
        out = []
        for i, stimulus in enumerate(stimulus_set["warmup"] + stimulus_set["trials"]):
            self.clock.wait(stimulus.get("wait_ms", FIXATION_MS))
            phase = "practice" if practice else ("warmup" if i < warmup else "test")
            trial = self._trial(i, phase, dict(stimulus))
            target = stimulus[side_key]
            if self.rng.random() < self.p.timeout_p:
                self._time_out(trial, RESPONSE_TIMEOUT_MS)
            else:
                extra = -self.p.state_rt_ms * self.p.state(session)
                if "congruent" in stimulus:
                    half = self.p.incongruent_extra_ms / 2
                    extra += -half if stimulus["congruent"] else half
                correct = self.rng.random() < self.p.accuracy
                side = target if correct else OTHER_SIDE[target]
                self._answer(trial, self._rt(model, extra), {"side": side}, correct)
            self.clock.wait(stimulus.get("iti_ms", 0))
            out.append(trial)
        return out

    def _learned(self, ends: tuple[float, float], step: int, session: int) -> float:
        """Öğrenme eğrisi: başta hızlı, sonra yavaşlayan artış (step 0–13); o günün durumu eklenir."""
        t = min(max(step, 0), 13) / 13
        p = ends[0] + (ends[1] - ends[0]) * (1 - math.exp(-2 * t)) / (1 - math.exp(-2))
        return min(max(p + self.p.state_p * self.p.state(session), 0.0), 1.0)

    def _object_location(self, stimulus_set: dict, session: int) -> list[dict]:
        practice = session == 0
        cells = {pair["object"]: pair["cell"] for pair in stimulus_set["pairs"]}
        out: list[dict] = []

        def new_trial(part: str, obj: str) -> dict:
            stimulus: dict[str, Any] = {"object": obj, "cell": cells[obj]}
            if practice:
                stimulus["part"] = part
            trial = self._trial(len(out), "practice" if practice else part, stimulus)
            out.append(trial)
            return trial

        def recall(part: str, order: list[str] | None, p_correct: float) -> None:
            for obj in order or []:
                trial = new_trial(part, obj)
                if self.rng.random() < self.p.timeout_p / 2:
                    self._time_out(trial, RECALL_TIMEOUT_MS)
                else:
                    correct = self.rng.random() < p_correct
                    wrong = [c for c in range(16) if c != cells[obj]]
                    cell = cells[obj] if correct else self.rng.choice(wrong)
                    rt = self.rng.gauss(1500 if correct else 2400, 350) + self.rng.expovariate(1 / 500)
                    self._answer(trial, max(rt, 600), {"cell": cell}, correct)
                self.clock.wait(RECALL_GAP_MS)

        recall("delayed_recall", stimulus_set["delayed_recall_order"], self._learned(self.p.delayed_p, session - 2, session))
        for obj in stimulus_set["study_order"] or []:
            new_trial("study", obj)
            self.clock.wait(STUDY_MS + STUDY_GAP_MS)
        recall(
            "immediate_recall",
            stimulus_set["immediate_recall_order"],
            0.9 if practice else self._learned(self.p.immediate_p, session - 1, session),
        )
        return out

    def _spatial_span(self, stimulus_set: dict, session: int) -> list[dict]:
        practice = session == 0
        started = self.clock.now
        out: list[dict] = []
        for i, sequence in enumerate(stimulus_set["sequences"]):
            length = len(sequence)
            self.clock.wait(length * (SPAN_LIT_MS + SPAN_GAP_MS))
            trial = self._trial(i, "practice" if practice else "test", {"sequence": list(sequence), "length": length})
            if self.rng.random() < (0.9 if length <= self.p.span_limit else 0.25):
                taps, correct = list(sequence), True
            else:
                taps, correct = [*sequence[:-2], sequence[-1], sequence[-2]], False
            if not correct and self.rng.random() < 0.1:
                self._time_out(trial, SPAN_IDLE_TIMEOUT_MS)
                trial["response"] = {"taps": taps[:-1]}
            else:
                rt = sum(max(self.rng.gauss(700, 120), 350) for _ in taps)
                self._answer(trial, rt, {"taps": taps}, correct)
                trial["raw_event_ms"] = None  # telefon dizide ham olay zamanı yazmaz
            out.append(trial)
            if not practice:
                both_wrong = i % 2 == 1 and not out[i]["correct"] and not out[i - 1]["correct"]
                if both_wrong or self.clock.now - started > SPAN_TIME_LIMIT_MS:
                    break
            self.clock.wait(SPAN_BETWEEN_MS)
        return out

    def _calibration(self) -> tuple[dict, dict]:
        self.clock.wait(2000)
        summary = {
            "refresh_rate_hz": _ms(self.rng.uniform(59.7, 60.1)),
            "frame_interval_mean_ms": _ms(self.rng.uniform(16.64, 16.72)),
            "frame_interval_sd_ms": _ms(self.rng.uniform(0.2, 0.6)),
            "frame_interval_max_ms": _ms(self.rng.uniform(17.5, 21.0)),
            "frames_measured": 120,
        }
        started_at = self.clock.wall()
        trials = []
        simple = RtModel(self.p.choice.mean - 110, self.p.choice.sd * 0.8, self.p.choice.tail * 0.8)
        for i, wait_ms in enumerate(CALIBRATION_WAITS_MS):
            self.clock.wait(wait_ms)
            trial = self._trial(i, "test", {"wait_ms": wait_ms})
            self._answer(trial, self._rt(simple), {"tap": True}, None)
            trials.append(trial)
        return summary, self._run("calibration", "calibration-v1", started_at, trials)

    # --- Görev kayıtları ve oturum ---

    def _run(self, task: str, set_id: str, started_at: str, trials: list[dict], **flags: bool) -> dict:
        return {
            "task": task,
            "set_id": set_id,
            "started_at": started_at,
            "ended_at": self.clock.wall(),
            "interrupted": flags.get("interrupted", False),
            "restarted": flags.get("restarted", False),
            "trials": trials,
        }

    def _task_trials(self, task: str, stimulus_set: dict, session: int) -> list[dict]:
        if task == "flanker":
            return self._two_choice(stimulus_set, session, "target", self.p.flanker)
        if task == "choice_rt":
            return self._two_choice(stimulus_set, session, "side", self.p.choice)
        if task == "object_location":
            return self._object_location(stimulus_set, session)
        return self._spatial_span(stimulus_set, session)

    def _task_runs(self, task: str, stimulus_set: dict, session: int) -> list[dict]:
        """Görev; profilde kesinti varsa önce kesilen kayıt(lar). İki kez kesilen görev bırakılır."""
        cuts = self.p.cuts.get((session, task), 0)
        runs = []
        for attempt in range(min(cuts + 1, 2)):
            self.clock.wait(INTRO_MS)
            started_at = self.clock.wall()
            trials = self._task_trials(task, stimulus_set, session)
            interrupted = attempt < cuts
            if interrupted:
                trials = trials[:TRIALS_BEFORE_CUT]
            runs.append(
                self._run(
                    task,
                    stimulus_set["set_id"],
                    started_at,
                    trials,
                    interrupted=interrupted,
                    restarted=attempt > 0,
                )
            )
        return runs

    def session(self, index: int, stimuli: dict, day: date, gap_days: int | None) -> dict:
        minutes = self.p.start_hour * 60 + self.rng.randint(-self.p.start_spread_min, self.p.start_spread_min)
        local_start = datetime.combine(day, time(), UTC) + timedelta(minutes=minutes, seconds=self.rng.randint(0, 59))
        started_at = local_start - timedelta(minutes=TZ_OFFSET_MINUTES)
        self.clock = _Clock(started_at)

        daily = 1 <= index < CLOSING
        completed = index not in self.p.incomplete
        calibration, runs = None, []
        if index == 0:
            calibration, run = self._calibration()
            runs.append(run)
        if daily:
            self.clock.wait(15000)  # ön sorular
        tasks = list(stimuli["tasks"].items())
        for task, stimulus_set in tasks if completed else tasks[:-1]:
            runs += self._task_runs(task, stimulus_set, index)
        self.clock.wait(5000)
        session_id = str(uuid.UUID(int=self.rng.getrandbits(128), version=4))
        sleep = fatigue = None
        if index in self.p.states and daily:
            sleep, fatigue = self.p.states[index]
        elif daily:
            sleep, fatigue = self.rng.choice(self.p.sleep), self.rng.choice(self.p.fatigue)
        return {
            "id": session_id,
            "session_index": index,
            "local_date": day.isoformat(),
            "started_at": started_at.isoformat(),
            "ended_at": self.clock.wall() if completed else None,
            "tz_offset_minutes": TZ_OFFSET_MINUTES,
            "gap_days": gap_days,
            "sleep": sleep,
            "fatigue": fatigue,
            "alone": index not in self.p.helped if daily and completed else None,
            "completed": completed,
            "stimulus_version": STIMULUS_VERSION,
            "app_version": APP_VERSION,
            "calibration": calibration,
            "task_runs": runs,
        }


def simulate_sessions(profile: Profile, stimuli: dict[int, dict], *, last_date: date) -> list[dict]:
    """Oturumların gövdeleri; son oturum `last_date` günündedir. Aynı girdi aynı sonucu verir."""
    gaps = {i: 1 + profile.missed_days.get(i, 0) for i in range(1, profile.last_session + 1)}
    simulator = _Simulator(profile)
    out = []
    day = last_date - timedelta(days=sum(gaps.values()))
    for index in range(profile.last_session + 1):
        day += timedelta(days=gaps.get(index, 0))
        out.append(simulator.session(index, stimuli[index], day, gaps.get(index)))
    return out
