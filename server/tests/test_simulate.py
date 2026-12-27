"""Örnek verinin simülasyonu: telefonun gönderdiği biçimle ve görev kurallarıyla aynı mı?"""

import json
import statistics
from collections import Counter
from datetime import date, timedelta
from pathlib import Path

import pytest

from analysis.metrics import participant_metrics
from analysis.records import RunRow, SessionRow, TrialRow
from analysis.simulate import DEMO_PROFILES, simulate_sessions
from app.api.schemas import SessionUpload
from tools.generate_stimuli import generate

LAST = date(2027, 3, 1)
FULL_FIXTURE = Path(__file__).resolve().parents[2] / "mobile/test/fixtures/session_upload_full_v1.json"
STIMULI = generate()
SIMULATED = {p.name: simulate_sessions(p, STIMULI, last_date=LAST) for p in DEMO_PROFILES}

per_profile = pytest.mark.parametrize("sessions", SIMULATED.values(), ids=SIMULATED.keys())


def rows_from_payloads(payloads):
    return [
        SessionRow(
            index=s["session_index"],
            completed=s["completed"],
            runs=tuple(
                RunRow(
                    task=r["task"],
                    finished=r["ended_at"] is not None,
                    interrupted=r["interrupted"],
                    restarted=r["restarted"],
                    trials=tuple(
                        TrialRow(
                            t["phase"], t["stimulus"], t["response"], t["correct"], t["rt_ms"], t["timed_out"]
                        )
                        for t in r["trials"]
                    ),
                )
                for r in s["task_runs"]
            ),
        )
        for s in payloads
    ]


def _phases(session, task):
    runs = [r for r in session["task_runs"] if r["task"] == task and not r["interrupted"]]
    return Counter(t["phase"] for t in runs[-1]["trials"]) if runs else None


def test_three_profiles():
    assert [p.name for p in DEMO_PROFILES] == ["Düzenli öğrenen", "Değişken tepki süreli", "Gün kaçıran"]


@per_profile
def test_payloads_are_valid_uploads(sessions):
    assert [s["session_index"] for s in sessions] == list(range(16))
    for s in sessions:
        SessionUpload.model_validate(s)
        tasks = STIMULI[s["session_index"]]["tasks"]
        for run in s["task_runs"]:
            if run["task"] == "calibration":
                assert run["set_id"] == "calibration-v1"
                continue
            stimulus_set = tasks[run["task"]]
            assert run["set_id"] == stimulus_set["set_id"]
            if run["task"] in ("flanker", "choice_rt"):
                expected = stimulus_set["warmup"] + stimulus_set["trials"]
                shown = [t["stimulus"] for t in run["trials"]]
                assert shown == expected[: len(shown)]
            if run["task"] == "spatial_span":
                shown = [t["stimulus"]["sequence"] for t in run["trials"]]
                assert shown == stimulus_set["sequences"][: len(shown)]


@per_profile
def test_trial_counts(sessions):
    s = sessions[2]
    assert _phases(s, "flanker") == {"warmup": 2, "test": 32}
    assert _phases(s, "choice_rt") == {"warmup": 2, "test": 24}
    assert _phases(s, "object_location") == {"delayed_recall": 8, "study": 8, "immediate_recall": 8}
    assert _phases(sessions[1], "object_location") == {"study": 8, "immediate_recall": 8}
    assert [r["task"] for r in sessions[15]["task_runs"]] == ["object_location"]
    assert _phases(sessions[15], "object_location") == {"delayed_recall": 8}


@per_profile
def test_setup_session_has_calibration_and_practice(sessions):
    s = sessions[0]
    assert s["calibration"]["frames_measured"] > 0
    calibration, *practice = s["task_runs"]
    assert calibration["task"] == "calibration" and len(calibration["trials"]) == 12
    assert [r["task"] for r in practice] == ["object_location", "flanker", "choice_rt", "spatial_span"]
    assert {t["phase"] for r in practice for t in r["trials"]} == {"practice"}
    assert (s["sleep"], s["fatigue"], s["alone"], s["gap_days"]) == (None, None, None, None)


@per_profile
def test_trial_shape_matches_phone(sessions):
    fixture = json.loads(FULL_FIXTURE.read_text(encoding="utf-8"))
    phone = {r["task"]: r["trials"][0] for r in fixture["task_runs"]}
    for run in (r for s in sessions[1:] for r in s["task_runs"]):
        like = phone[run["task"]]
        onsets = [t["onset_ms"] for t in run["trials"]]
        assert onsets == sorted(set(onsets))
        assert [t["index"] for t in run["trials"]] == list(range(len(run["trials"])))
        for t in run["trials"]:
            assert set(t) == set(like)
            assert set(t["stimulus"]) == set(like["stimulus"])
            if t["phase"] == "study":
                assert (t["response"], t["correct"], t["rt_ms"]) == (None, None, None)
            elif t["timed_out"]:
                assert (t["response_ms"], t["rt_ms"], t["correct"]) == (None, None, False)
                assert run["task"] == "spatial_span" or t["response"] is None
            else:
                assert set(t["response"]) == set(like["response"])
                assert t["rt_ms"] == pytest.approx(t["response_ms"] - t["onset_ms"])


@per_profile
def test_correct_flag_matches_response(sessions):
    for run in (r for s in sessions[1:] for r in s["task_runs"]):
        for t in run["trials"]:
            if t["phase"] == "study" or t["timed_out"]:
                continue
            answer, asked = t["response"], t["stimulus"]
            expected = {
                "flanker": lambda: answer["side"] == asked["target"],
                "choice_rt": lambda: answer["side"] == asked["side"],
                "object_location": lambda: answer["cell"] == asked["cell"],
                "spatial_span": lambda: answer["taps"] == asked["sequence"],
            }[run["task"]]()
            assert t["correct"] is expected


@per_profile
def test_span_follows_stop_rule(sessions):
    for s in sessions[1:15]:
        for run in (r for r in s["task_runs"] if r["task"] == "spatial_span"):
            results = [t["correct"] for t in run["trials"]]
            pairs = [results[i : i + 2] for i in range(0, len(results), 2)]
            assert all(any(pair) for pair in pairs[:-1]), "iki yanlıştan sonra görev sürmüş"


@per_profile
def test_dates_and_gaps(sessions):
    days = [date.fromisoformat(s["local_date"]) for s in sessions]
    assert days[-1] == LAST
    for s, before, day in zip(sessions[1:], days, days[1:]):
        assert s["gap_days"] == (day - before).days >= 1
    assert days[14] - days[1] <= timedelta(days=20)


def test_missed_days_only_in_third_profile():
    missed = {
        name: {s["session_index"]: s["gap_days"] - 1 for s in sessions[1:] if s["gap_days"] > 1}
        for name, sessions in SIMULATED.items()
    }
    assert missed == {"Düzenli öğrenen": {}, "Değişken tepki süreli": {}, "Gün kaçıran": {4: 2, 9: 1, 12: 1}}


def test_same_seed_same_data():
    profile = DEMO_PROFILES[0]
    assert simulate_sessions(profile, STIMULI, last_date=LAST) == SIMULATED[profile.name]


def test_profiles_look_as_described():
    regular, variable, missing = (
        participant_metrics(rows_from_payloads(s)) for s in SIMULATED.values()
    )
    assert regular.slopes.immediate_linear > 0.2

    def mean_cv(m):
        return statistics.mean(s.flanker.rt.cv for s in m.sessions if s.flanker)

    assert mean_cv(variable) >= 1.5 * mean_cv(regular)

    by_index = {s.index: s for s in variable.sessions}
    assert by_index[5].interrupted_runs == 1 and by_index[5].flanker is not None
    assert [s["alone"] for s in SIMULATED["Değişken tepki süreli"]][10] is False

    by_index = {s.index: s for s in missing.sessions}
    assert by_index[9].choice is None and by_index[9].interrupted_runs == 2
    assert SIMULATED["Gün kaçıran"][9]["completed"] is False
