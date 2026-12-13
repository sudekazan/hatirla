"""Bellekte tutulan kayan pencere sınırlayıcı. Tek uvicorn süreci için yeterlidir."""

import threading
import time
from collections import deque
from collections.abc import Callable

# Bu kadar anahtar birikince süresi dolmuş anahtarlar temizlenir.
_PRUNE_THRESHOLD = 10_000


class SlidingWindowLimiter:
    def __init__(
        self,
        limit: int,
        window_seconds: float,
        clock: Callable[[], float] = time.monotonic,
    ):
        self.limit = limit
        self.window_seconds = window_seconds
        self._clock = clock
        self._hits: dict[str, deque[float]] = {}
        self._lock = threading.Lock()

    def hit(self, key: str) -> bool:
        """İsteği sayar; izinliyse True, sınır aşıldıysa False döner."""
        with self._lock:
            now = self._clock()
            cutoff = now - self.window_seconds
            if len(self._hits) > _PRUNE_THRESHOLD:
                self._prune(cutoff)
            hits = self._hits.setdefault(key, deque())
            while hits and hits[0] <= cutoff:
                hits.popleft()
            if len(hits) >= self.limit:
                return False
            hits.append(now)
            return True

    def _prune(self, cutoff: float) -> None:
        for key in [k for k, v in self._hits.items() if not v or v[-1] <= cutoff]:
            del self._hits[key]
