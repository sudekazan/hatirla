"""H3 (ayırt etme), H4 (güvenirlik), MoCA ile ilişki ve etki büyüklükleri."""

import math
import warnings
from dataclasses import replace

import numpy as np
import pytest

from analysis import stats
from analysis.cohort import cohort_dataset, make_cohort
from analysis.metrics import WEEKLY_METRICS
from tests.report_helpers import STIMULI

# Shrout ve Fleiss (1979), Tablo 2: 6 kişi, 4 puanlayıcı.
SHROUT_FLEISS = np.array(
    [[9, 2, 5, 8], [6, 1, 3, 2], [8, 4, 6, 8], [7, 1, 2, 6], [10, 5, 6, 9], [6, 2, 4, 7]], dtype=float
)


@pytest.fixture(autouse=True)
def no_warnings():
    with warnings.catch_warnings():
        warnings.simplefilter("error")
        yield


@pytest.fixture(scope="module")
def cohort():
    return cohort_dataset(make_cohort(1, per_group=60), STIMULI)


def _with(ds, code: str, column: str, value):
    people = ds.participants.copy()
    people.loc[people.participant_code == code, column] = value
    return replace(ds, participants=people)


def test_icc_known_value():
    icc, low, high = stats.icc_consistency(SHROUT_FLEISS)
    assert icc == pytest.approx(0.71, abs=0.006)
    assert (low, high) == (pytest.approx(0.34, abs=0.01), pytest.approx(0.95, abs=0.01))


def test_icc_ignores_constant_change_and_constant_tables():
    base = np.array([1.0, 2.0, 4.0, 7.0])
    assert stats.icc_consistency(np.column_stack([base, base + 3]))[0] == pytest.approx(1.0)
    assert stats.icc_consistency(np.full((5, 2), 8.0)) is None


def test_spearman_brown():
    assert stats.spearman_brown(0.5) == pytest.approx(2 / 3)


def test_auc_ci():
    y = np.array([0, 0, 0, 1, 1, 1])
    assert stats.auc_with_ci(y, np.arange(6.0)) == (1.0, 1.0, 1.0)
    rng = np.random.default_rng(0)
    y = np.repeat([0, 1], 30)
    scores = rng.normal(size=60) + 0.8 * y
    auc, low, high = stats.auc_with_ci(y, scores)
    assert low < auc < high and stats.auc_with_ci(y, scores) == (auc, low, high)
    pairs = scores[y == 1][:, None] - scores[y == 0][None, :]
    assert auc == pytest.approx((pairs > 0).mean())


def test_no_leakage(cohort):
    """Kişinin kendi etiketi kendi tahminini etkilemez: verisi eğitim kümesinde değildir."""
    people = stats.person_table(cohort)
    assert people.index.is_unique and len(people) == 120
    x = people[["age", "education_years", "immediate_mean"]].to_numpy()
    y = (people.group == "hbb").to_numpy(dtype=int)
    before = stats.loo_predictions(x, y)
    for i in (0, 70):
        flipped = y.copy()
        flipped[i] = 1 - flipped[i]
        after = stats.loo_predictions(x, flipped)
        assert after[i] == pytest.approx(before[i], abs=1e-12)
        assert not np.allclose(after, before)


def test_person_table(cohort):
    people = stats.person_table(cohort)
    one = cohort.sessions[cohort.sessions.participant_code == "SIM001"].set_index("session_index")
    row = people.loc["SIM001"]
    assert row.immediate_s1 == one.immediate_correct[1]
    assert row.immediate_mean == pytest.approx(one.immediate_correct.loc[1:14].mean())
    assert row.delayed_mean == pytest.approx(one.delayed_correct.mean())
    assert row.flanker_cv_mean == pytest.approx(one.flanker_cv.loc[1:14].mean())


def test_h3_simulated(cohort):
    results = stats.h3(cohort)
    assert [len(r.features) for r in results] == [1, 1, 3]
    assert {r.n_people for r in results} == {120} and {r.n_dropped for r in results} == {0}
    assert results[2].auc > 0.65
    for r in results:
        assert 0 <= r.low <= r.auc <= r.high <= 1 and len(r.scores) == len(r.y) == 120


def test_h3_uses_same_people(cohort):
    """Birinin yaşı eksikse üç modelden de çıkar."""
    results = stats.h3(_with(cohort, "SIM003", "age", math.nan))
    assert {(r.n_people, r.n_dropped) for r in results} == {(119, 1)}


def test_h4_simulated(cohort):
    weeks, slope = stats.h4(cohort)
    assert tuple(r.metric for r in weeks) == WEEKLY_METRICS
    by_name = {r.metric: r for r in weeks}
    assert by_name["flanker_mean_ms"].icc > 0.8
    assert by_name["immediate_correct"].mean_change > 0
    for r in weeks:
        assert r.low <= r.icc <= r.high
    assert 0 < slope.r < slope.corrected < 1


def test_h4_constant_metric(cohort):
    people = cohort.participants.assign(span_longest_week1=5.0, span_longest_week2=5.0)
    weeks, _ = stats.h4(replace(cohort, participants=people))
    row = next(r for r in weeks if r.metric == "span_longest")
    assert row.icc is None and row.mean_change == 0


def test_validity(cohort):
    full = stats.validity(cohort)
    assert [r.metric for r in full] == [
        "immediate_mean", "delayed_mean", "immediate_slope", "flanker_cv_mean", "choice_cv_mean", "span_mean",
    ]  # fmt: skip
    assert all(r.p_holm >= r.p for r in full) and full[0].rho > 0
    fewer = stats.validity(_with(_with(cohort, "SIM001", "moca_total", math.nan), "SIM002", "moca_total", math.nan))
    assert fewer[0].n_people == full[0].n_people - 2


def test_validity_constant_moca(cohort):
    ds = replace(cohort, participants=cohort.participants.assign(moca_total=25.0))
    assert all(r.rho is None and r.p is None and r.p_holm is None for r in stats.validity(ds))


def test_works_without_groups():
    ds = cohort_dataset(make_cohort(2), STIMULI)
    ds = replace(ds, participants=ds.participants.assign(group="bilinmiyor"))
    assert len(stats.h4(ds)[0]) == 8 and len(stats.validity(ds)) == 6
    with pytest.raises(stats.NotEnoughData, match="en az 10"):
        stats.h3(ds)


def test_too_few_people():
    ds = cohort_dataset(make_cohort(2, per_group=4), STIMULI)
    for analysis in (stats.h3, stats.h4, stats.validity):
        with pytest.raises(stats.NotEnoughData, match="en az 10"):
            analysis(ds)


def test_effect_sizes(cohort):
    sizes = {r.metric: r for r in stats.effect_sizes(cohort)}
    assert sizes["immediate_slope"].d < -0.3 and sizes["flanker_sd_mean"].d > 0.5
    people = stats.person_table(cohort)
    slope = people.immediate_slope
    row = sizes["immediate_slope"]
    assert row.d == stats.cohen_d(slope[people.group == "saglikli"], slope[people.group == "hbb"])
    assert row.n_healthy + row.n_impaired == slope.notna().sum()


def test_effect_size_needs_people_with_data(cohort):
    """Kayıtlı ama verisi olmayan kişi sayılmaz."""
    keep = [f"SIM{i:03d}" for i in (*range(1, 13), *range(61, 73))]
    few = keep[:9] + keep[12:]
    slopes = cohort.participants.immediate_slope_linear.where(cohort.participants.participant_code.isin(few))
    ds = replace(
        cohort,
        participants=cohort.participants.assign(immediate_slope_linear=slopes),
        sessions=cohort.sessions[cohort.sessions.participant_code.isin(keep)],
    )
    sizes = {r.metric: r for r in stats.effect_sizes(ds)}
    assert sizes["immediate_mean"].d is not None and sizes["immediate_mean"].n_healthy == 12
    assert sizes["immediate_slope"].d is None and sizes["immediate_slope"].n_healthy == 9
    with pytest.raises(stats.NotEnoughData, match="en az 10"):
        stats.effect_sizes(replace(ds, sessions=ds.sessions.iloc[:0], participants=ds.participants.assign(
            immediate_slope_linear=math.nan)))  # fmt: skip


def test_people_left_out_are_counted(cohort):
    ds = _with(_with(cohort, "SIM001", "moca_total", math.nan), "SIM002", "immediate_correct_week2", math.nan)
    for before, after in zip(stats.validity(cohort), stats.validity(ds), strict=True):
        assert after.n_dropped == before.n_dropped + 1
        assert after.n_people + after.n_dropped == 120
    weeks, slope = stats.h4(ds)
    assert weeks[0].n_people + weeks[0].n_dropped == 120 == slope.n_people + slope.n_dropped
    assert weeks[0].n_dropped == stats.h4(cohort)[0][0].n_dropped + 1
