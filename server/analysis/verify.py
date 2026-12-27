"""Analiz paketini sınar: bilinen etkiyi buluyor mu, etki yokken uyduruyor mu? (Öneri, T4)

    python -m analysis.verify --studies 1000 --jobs 4 --out sonuc.md

Her çalışma yeni bir simüle kohorttur (grup başına 26 kişi). Yarısında öğrenme eğimi farkı
d = 0,8'dir, yarısında iki grup aynıdır.
"""

import argparse
import os
import sys
from collections.abc import Sequence
from dataclasses import dataclass
from functools import cache
from multiprocessing import get_context
from pathlib import Path

ALPHA = 0.05
MIN_POWER = 0.80
FALSE_POSITIVE_RANGE = (0.035, 0.065)
FIRST_NULL_SEED = 100_001
EXPECTED_FATIGUE = -8 * 0.012  # nesne sayısı × puan başına olasılık


@dataclass(frozen=True)
class StudyResult:
    converged: bool
    p_interaction: float | None  # H1'in asıl testi
    p_group_cv: float | None  # oklu dikkat değişim katsayısında grup farkı (düzeltmesiz)
    fatigue: float | None


@dataclass(frozen=True)
class Summary:
    studies: int
    power: float
    power_ci: tuple[float, float]
    false_positive: float
    false_positive_ci: tuple[float, float]
    cv_power: float
    cv_false_positive: float
    fatigue_mean: float | None
    not_converged: int


@cache
def _stimuli() -> dict[int, dict]:
    from tools.generate_stimuli import generate

    return generate()


def one_study(seed: int, *, null: bool) -> StudyResult:
    from analysis.cohort import EFFECT, NO_EFFECT, cohort_dataset, make_cohort
    from analysis.stats import fit_mixed, model_table

    table = model_table(cohort_dataset(make_cohort(seed, NO_EFFECT if null else EFFECT), _stimuli()))
    learning, variability = fit_mixed(table, "immediate_correct"), fit_mixed(table, "flanker_cv")
    fatigue = learning.covariates.get("fatigue")
    return StudyResult(
        learning.converged,
        learning.interaction.p if learning.interaction else None,
        variability.group.p if variability.group else None,
        fatigue.value if fatigue else None,
    )


def _task(args: tuple[int, bool]) -> StudyResult:
    seed, null = args
    return one_study(seed, null=null)


def wilson(count: int, n: int) -> tuple[float, float]:
    """Bir oranın %95 güven aralığı."""
    z = 1.959964
    p, extra = count / n, z**2 / n
    middle = (p + extra / 2) / (1 + extra)
    half = z / (1 + extra) * ((p * (1 - p) + extra / 4) / n) ** 0.5
    return middle - half, middle + half


def _found(ps: Sequence[float | None]) -> int:
    """Anlamlı çıkan çalışma sayısı; çözülemeyen model bulunamadı sayılır."""
    return sum(1 for p in ps if p is not None and p < ALPHA)


def summarise(effect: Sequence[StudyResult], null: Sequence[StudyResult]) -> Summary:
    found, false = _found([s.p_interaction for s in effect]), _found([s.p_interaction for s in null])
    fatigue = [s.fatigue for s in (*effect, *null) if s.fatigue is not None]
    return Summary(
        studies=len(effect),
        power=found / len(effect),
        power_ci=wilson(found, len(effect)),
        false_positive=false / len(null),
        false_positive_ci=wilson(false, len(null)),
        cv_power=_found([s.p_group_cv for s in effect]) / len(effect),
        cv_false_positive=_found([s.p_group_cv for s in null]) / len(null),
        fatigue_mean=sum(fatigue) / len(fatigue) if fatigue else None,
        not_converged=sum(1 for s in (*effect, *null) if not s.converged),
    )


def passed(s: Summary) -> bool:
    low, high = FALSE_POSITIVE_RANGE
    return s.power >= MIN_POWER and low <= s.false_positive <= high


def _percent(value: float) -> str:
    return f"%{100 * value:.1f}".replace(".", ",")


def report(s: Summary) -> str:
    fatigue = "—" if s.fatigue_mean is None else f"{s.fatigue_mean:.3f}".replace("-", "−").replace(".", ",")
    expected = f"{EXPECTED_FATIGUE:.3f}".replace("-", "−").replace(".", ",")
    verdict = "Ölçüt tuttu." if passed(s) else "Ölçüt tutmadı."
    low, high = map(_percent, FALSE_POSITIVE_RANGE)

    def interval(ci: tuple[float, float]) -> str:
        return f"{_percent(ci[0])} – {_percent(ci[1])}"

    return f"""Simüle veri: {s.studies} + {s.studies} çalışma (etkili + etkisiz), grup başına 26 kişi.

**{verdict}** Ölçüt: güç en az {_percent(MIN_POWER)}, yanlış pozitif oranı {low} – {high}.

| | Sonuç | %95 güven aralığı | Hedef |
|---|---|---|---|
| Güç (öğrenme eğimi farkı, d = 0,8) | {_percent(s.power)} | {interval(s.power_ci)} | en az {_percent(MIN_POWER)} |
| Yanlış pozitif oranı | {_percent(s.false_positive)} | {interval(s.false_positive_ci)} | yaklaşık %5 |

| Diğer etkiler | Sonuç |
|---|---|
| Oklu dikkat değişkenliğindeki grup farkını bulma (düzeltmesiz p) | {_percent(s.cv_power)} |
| Aynı testte yanlış pozitif oranı (düzeltmesiz p) | {_percent(s.cv_false_positive)} |
| Yorgunluk katsayısının ortalaması (simülasyona konan: {expected}) | {fatigue} |
| Çözülemeyen model | {s.not_converged} |
"""


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m analysis.verify", description="Analiz paketini sınar")
    parser.add_argument("--studies", type=int, default=1000, help="Her koşulda çalışma sayısı")
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args(argv)
    if args.studies < 1 or args.jobs < 1:
        parser.error("--studies ve --jobs en az 1 olmalı")
    if args.out.exists():
        print(f"Hata: {args.out} zaten var; başka bir ad verin.", file=sys.stderr)
        return 2

    seeds = [(1 + i, False) for i in range(args.studies)]
    seeds += [(FIRST_NULL_SEED + i, True) for i in range(args.studies)]
    # Süreçler zaten paralel; her birinde matris hesabı tek iş parçacığıyla yapılır.
    for name in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
        os.environ.setdefault(name, "1")
    with get_context("spawn").Pool(args.jobs) as pool:
        results = pool.map(_task, seeds, chunksize=max(1, min(10, args.studies // args.jobs)))
    text = report(summarise(results[: args.studies], results[args.studies :]))
    args.out.write_text(text, encoding="utf-8")
    print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
