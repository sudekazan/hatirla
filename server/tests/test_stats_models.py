"""H1 ve H2: karma etkili modeller, Holm düzeltmesi ve Cohen d."""

import math
import warnings
from dataclasses import replace

import numpy as np
import pandas as pd
import pytest

from analysis import stats
from analysis.cohort import cohort_dataset, make_cohort
from tests.report_helpers import STIMULI


@pytest.fixture(autouse=True)
def no_warnings():
    with warnings.catch_warnings():
        warnings.simplefilter("error")
        yield


@pytest.fixture(scope="module")
def cohort():
    return cohort_dataset(make_cohort(1, per_group=60), STIMULI)


def _drop(ds, codes):
    return replace(
        ds,
        participants=ds.participants[~ds.participants.participant_code.isin(codes)],
        sessions=ds.sessions[~ds.sessions.participant_code.isin(codes)],
    )


def test_holm():
    assert stats.holm([0.01, 0.04, 0.03, 0.005]) == pytest.approx([0.03, 0.06, 0.06, 0.02])
    assert stats.holm([0.01, None, 0.04]) == [pytest.approx(0.02), None, pytest.approx(0.04)]
    assert stats.holm([0.9, 0.8]) == [1.0, 1.0]
    assert stats.holm([]) == []


def test_cohen_d():
    assert stats.cohen_d([1, 2, 3], [3, 4, 5]) == pytest.approx(2.0)
    assert stats.cohen_d([1, 1], [1, 1]) is None
    assert stats.cohen_d([1], [2, 3]) is None
    assert stats.cohen_d([1, 2, 3, math.nan], [3, 4, 5]) == pytest.approx(2.0)


def _balanced() -> pd.DataFrame:
    rng = np.random.default_rng(3)
    rows = []
    for i in range(24):
        group = "hbb" if i >= 12 else "saglikli"
        intercept, slope = rng.normal(4, 1), rng.normal(0.3 if i < 12 else 0.1, 0.1)
        for s in range(1, 15):
            rows.append((f"P{i:02d}", group, s, intercept + slope * s + rng.normal(0, 0.5)))
    table = pd.DataFrame(rows, columns=["participant_code", "group", "session_index", "immediate_correct"])
    return table.assign(age=70.0, education_years=8.0, sleep=3.0, fatigue=3.0, start_hour=10.0, missed_days=0.0)


@pytest.mark.parametrize("time", ["linear", "log"])
def test_interaction_matches_ols_slopes(time):
    """Dengeli veride etkileşim, kişilerin kendi eğimlerinin grup farkına eşittir."""
    table = _balanced()
    x = np.arange(1, 15) if time == "linear" else np.log(np.arange(1, 15))
    slopes = table.groupby(["group", "participant_code"]).immediate_correct.apply(lambda y: np.polyfit(x, y, 1)[0])
    expected = slopes["hbb"].mean() - slopes["saglikli"].mean()
    result = stats.fit_mixed(table, "immediate_correct", time=time)
    assert result.converged and (result.n_people, result.n_sessions, result.n_dropped) == (24, 336, 0)
    assert result.interaction.value == pytest.approx(expected, abs=1e-6)
    assert result.interaction.low < expected < result.interaction.high
    assert result.covariates == {}  # hiç değişmeyen ortak değişkenin katsayısı hesaplanamaz


def test_p_and_interval_agree():
    result = stats.fit_mixed(_balanced(), "immediate_correct")
    for e in (result.interaction, result.group):
        assert (e.p < 0.05) == (e.low > 0 or e.high < 0)


def test_h1_finds_simulated_effect(cohort):
    main, log, delayed = stats.h1(cohort)
    assert [(r.outcome, r.time) for r in (main, log, delayed)] == [
        ("immediate_correct", "linear"), ("immediate_correct", "log"), ("delayed_correct", "linear"),
    ]  # fmt: skip
    assert -0.22 < main.interaction.value < -0.01 and main.interaction.p < 0.05
    assert set(main.covariates) == {"age", "education_years", "sleep", "fatigue", "start_hour", "missed_days"}
    assert main.n_people == 120
    assert delayed.n_sessions < main.n_sessions  # oturum 1'de gecikmeli hatırlama yoktur


def test_h2_group_difference(cohort):
    results = stats.h2(cohort)
    assert [r.outcome for r, _ in results] == ["flanker_sd_ms", "flanker_cv", "choice_sd_ms", "choice_cv"]
    sd, p_holm = results[0]
    assert sd.group.value > 0 and p_holm < 0.05
    assert all(p >= r.group.p for r, p in results)


def test_missing_rows_are_counted(cohort):
    ds = replace(cohort, participants=cohort.participants.copy(), sessions=cohort.sessions.copy())
    ds.participants.loc[ds.participants.participant_code == "SIM001", "age"] = math.nan
    lost = int((ds.sessions.participant_code.eq("SIM001") & ds.sessions.session_index.le(14)).sum())
    row = ds.sessions.index[ds.sessions.participant_code.eq("SIM002")][:2]
    ds.sessions.loc[row, "sleep"] = math.nan
    result = stats.h1(ds)[0]
    before = stats.h1(cohort)[0]
    assert result.n_dropped == before.n_dropped + lost + 2
    assert result.n_people == 119
    assert result.n_sessions + result.n_dropped == before.n_sessions + before.n_dropped


def test_too_few_people(cohort):
    healthy = [f"SIM{i:03d}" for i in range(10, 61)]  # 9 sağlıklı kalır
    with pytest.raises(stats.NotEnoughData, match="en az 10"):
        stats.h1(_drop(cohort, healthy))
    with pytest.raises(stats.NotEnoughData, match="en az 10"):
        stats.h2(_drop(cohort, healthy))


def test_unknown_group_is_left_out(cohort):
    ds = replace(cohort, participants=cohort.participants.copy())
    ds.participants.loc[ds.participants.participant_code.isin(["SIM001", "SIM061"]), "group"] = "bilinmiyor"
    assert stats.h1(ds)[0].n_people == 118


def test_constant_outcome(cohort):
    ds = replace(cohort, sessions=cohort.sessions.assign(immediate_correct=8.0))
    result = stats.h1(ds)[0]
    assert result.converged is False
    assert result.interaction is None and result.group is None and result.covariates == {}


def _ten_per_group():
    return cohort_dataset(make_cohort(1, per_group=10), STIMULI)


def test_extra_analysis_does_not_hide_the_main_one():
    """Biri oturum 1'den sonra bırakırsa gecikmeli modelde 9 kişi kalır; asıl analiz yine yapılır."""
    ds = _ten_per_group()
    s = ds.sessions
    ds = replace(ds, sessions=s[(s.participant_code != "SIM001") | (s.session_index == 1)])
    main, log, delayed = stats.h1(ds)
    assert main.interaction is not None and log.interaction is not None and main.n_people == 20
    assert delayed.interaction is None and delayed.n_people == 19
    assert "sağlıklı: 9, HBB: 10" in delayed.reason and main.reason is None


def test_h2_keeps_measures_with_enough_people():
    ds = _ten_per_group()
    lost = ds.sessions.participant_code == "SIM001"
    ds = replace(ds, sessions=ds.sessions.assign(choice_sd_ms=ds.sessions.choice_sd_ms.mask(lost)))
    results = {r.outcome: (r, p) for r, p in stats.h2(ds)}
    assert results["flanker_sd_ms"][0].group is not None and results["choice_cv"][0].group is not None
    missing, p_holm = results["choice_sd_ms"]
    assert missing.group is None and p_holm is None and "en az 10" in missing.reason
