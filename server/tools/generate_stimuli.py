"""Görevlerin uyaran setlerini üretir (tasarım belgesi Bölüm 8.7).

Sabit tohumla her oturum için bir JSON dosyası yazar:
``mobile/assets/stimuli/v1/session_00.json`` … ``session_15.json``.
Aynı oturum numarasında bütün katılımcılar aynı seti görür.

Kullanım (``server/`` klasöründen)::

    python -m tools.generate_stimuli           # dosyaları yazar
    python -m tools.generate_stimuli --check   # dosyalar güncel değilse 1 ile çıkar

Kurallar ``tests/test_generate_stimuli.py`` ile denetlenir. Sürüm ``v1`` yayımlandıktan
sonra bu dosyadaki sabitler, tohum ve çekiliş sırası değiştirilmez; değişiklik ``v2`` olur.
"""

from __future__ import annotations

import argparse
import itertools
import json
import math
import random
import statistics
import sys
from pathlib import Path

SEED = 20261222
VERSION = "v1"

REPO = Path(__file__).resolve().parents[2]
OUT_DIR = REPO / "mobile" / "assets" / "stimuli" / VERSION

SESSIONS = range(16)
DAILY = range(1, 15)
CLOSING = 15

OBJECTS = ["teapot", "cup", "nazar", "key", "glasses", "umbrella", "prayer_beads", "bread"]
PRACTICE_OBJECTS = ["apple", "pencil", "clock", "ball"]
GRID = 4

# Uzamsal dizi: 3:4 oranlı alanda kare merkezleri (x, y), 0–1 arası.
SPAN_LAYOUT = [
    (0.15, 0.10),
    (0.55, 0.09),
    (0.85, 0.22),
    (0.35, 0.30),
    (0.70, 0.45),
    (0.12, 0.52),
    (0.45, 0.62),
    (0.85, 0.75),
    (0.25, 0.88),
]
SPAN_AREA_DP = (360, 480)
SPAN_ADJACENT_DP = 140  # merkezleri bundan yakın iki kare komşudur
SPAN_LENGTHS = [n for n in range(2, 10) for _ in range(2)]
PRACTICE_SPAN_LENGTHS = [2, 2, 3]
SPAN_CANDIDATES = 200

CHOICE_TRIALS = 24
CHOICE_WAIT_MS = (800, 1800)
FLANKER_PER_CELL = 8
FLANKER_ITI_MS = (600, 1000)
MAX_RUN = 3

PRACTICE_CHOICE_TRIALS = 6
PRACTICE_FLANKER_PER_CELL = 2


def spread(lo: int, hi: int, n: int) -> list[int]:
    """``lo``–``hi`` aralığına eşit aralıklı ``n`` değer, 10 ms'ye yuvarlanmış."""
    return [int(round((lo + i * (hi - lo) / (n - 1)) / 10) * 10) for i in range(n)]


def max_run(values: list) -> int:
    return max(len(list(g)) for _, g in itertools.groupby(values))


def shuffled(rng: random.Random, items: list, key=lambda x: x) -> list:
    """Aynı ``key`` değeri üst üste en fazla ``MAX_RUN`` kez gelecek biçimde karıştırır."""
    items = list(items)
    while True:
        rng.shuffle(items)
        if max_run([key(x) for x in items]) <= MAX_RUN:
            return items


# --- Seçimli tepki ---------------------------------------------------------


def choice_rt(rng: random.Random, n_trials: int, warmup: bool) -> dict:
    sides = shuffled(rng, ["left", "right"] * (n_trials // 2))
    waits = spread(*CHOICE_WAIT_MS, n_trials)
    rng.shuffle(waits)
    out = {
        "warmup": [],
        "trials": [{"side": s, "wait_ms": w} for s, w in zip(sides, waits, strict=True)],
    }
    if warmup:
        first = rng.choice(["left", "right"])
        second = "right" if first == "left" else "left"
        out["warmup"] = [
            {"side": s, "wait_ms": rng.randrange(CHOICE_WAIT_MS[0], CHOICE_WAIT_MS[1] + 1, 10)}
            for s in (first, second)
        ]
    return out


# --- Oklu dikkat -------------------------------------------------------------


def flanker(rng: random.Random, per_cell: int, warmup: bool) -> dict:
    cells = [(t, c) for c in (True, False) for t in ("left", "right")] * per_cell
    order = shuffled(rng, cells, key=lambda x: x[0])
    itis = spread(*FLANKER_ITI_MS, len(order))
    rng.shuffle(itis)
    out = {
        "warmup": [],
        "trials": [
            {"target": t, "congruent": c, "iti_ms": i} for (t, c), i in zip(order, itis, strict=True)
        ],
    }
    if warmup:
        target = rng.choice(["left", "right"])
        other = "right" if target == "left" else "left"
        pair = [(target, True), (other, False)]
        rng.shuffle(pair)
        out["warmup"] = [
            {
                "target": t,
                "congruent": c,
                "iti_ms": rng.randrange(FLANKER_ITI_MS[0], FLANKER_ITI_MS[1] + 1, 10),
            }
            for t, c in pair
        ]
    return out


# --- Uzamsal dizi ------------------------------------------------------------


def span_distance(a: int, b: int) -> float:
    w, h = SPAN_AREA_DP
    (ax, ay), (bx, by) = SPAN_LAYOUT[a], SPAN_LAYOUT[b]
    return math.hypot((ax - bx) * w, (ay - by) * h)


def span_sequence(rng: random.Random, length: int) -> list[int]:
    """Tekrarsız, ardışık iki karesi komşu olmayan bir dizi."""
    while True:
        seq = rng.sample(range(len(SPAN_LAYOUT)), length)
        if all(span_distance(a, b) >= SPAN_ADJACENT_DP for a, b in itertools.pairwise(seq)):
            return seq


def span_path(sequences: list[list[int]]) -> float:
    return sum(span_distance(a, b) for seq in sequences for a, b in itertools.pairwise(seq))


def span_set(rng: random.Random, lengths: list[int]) -> list[list[int]]:
    return [span_sequence(rng, n) for n in lengths]


def span_target(rng: random.Random) -> float:
    """Günlük oturumların ortak yol uzunluğu hedefi: aday kümelerin ortancası."""
    return statistics.median(span_path(span_set(rng, SPAN_LENGTHS)) for _ in range(SPAN_CANDIDATES))


def spatial_span(rng: random.Random, lengths: list[int], target: float | None) -> dict:
    if target is None:
        sequences = span_set(rng, lengths)
    else:
        candidates = [span_set(rng, lengths) for _ in range(SPAN_CANDIDATES)]
        sequences = min(candidates, key=lambda c: abs(span_path(c) - target))
    return {"layout": [list(p) for p in SPAN_LAYOUT], "sequences": sequences}


# --- Nesne–konum ---------------------------------------------------------------


def grid_cells(rng: random.Random, n: int, per_line: int) -> list[int]:
    """Her satırda ve sütunda tam ``per_line`` nesne olacak ``n`` farklı hücre."""
    while True:
        cells = rng.sample(range(GRID * GRID), n)
        rows = [sum(c // GRID == i for c in cells) for i in range(GRID)]
        cols = [sum(c % GRID == i for c in cells) for i in range(GRID)]
        if all(x == per_line for x in rows + cols):
            return cells


def permutation(rng: random.Random, items: list[str], differs_from: list[str] | None = None) -> list[str]:
    while True:
        out = rng.sample(items, len(items))
        if out != differs_from:
            return out


def object_location(rng: random.Random, pairs: list[dict], session: int) -> dict:
    objects = [p["object"] for p in pairs]
    study = immediate = delayed = None
    if session != CLOSING:
        study = permutation(rng, objects)
        immediate = permutation(rng, objects, differs_from=study)
    if session >= 2:
        delayed = permutation(rng, objects)
    return {
        "grid": {"rows": GRID, "cols": GRID},
        "pairs": pairs,
        "study_order": study,
        "immediate_recall_order": immediate,
        "delayed_recall_order": delayed,
    }


# --- Bütün setler ------------------------------------------------------------------


def with_id(session: int, task: str, body: dict) -> dict:
    return {"set_id": f"{VERSION}-s{session:02d}-{task}", **body}


def generate(seed: int = SEED) -> dict[int, dict]:
    """Oturum numarası → dosya içeriği. Tek bir rastgele sayı üreteci sırayla kullanılır."""
    rng = random.Random(seed)
    main_cells = grid_cells(rng, len(OBJECTS), 2)
    main_pairs = [{"object": o, "cell": c} for o, c in zip(OBJECTS, main_cells, strict=True)]
    practice_cells = grid_cells(rng, len(PRACTICE_OBJECTS), 1)
    practice_pairs = [
        {"object": o, "cell": c} for o, c in zip(PRACTICE_OBJECTS, practice_cells, strict=True)
    ]
    target = span_target(rng)

    out: dict[int, dict] = {}
    for n in SESSIONS:
        if n == 0:
            tasks = {
                "object_location": object_location(rng, practice_pairs, n),
                "flanker": flanker(rng, PRACTICE_FLANKER_PER_CELL, warmup=False),
                "choice_rt": choice_rt(rng, PRACTICE_CHOICE_TRIALS, warmup=False),
                "spatial_span": spatial_span(rng, PRACTICE_SPAN_LENGTHS, target=None),
            }
        elif n == CLOSING:
            tasks = {"object_location": object_location(rng, main_pairs, n)}
        else:
            tasks = {
                "object_location": object_location(rng, main_pairs, n),
                "flanker": flanker(rng, FLANKER_PER_CELL, warmup=True),
                "choice_rt": choice_rt(rng, CHOICE_TRIALS, warmup=True),
                "spatial_span": spatial_span(rng, SPAN_LENGTHS, target),
            }
        out[n] = {
            "version": VERSION,
            "session": n,
            "tasks": {task: with_id(n, task, body) for task, body in tasks.items()},
        }
    return out


def render(doc: dict) -> str:
    return json.dumps(doc, indent=2, ensure_ascii=False) + "\n"


def path_for(out_dir: Path, session: int) -> Path:
    return out_dir / f"session_{session:02d}.json"


def write(out_dir: Path = OUT_DIR) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    for n, doc in generate().items():
        path_for(out_dir, n).write_text(render(doc), encoding="utf-8")


def check(out_dir: Path = OUT_DIR) -> list[str]:
    """Diskteki dosyalardan üreticiyle aynı olmayanların adları."""
    stale = []
    for n, doc in generate().items():
        p = path_for(out_dir, n)
        if not p.exists() or p.read_text(encoding="utf-8") != render(doc):
            stale.append(p.name)
    return stale


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="Yalnızca denetle, yazma")
    args = parser.parse_args(argv)
    if args.check:
        stale = check()
        for name in stale:
            print(f"güncel değil: {name}", file=sys.stderr)
        return 1 if stale else 0
    write()
    print(f"{len(SESSIONS)} dosya yazıldı: {OUT_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
