"""Rapor grafikleri: sunucuda çizilen, sayfaya gömülen SVG'ler.

matplotlib aynı anda birden çok iş parçacığında güvenli olmadığı için çizim tek kilitle yapılır.
İki seri renkten başka işaret ve çizgi biçimiyle de ayrılır.
"""

import base64
import io
import math
import re
import threading
from collections.abc import Sequence
from dataclasses import dataclass

import matplotlib
from matplotlib.backends.backend_svg import FigureCanvasSVG
from matplotlib.figure import Figure
from matplotlib.ticker import MaxNLocator, MultipleLocator

from analysis.metrics import CLOSING, LAST_DAILY
from app.services.report import ReportData

SURFACE = "#ffffff"
INK = "#44403c"
GRID = "#e7e5e4"
AXIS = "#a8a29e"
# Renk körlüğü ve kontrast denetiminden geçen iki renk; sıra sabittir.
STYLES = (
    {"color": "#2a78d6", "linestyle": "-", "marker": "o"},
    {"color": "#eb6834", "linestyle": (0, (4, 2)), "marker": "s"},
)
MAX_VALUE = 60_000.0  # hiçbir görevde bir yanıt bir dakika sürmez; daha büyüğü bozuk veridir, çizilmez
DODGE = 0.09  # iki serinin aynı değerdeki noktaları üst üste binmesin (oturum birimi)

_RC = {
    "svg.fonttype": "path",  # yazılar yola çevrilir; ekran ve PDF aynı görünür
    "svg.hashsalt": "hatirla",  # aynı veri aynı dosyayı verir
    "font.family": "DejaVu Sans",
    "font.size": 9,
}
_NO_METADATA = dict.fromkeys(("Creator", "Date", "Format", "Type"))
_lock = threading.Lock()


@dataclass(frozen=True)
class Series:
    label: str
    points: Sequence[tuple[int, float | None]]  # (oturum, değer)
    errors: Sequence[float | None] | None = None  # points ile aynı sırada


@dataclass(frozen=True)
class Chart:
    src: str
    alt: str
    y_max: float


def _number(value: float | None) -> float:
    return math.nan if value is None or not abs(value) <= MAX_VALUE else float(value)


def _auto_range(series: Sequence[Series]) -> tuple[float, float]:
    """Hata çubuklarını da kapsayan, yüzlere yuvarlanmış aralık."""
    lows, highs = [], []
    for s in series:
        for i, (_, value) in enumerate(s.points):
            value = _number(value)
            if math.isnan(value):
                continue
            error = _number(s.errors[i]) if s.errors else 0.0
            error = 0.0 if math.isnan(error) else error
            lows.append(value - error)
            highs.append(value + error)
    if not highs:
        return 0.0, 1000.0
    low = max(0, math.floor(min(lows) / 100)) * 100.0
    return low, max(math.ceil(max(highs) / 100) * 100.0, low + 100.0)


def _draw(
    series: Sequence[Series], y_label: str, y_range: tuple[float, float], x_max: int, integer_y: bool
) -> bytes:
    figure = Figure(figsize=(7.2, 2.9), facecolor=SURFACE, layout="constrained")
    FigureCanvasSVG(figure)
    axes = figure.add_subplot()
    sessions = range(1, x_max + 1)
    for i, s in enumerate(series):
        values = {x: _number(v) for x, v in s.points}
        errors = {x: _number(e) for (x, _), e in zip(s.points, s.errors, strict=True)} if s.errors else None
        shift = DODGE * (2 * i - len(series) + 1)
        # Yapılmamış oturum da NaN olarak verilir: çizgi boşluğun üstünden geçmez.
        axes.errorbar(
            [x + shift for x in sessions],
            [values.get(x, math.nan) for x in sessions],
            yerr=[errors.get(x, math.nan) for x in sessions] if errors else None,
            label=s.label,
            linewidth=1.8,
            markersize=6.5,
            markeredgecolor=SURFACE,
            markeredgewidth=1,
            elinewidth=1,
            capsize=2.5,
            solid_capstyle="round",
            **STYLES[i],
        )
    axes.set_xlim(0.5, x_max + 0.5)
    pad = 0.04 * (y_range[1] - y_range[0])  # uçtaki noktalar kesilmesin
    axes.set_ylim(y_range[0] - pad, y_range[1] + pad)
    axes.set_xlabel("Oturum", color=INK)
    axes.set_ylabel(y_label, color=INK)
    axes.xaxis.set_major_locator(MultipleLocator(1))
    axes.yaxis.set_major_locator(MultipleLocator(1) if integer_y else MaxNLocator(6, integer=True))
    axes.set_facecolor(SURFACE)
    axes.set_axisbelow(True)
    axes.grid(axis="y", color=GRID, linewidth=0.8)
    axes.tick_params(colors=INK, length=0)
    for side in ("top", "right", "left"):
        axes.spines[side].set_visible(False)
    axes.spines["bottom"].set_color(AXIS)
    if len(series) > 1:
        axes.legend(
            loc="lower left", bbox_to_anchor=(0, 1.0), ncols=len(series), frameon=False, labelcolor=INK
        )
    out = io.BytesIO()
    figure.savefig(out, format="svg", metadata=_NO_METADATA)
    return out.getvalue()


def line_chart(
    series: Sequence[Series],
    *,
    y_label: str,
    y_range: tuple[float, float] | None,
    x_max: int,
    alt: str,
) -> Chart:
    """Oturumlara göre çizgi grafik; `y_range` verilmezse veriye göre seçilir."""
    limits = y_range or _auto_range(series)
    with _lock, matplotlib.rc_context(_RC):
        raw = _draw(series, y_label, limits, x_max, integer_y=y_range is not None)
    svg = re.sub(rb"^.*?(?=<svg)", b"", raw, count=1, flags=re.S)  # XML bildirimi ve DOCTYPE
    src = "data:image/svg+xml;base64," + base64.b64encode(svg).decode("ascii")
    return Chart(src=src, alt=alt, y_max=limits[1])


def _alt(title: str, series: Sequence[Series]) -> str:
    """Görmeyen okuyucu için özet; bütün değerler grafiğin altındaki tabloda."""
    parts = []
    for s in series:
        known = [(x, v) for x, v in s.points if v is not None]
        if known:
            (x0, v0), (x1, v1) = known[0], known[-1]
            parts.append(f"{s.label}: oturum {x0} için {v0:.0f}, oturum {x1} için {v1:.0f}.")
        else:
            parts.append(f"{s.label}: veri yok.")
    return f"Çizgi grafik: {title}. " + " ".join(parts)


def report_charts(data: ReportData) -> dict[str, Chart]:
    sessions = data.metrics.sessions
    daily = [s for s in sessions if s.index <= LAST_DAILY]
    context = [c for c in data.context if c.index <= LAST_DAILY]

    def build(title, series, **options) -> Chart:
        return line_chart(series, alt=_alt(title, series), **options)

    return {
        "objects": build(
            "oturumlara göre doğru yerleştirilen nesne sayısı",
            (
                Series("Anlık", [(s.index, s.objects and s.objects.immediate_correct) for s in sessions]),
                Series("Gecikmeli", [(s.index, s.objects and s.objects.delayed_correct) for s in sessions]),
            ),
            y_label="Doğru sayısı",
            y_range=(0, 8),
            x_max=CLOSING,
        ),
        "rt": build(
            "oturumlara göre ortalama tepki süresi (ms) ve standart sapması",
            (
                Series(
                    "Oklu dikkat",
                    [(s.index, s.flanker and s.flanker.rt.mean_ms) for s in daily],
                    [s.flanker and s.flanker.rt.sd_ms for s in daily],
                ),
                Series(
                    "Seçimli tepki",
                    [(s.index, s.choice and s.choice.mean_ms) for s in daily],
                    [s.choice and s.choice.sd_ms for s in daily],
                ),
            ),
            y_label="Tepki süresi (ms)",
            y_range=None,
            x_max=LAST_DAILY,
        ),
        "span": build(
            "oturumlara göre en uzun doğru dizi",
            (Series("En uzun dizi", [(s.index, s.span and s.span.longest) for s in daily]),),
            y_label="En uzun dizi",
            y_range=(0, 9),
            x_max=LAST_DAILY,
        ),
        "context": build(
            "oturumlara göre uyku ve yorgunluk yanıtları (1–5)",
            (
                Series("Uyku", [(c.index, c.sleep) for c in context]),
                Series("Yorgunluk", [(c.index, c.fatigue) for c in context]),
            ),
            y_label="Yanıt (1–5)",
            y_range=(1, 5),
            x_max=LAST_DAILY,
        ),
    }
