"""İki gruplu simülasyon: kişiler, etkiler ve dışa aktarımla aynı tablo."""

import hashlib
import json
import statistics
from collections import Counter
from dataclasses import replace
from datetime import UTC, date, datetime

import pandas as pd
import pytest

from analysis.cohort import NO_EFFECT, cohort_dataset, make_cohort, session_rows
from analysis.dataset import read_export
from analysis.metrics import participant_metrics
from analysis.simulate import DEMO_PROFILES, simulate_sessions
from app.services import export
from app.services.demo import create_demo_participant
from tests.factories import add_user
from tests.report_helpers import STIMULI

OBJECTS_ONLY = {
    i: {**s, "tasks": {"object_location": s["tasks"]["object_location"]}} for i, s in STIMULI.items()
}


def test_demo_profiles_unchanged():
    """Örnek katılımcıların verisi yeni alanlardan etkilenmez."""
    digests = [
        hashlib.sha256(
            json.dumps(simulate_sessions(p, STIMULI, last_date=date(2027, 1, 1)), sort_keys=True).encode()
        ).hexdigest()[:16]
        for p in DEMO_PROFILES
    ]
    assert digests == ["5cd90e3802c05dbf", "c22f1f68f35161f0", "a5c163e76264339f"]


def test_same_seed_same_cohort():
    assert make_cohort(3) == make_cohort(3)
    assert make_cohort(3) != make_cohort(4)


def test_group_sizes():
    people = make_cohort(1)
    assert Counter(p.group for p in people) == {"saglikli": 26, "hbb": 26}
    assert len({p.code for p in people}) == 52 and people[0].code == "SIM001"
    for p in people:
        assert 60 <= p.profile.age <= 80 and 5 <= p.profile.education_years <= 15
        assert isinstance(p.moca_total, int) and 0 <= p.moca_total <= 30


def test_dropout_and_gaps():
    people = make_cohort(1, per_group=100)
    dropped = [p.profile.last_session for p in people if p.profile.last_session < 15]
    assert 10 <= len(dropped) <= 32 and all(6 <= s <= 13 for s in dropped)
    missed = [p.profile.missed_days for p in people]
    assert {len(m) for m in missed} == {0, 1, 2, 3} and {d for m in missed for d in m.values()} == {1}

    short = next(p for p in people if p.profile.last_session < 15)
    bodies = simulate_sessions(short.profile, STIMULI, last_date=date(2027, 1, 15))
    assert [b["session_index"] for b in bodies] == list(range(short.profile.last_session + 1))
    assert bodies[-1]["local_date"] == "2027-01-15"


def test_state_effect():
    base = replace(DEMO_PROFILES[0], immediate_p=(0.4, 0.6), state_p=0.03, state_rt_ms=10)

    def totals(sleep: int, fatigue: int) -> tuple[int, float]:
        profile = replace(base, states={i: (sleep, fatigue) for i in range(1, 15)})
        bodies = simulate_sessions(profile, STIMULI, last_date=date(2027, 1, 1))
        assert {(b["sleep"], b["fatigue"]) for b in bodies[1:15]} == {(sleep, fatigue)}
        daily = participant_metrics(session_rows(bodies)).sessions[:14]
        return sum(s.objects.immediate_correct for s in daily), statistics.mean(s.flanker.rt.mean_ms for s in daily)

    rested, tired = totals(5, 1), totals(1, 5)
    assert rested[0] > tired[0]
    assert tired[1] - rested[1] == pytest.approx(80, abs=20)  # 8 puan × 10 ms


def _slope_d(effect_people) -> float:
    ds = cohort_dataset(effect_people, OBJECTS_ONLY)
    slopes = ds.participants.groupby("group").immediate_slope_linear.agg(["mean", "var"])
    pooled = (slopes["var"].mean()) ** 0.5
    return (slopes.loc["hbb", "mean"] - slopes.loc["saglikli", "mean"]) / pooled


def test_measured_effect_size():
    assert -1.0 < _slope_d(make_cohort(900, per_group=400)) < -0.6
    assert abs(_slope_d(make_cohort(901, NO_EFFECT, per_group=400))) < 0.25


def test_cohort_equals_export(db, tmp_path):
    """Kohort veritabanından ve dışa aktarımdan geçince aynı tablo çıkar."""
    user = add_user(db, role="admin", email="admin@example.org")
    people = make_cohort(5, per_group=2)
    codes = {}
    for person in people:
        p = create_demo_participant(db, person.profile, STIMULI, by=user, last_date=date(2027, 1, 15))
        p.group, p.moca_total = person.group, person.moca_total
        codes[p.code] = person.code
    db.commit()
    file = tmp_path / "veri.zip"
    file.write_bytes(export.build_export(db, include_demo=True, now=datetime(2027, 1, 20, tzinfo=UTC)))
    exported, direct = read_export(file, demo=True), cohort_dataset(people, STIMULI)
    assert direct.simulated
    for name, order in (("participants", ["participant_code"]), ("sessions", ["participant_code", "session_index"])):
        got = getattr(exported, name).replace({"participant_code": codes}).sort_values(order, ignore_index=True)
        pd.testing.assert_frame_equal(got, getattr(direct, name), rtol=1e-9, check_dtype=False)
