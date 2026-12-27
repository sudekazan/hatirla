"""Tepki sürelerinin temizlenmesi (tasarım Bölüm 13).

Hesap katılımcı × görev × oturum içinde yapılır; böylece öğrenmeye bağlı hızlanma
sınırları bozmaz.
"""

from collections.abc import Iterable
from dataclasses import dataclass

import numpy as np

MIN_RT_MS = 150.0  # daha kısası uyarana tepki olamaz
SD_LIMIT = 3.0


@dataclass(frozen=True)
class CleanRts:
    kept: tuple[float, ...]
    dropped_fast: int
    dropped_outlier: int


def clean_rts(
    rts: Iterable[float], *, min_ms: float = MIN_RT_MS, sd_limit: float = SD_LIMIT
) -> CleanRts:
    """Önce `min_ms`'den kısaları, sonra ortalamadan `sd_limit` SS'den uzak olanları atar.

    Uç değer ayıklaması bir kez yapılır, kalanlarla tekrarlanmaz.
    """
    values = [float(v) for v in rts]
    slow_enough = [v for v in values if v >= min_ms]
    kept = slow_enough
    if len(slow_enough) >= 2:
        mean, sd = np.mean(slow_enough), np.std(slow_enough, ddof=1)
        kept = [v for v in slow_enough if abs(v - mean) <= sd_limit * sd]
    return CleanRts(tuple(kept), len(values) - len(slow_enough), len(slow_enough) - len(kept))
