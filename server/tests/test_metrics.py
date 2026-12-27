"""Temizleme ve ölçümler: elle hesaplanmış küçük örnekler (tasarım Bölüm 8, 13, 16.3)."""

import math

import pytest

from analysis.cleaning import CleanRts, clean_rts
from analysis.metrics import participant_metrics, pick_run, rt_metrics, session_metrics
from analysis.records import RunRow, SessionRow, TrialRow


def _trial(phase="test", stimulus=None, response=None, correct=True, rt_ms=None, timed_out=False):
    return TrialRow(
        phase=phase,
        stimulus=stimulus or {},
        response=response,
        correct=correct,
        rt_ms=rt_ms,
        timed_out=timed_out,
    )


def ok(rt, **kw):
    return _trial(rt_ms=float(rt), **kw)


def wrong(rt, **kw):
    return _trial(rt_ms=float(rt), correct=False, **kw)


def timeout(**kw):
    return _trial(correct=False, timed_out=True, **kw)


def run(task, trials, *, finished=True, interrupted=False, restarted=False):
    return RunRow(
        task=task, finished=finished, interrupted=interrupted, restarted=restarted, trials=tuple(trials)
    )


def session(index, *runs, completed=True):
    return SessionRow(index=index, completed=completed, runs=tuple(runs))


def recall(phase, n_correct, n=8, rt=1000.0):
    return [_trial(phase=phase, correct=i < n_correct, rt_ms=rt) for i in range(n)]


def objects(immediate=None, delayed=None):
    trials = []
    if delayed is not None:
        trials += recall("delayed_recall", delayed)
    if immediate is not None:
        trials += [_trial(phase="study", correct=None) for _ in range(8)]
        trials += recall("immediate_recall", immediate)
    return run("object_location", trials)


# --- Temizleme ---


def test_clean_drops_fast_then_outlier():
    r = clean_rts([100.0] + [500.0] * 20 + [5000.0])
    assert (r.dropped_fast, r.dropped_outlier) == (1, 1)
    assert r.kept == (500.0,) * 20


def test_clean_keeps_150_and_empty():
    assert clean_rts([150.0]).kept == (150.0,)
    assert clean_rts([]) == CleanRts((), 0, 0)


# --- Tepki süresi ---


def test_rt_metrics_by_hand():
    m = rt_metrics([ok(400), ok(500), ok(600), wrong(900), timeout()])
    assert (m.n_test, m.accuracy, m.timeouts) == (5, 0.6, 1)
    assert m.mean_ms == pytest.approx(500.0)
    assert m.sd_ms == pytest.approx(100.0)
    assert m.cv == pytest.approx(0.2)


def test_all_timeouts():
    m = rt_metrics([timeout() for _ in range(24)])
    assert (m.n_test, m.accuracy, m.timeouts) == (24, 0.0, 24)
    assert (m.mean_ms, m.sd_ms, m.cv) == (None, None, None)


def test_single_rt_has_mean_but_no_sd():
    m = rt_metrics([ok(480), wrong(500)])
    assert (m.mean_ms, m.sd_ms, m.cv) == (480.0, None, None)


def test_warmup_practice_study_are_ignored():
    extra = [ok(9000, phase=p) for p in ("warmup", "practice", "study")]
    assert rt_metrics([*extra, ok(400), ok(500)]) == rt_metrics([ok(400), ok(500)])
    # Yalnızca ısınması olan kayıt ölçüm vermez.
    s = session_metrics(session(1, run("choice_rt", extra)))
    assert s.choice is None


def test_dropped_counts_do_not_change_accuracy():
    m = rt_metrics([ok(100)] + [ok(500)] * 20 + [ok(2900)] + [wrong(500)] * 2)
    assert (m.dropped_fast, m.dropped_outlier) == (1, 1)
    assert m.accuracy == pytest.approx(22 / 24)


# --- Oklu dikkat ---


def _flanker(congruent, incongruent):
    return run(
        "flanker",
        [ok(rt, stimulus={"congruent": True}) for rt in congruent]
        + [ok(rt, stimulus={"congruent": False}) for rt in incongruent],
    )


def test_distractor_effect():
    m = session_metrics(session(1, _flanker([400, 500], [550, 650]))).flanker
    assert m.distractor_ms == pytest.approx(150.0)
    assert m.rt.mean_ms == pytest.approx(525.0)


def test_distractor_needs_both_kinds():
    assert session_metrics(session(1, _flanker([400, 500], []))).flanker.distractor_ms is None


# --- Nesne–konum ---


def test_object_metrics():
    m = session_metrics(session(1, objects(immediate=5))).objects
    assert (m.immediate_correct, m.delayed_correct) == (5, None)
    assert session_metrics(session(2, objects(immediate=5, delayed=0))).objects.delayed_correct == 0


def test_placement_time_skips_timeouts():
    trials = [
        ok(1000, phase="immediate_recall"),
        wrong(2000, phase="immediate_recall"),
        timeout(phase="immediate_recall"),
    ]
    m = session_metrics(session(1, run("object_location", trials))).objects
    assert m.immediate_rt_ms == pytest.approx(1500.0)
    assert m.delayed_rt_ms is None


# --- Uzamsal dizi ---


def _span(*items):
    return run("spatial_span", [_trial(stimulus={"length": n}, correct=c) for n, c in items])


def test_span_metrics():
    m = session_metrics(
        session(1, _span((2, True), (2, True), (3, False), (3, True), (4, False), (4, False)))
    ).span
    assert (m.longest, m.correct_count) == (3, 3)


def test_span_all_wrong_is_zero():
    m = session_metrics(session(1, _span((2, False), (2, False)))).span
    assert (m.longest, m.correct_count) == (0, 0)


# --- Kesilen görevler ---


def test_picks_last_finished_run():
    first = run("choice_rt", [ok(900), ok(900)], interrupted=True)
    second = run("choice_rt", [ok(400), ok(500)], restarted=True)
    s = session(3, first, second)
    assert pick_run(s, "choice_rt") is second
    m = session_metrics(s)
    assert m.choice.mean_ms == pytest.approx(450.0)
    assert m.choice.n_test == 2
    assert m.interrupted_runs == 1


def test_interrupted_only_gives_no_metric():
    cut = run("choice_rt", [ok(400), ok(500)], interrupted=True)
    m = session_metrics(session(3, cut, cut))
    assert m.choice is None
    assert m.interrupted_runs == 2
    unfinished = run("choice_rt", [ok(400), ok(500)], finished=False)
    assert session_metrics(session(3, unfinished)).choice is None


# --- Katılımcı düzeyi ---


def test_linear_and_log_slope():
    linear = participant_metrics([session(i, objects(immediate=i)) for i in range(1, 9)])
    assert linear.slopes.immediate_linear == pytest.approx(1.0)
    # Üç oturumda elle: y = 0, 2, 3; x = 1, 2, 3 → eğim 1,5
    m = participant_metrics([session(i, objects(immediate=y)) for i, y in ((1, 0), (2, 2), (3, 3))])
    assert m.slopes.immediate_linear == pytest.approx(1.5)
    # Aynı noktalarda ln(x) ile elle hesap
    xs = [0.0, math.log(2), math.log(3)]
    ys = [0, 2, 3]
    mx, my = sum(xs) / 3, sum(ys) / 3
    expected = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sum((x - mx) ** 2 for x in xs)
    assert m.slopes.immediate_log == pytest.approx(expected)


def test_slope_needs_three_points():
    s = participant_metrics([session(1, objects(immediate=3)), session(2, objects(immediate=4, delayed=2))]).slopes
    assert (s.immediate_linear, s.immediate_log, s.delayed_linear, s.delayed_log) == (None,) * 4


def test_missing_session_is_skipped_in_slope():
    m = participant_metrics([session(i, objects(immediate=i)) for i in (1, 2, 5, 8)])
    assert m.slopes.immediate_linear == pytest.approx(1.0)


def test_session_zero_is_excluded():
    m = participant_metrics([session(2, objects(immediate=4)), session(0, objects(immediate=8)), session(1)])
    assert [s.index for s in m.sessions] == [1, 2]


def test_closing_session_counts_for_delayed():
    rows = [session(13, objects(immediate=5, delayed=3)), session(14, objects(immediate=5, delayed=4))]
    rows.append(session(15, objects(delayed=5)))
    s = participant_metrics(rows).slopes
    assert s.delayed_linear == pytest.approx(1.0)
    assert s.immediate_linear is None


def test_weekly_means():
    m = participant_metrics([session(i, objects(immediate=y)) for i, y in ((8, 4), (9, 6))])
    assert m.weekly["immediate_correct"] == (None, 5.0)
    assert m.weekly["span_longest"] == (None, None)
    assert set(m.weekly) == {
        "immediate_correct",
        "delayed_correct",
        "flanker_mean_ms",
        "flanker_cv",
        "distractor_ms",
        "choice_mean_ms",
        "choice_cv",
        "span_longest",
    }
