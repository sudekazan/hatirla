"""Uyaran üreticisi: tasarım belgesi Bölüm 8.1–8.4 ve 8.7 kuralları."""

import itertools
import math
import re
from pathlib import Path

import pytest

from tools.generate_stimuli import VERSION, generate, render

REPO = Path(__file__).resolve().parents[2]
STIMULI_DIR = REPO / "mobile" / "assets" / "stimuli" / VERSION
DAILY = range(1, 15)
OBJECTS = {"teapot", "cup", "nazar", "key", "glasses", "umbrella", "prayer_beads", "bread"}
PRACTICE_OBJECTS = {"apple", "pencil", "clock", "ball"}
AREA_W, AREA_H = 360, 480
ADJACENT_DP = 140
SQUARE_DP = 72
SPAN_LENGTHS = [2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9]


@pytest.fixture(scope="module")
def sets():
    return generate()


def max_run(values):
    return max(len(list(g)) for _, g in itertools.groupby(values))


def dp(point):
    return point[0] * AREA_W, point[1] * AREA_H


def dist(layout, a, b):
    (ax, ay), (bx, by) = dp(layout[a]), dp(layout[b])
    return math.hypot(ax - bx, ay - by)


def path_length(layout, sequences):
    return sum(dist(layout, a, b) for seq in sequences for a, b in itertools.pairwise(seq))


def test_deterministic():
    assert generate() == generate()


def test_files_match_generator(sets):
    files = sorted(STIMULI_DIR.glob("session_*.json"))
    assert [f.name for f in files] == [f"session_{n:02d}.json" for n in range(16)]
    for n, doc in sets.items():
        assert (STIMULI_DIR / f"session_{n:02d}.json").read_text(encoding="utf-8") == render(doc)


def test_choice_rt_rules(sets):
    sorted_waits = None
    for n in DAILY:
        t = sets[n]["tasks"]["choice_rt"]
        assert sorted(w["side"] for w in t["warmup"]) == ["left", "right"]
        sides = [x["side"] for x in t["trials"]]
        assert len(sides) == 24
        assert sides.count("left") == 12 and sides.count("right") == 12
        assert max_run(sides) <= 3
        waits = [x["wait_ms"] for x in t["trials"] + t["warmup"]]
        assert all(800 <= w <= 1800 and w % 10 == 0 for w in waits)
        s = sorted(x["wait_ms"] for x in t["trials"])
        assert sorted_waits in (None, s)
        sorted_waits = s


def test_flanker_rules(sets):
    sorted_itis = None
    for n in DAILY:
        t = sets[n]["tasks"]["flanker"]
        warm = t["warmup"]
        assert len(warm) == 2
        assert sorted(w["congruent"] for w in warm) == [False, True]
        assert sorted(w["target"] for w in warm) == ["left", "right"]
        trials = t["trials"]
        assert len(trials) == 32
        for congruent in (True, False):
            for target in ("left", "right"):
                assert sum(x["congruent"] == congruent and x["target"] == target for x in trials) == 8
        assert max_run([x["target"] for x in trials]) <= 3
        assert all(600 <= x["iti_ms"] <= 1000 and x["iti_ms"] % 10 == 0 for x in trials + warm)
        s = sorted(x["iti_ms"] for x in trials)
        assert sorted_itis in (None, s)
        sorted_itis = s


def check_sequences(layout, sequences):
    for seq in sequences:
        assert len(set(seq)) == len(seq), seq
        assert all(0 <= q < 9 for q in seq)
        for a, b in itertools.pairwise(seq):
            assert dist(layout, a, b) >= ADJACENT_DP, (seq, a, b)


def test_spatial_span_rules(sets):
    totals = []
    for n in DAILY:
        t = sets[n]["tasks"]["spatial_span"]
        assert [len(s) for s in t["sequences"]] == SPAN_LENGTHS
        check_sequences(t["layout"], t["sequences"])
        totals.append(path_length(t["layout"], t["sequences"]))
    assert max(totals) / min(totals) <= 1.05


def test_spatial_layout_fits(sets):
    layouts = [sets[n]["tasks"]["spatial_span"]["layout"] for n in range(15)]
    assert all(lay == layouts[0] for lay in layouts)
    layout = layouts[0]
    assert len(layout) == 9
    half = SQUARE_DP / 2
    for p in layout:
        x, y = dp(p)
        assert half + 6 <= x <= AREA_W - half - 6
        assert half + 6 <= y <= AREA_H - half - 6
    for a, b in itertools.combinations(range(9), 2):
        (ax, ay), (bx, by) = dp(layout[a]), dp(layout[b])
        assert max(abs(ax - bx), abs(ay - by)) >= SQUARE_DP + 12, (a, b)


def check_grid(pairs, per_line):
    cells = [p["cell"] for p in pairs]
    assert len(set(cells)) == len(cells)
    assert all(0 <= c < 16 for c in cells)
    for i in range(4):
        assert sum(c // 4 == i for c in cells) == per_line
        assert sum(c % 4 == i for c in cells) == per_line


def test_object_location_rules(sets):
    first = sets[1]["tasks"]["object_location"]["pairs"]
    assert {p["object"] for p in first} == OBJECTS
    check_grid(first, 2)
    for n in range(1, 16):
        t = sets[n]["tasks"]["object_location"]
        assert t["grid"] == {"rows": 4, "cols": 4}
        assert t["pairs"] == first
        if n <= 14:
            assert sorted(t["study_order"]) == sorted(OBJECTS)
            assert sorted(t["immediate_recall_order"]) == sorted(OBJECTS)
            assert t["immediate_recall_order"] != t["study_order"]
        if n == 1:
            assert t["delayed_recall_order"] is None
        else:
            assert sorted(t["delayed_recall_order"]) == sorted(OBJECTS)


def test_sessions_differ(sets):
    for task, key in [
        ("choice_rt", lambda t: [x["side"] for x in t["trials"]]),
        ("flanker", lambda t: [(x["target"], x["congruent"]) for x in t["trials"]]),
        ("spatial_span", lambda t: t["sequences"]),
    ]:
        seen = [key(sets[n]["tasks"][task]) for n in DAILY]
        assert len({repr(s) for s in seen}) == len(seen), task


def test_session0_and_15_shapes(sets):
    s0 = sets[0]["tasks"]
    assert set(s0) == {"object_location", "flanker", "choice_rt", "spatial_span"}
    c = s0["choice_rt"]
    assert c["warmup"] == [] and len(c["trials"]) == 6
    assert sorted(x["side"] for x in c["trials"]) == ["left"] * 3 + ["right"] * 3
    f = s0["flanker"]
    assert f["warmup"] == [] and len(f["trials"]) == 8
    for congruent in (True, False):
        for target in ("left", "right"):
            assert sum(x["congruent"] == congruent and x["target"] == target for x in f["trials"]) == 2
    sp = s0["spatial_span"]
    assert [len(s) for s in sp["sequences"]] == [2, 2, 3]
    check_sequences(sp["layout"], sp["sequences"])
    ol = s0["object_location"]
    assert {p["object"] for p in ol["pairs"]} == PRACTICE_OBJECTS
    check_grid(ol["pairs"], 1)
    assert sorted(ol["study_order"]) == sorted(PRACTICE_OBJECTS)
    assert ol["immediate_recall_order"] != ol["study_order"]
    assert ol["delayed_recall_order"] is None

    s15 = sets[15]["tasks"]
    assert set(s15) == {"object_location"}
    assert s15["object_location"]["study_order"] is None
    assert s15["object_location"]["immediate_recall_order"] is None


def test_set_ids(sets):
    assert sorted(sets) == list(range(16))
    for n, doc in sets.items():
        assert doc["version"] == "v1" and doc["session"] == n
        for task, t in doc["tasks"].items():
            assert t["set_id"] == f"v1-s{n:02d}-{task}"
            assert re.fullmatch(r"[a-z0-9_-]{1,63}", t["set_id"])


def test_check_reports_stale_files(tmp_path):
    from tools.generate_stimuli import check, write

    write(tmp_path)
    assert check(tmp_path) == []
    (tmp_path / "session_03.json").write_text("{}\n", encoding="utf-8")
    (tmp_path / "session_15.json").unlink()
    assert check(tmp_path) == ["session_03.json", "session_15.json"]
