"""Sonuç grafikleri: Word belgesine konabilecek PNG dosyaları (300 dpi)."""

from collections.abc import Sequence
from pathlib import Path

import matplotlib
import numpy as np
from matplotlib.axes import Axes
from matplotlib.backends.backend_agg import FigureCanvasAgg
from matplotlib.figure import Figure
from matplotlib.ticker import FuncFormatter, MultipleLocator
from scipy import stats as sp
from sklearn.metrics import roc_curve

from analysis.dataset import Dataset
from analysis.metrics import LAST_DAILY
from analysis.stats import HEALTHY, IMPAIRED, AucResult, model_table, person_table

INK, GRID, AXIS = "#44403c", "#e7e5e4", "#a8a29e"
LABEL = "Simüle veri"
# Panel raporundaki, renk körlüğü denetiminden geçmiş iki renk; işaret ve çizgi de farklıdır.
GROUPS = {
    HEALTHY: {"label": "Sağlıklı", "color": "#2a78d6", "linestyle": "-", "marker": "o"},
    IMPAIRED: {"label": "HBB", "color": "#eb6834", "linestyle": (0, (4, 2)), "marker": "s"},
}
UNKNOWN = {"label": "Grubu bilinmeyen", "color": AXIS, "marker": "^"}
CURVES = (
    {"color": INK, "linestyle": (0, (1, 1.5))},
    {"color": "#eb6834", "linestyle": (0, (4, 2))},
    {"color": "#2a78d6", "linestyle": "-"},
)
_RC = {"font.family": "DejaVu Sans", "font.size": 10, "text.color": INK, "axes.labelcolor": INK}


def _axes(x_label: str, y_label: str, *, square: bool = False) -> tuple[Figure, Axes]:
    with matplotlib.rc_context(_RC):
        fig = Figure(figsize=(5.6, 5.4) if square else (7, 4.2), layout="constrained", facecolor="white")
        FigureCanvasAgg(fig)
        ax = fig.add_subplot()
        ax.set_xlabel(x_label)
        ax.set_ylabel(y_label)
    ax.spines[["top", "right"]].set_visible(False)
    ax.spines[["left", "bottom"]].set_color(AXIS)
    ax.tick_params(colors=INK, length=0)
    ax.grid(color=GRID, linewidth=0.8)
    ax.set_axisbelow(True)
    return fig, ax


def _comma(ax: Axes, digits: int, *, both: bool = False) -> None:
    formatter = FuncFormatter(lambda v, _: f"{v:.{digits}f}".replace(".", ","))
    ax.yaxis.set_major_formatter(formatter)
    if both:
        ax.xaxis.set_major_formatter(formatter)


def _legend(ax: Axes, **options) -> None:
    with matplotlib.rc_context(_RC):
        ax.legend(frameon=False, labelcolor=INK, **options)


def learning_figure(ds: Dataset) -> Figure:
    """İki grubun oturuma göre ortalama anlık doğru sayısı ve %95 güven aralığı."""
    table = model_table(ds)
    fig, ax = _axes("Oturum", "Anlık doğru sayısı (0–8)")
    for shift, (group, style) in zip((-0.09, 0.09), GROUPS.items(), strict=True):
        rows = table[table.group == group].groupby("session_index").immediate_correct.agg(["mean", "std", "count"])
        margin = sp.t.ppf(0.975, (rows["count"] - 1).clip(lower=1)) * rows["std"] / np.sqrt(rows["count"])
        ax.errorbar(
            rows.index + shift, rows["mean"], yerr=margin.fillna(0), linewidth=2, markersize=6, elinewidth=1,
            capsize=2, **style,
        )  # fmt: skip
    ax.set_ylim(0, 8)
    ax.set_xlim(0.5, LAST_DAILY + 0.5)
    ax.xaxis.set_major_locator(MultipleLocator(1))
    _legend(ax, loc="lower right")
    return fig


def variability_figure(ds: Dataset) -> Figure:
    """Kişilerin oklu dikkatteki değişim katsayısı; her nokta bir kişidir, çizgi ortancadır."""
    people = person_table(ds)
    fig, ax = _axes("", "Oklu dikkat değişim katsayısı")
    rng = np.random.default_rng(0)  # noktalar üst üste binmesin diye yana kaydırılır
    for x, (group, style) in enumerate(GROUPS.items()):
        values = people.flanker_cv_mean[people.group == group].dropna()
        if values.empty:
            continue
        ax.scatter(
            x + rng.uniform(-0.16, 0.16, len(values)), values, s=42, color=style["color"], marker=style["marker"],
            edgecolors="white", linewidths=1,
        )  # fmt: skip
        middle = values.median()
        ax.plot([x - 0.26, x + 0.26], [middle, middle], color=INK, linewidth=2)
        ax.annotate(
            f"ortanca {middle:.2f}".replace(".", ","), (x + 0.28, middle), va="center", color=INK, fontsize=10,
            fontfamily="DejaVu Sans",
        )  # fmt: skip
    ax.set_xticks([0, 1], [style["label"] for style in GROUPS.values()], fontfamily="DejaVu Sans")
    ax.set_xlim(-0.5, 1.7)
    ax.set_ylim(bottom=0)
    ax.grid(visible=False, axis="x")
    _comma(ax, 2)
    return fig


def roc_figure(results: Sequence[AucResult], names: Sequence[str]) -> Figure:
    """Modellerin ROC eğrileri; `names` göstergedeki adlardır."""
    fig, ax = _axes("Yanlış pozitif oranı", "Doğru pozitif oranı", square=True)
    ax.plot([0, 1], [0, 1], color=AXIS, linewidth=1)
    for result, name, style in zip(results, names, CURVES, strict=True):
        x, y, _ = roc_curve(result.y, result.scores, drop_intermediate=False)
        ax.plot(x, y, linewidth=2, label=f"{name} (AUC {result.auc:.2f})".replace(".", ","), **style)
    ax.set_xlim(-0.01, 1.01)
    ax.set_ylim(-0.01, 1.01)
    ax.set_aspect("equal")
    _comma(ax, 1, both=True)
    _legend(ax, loc="lower right", fontsize=9)
    return fig


def weeks_figure(ds: Dataset) -> Figure:
    """Hafta 1 ve hafta 2'nin ortalama anlık doğru sayısı; her nokta bir kişidir."""
    fig, ax = _axes("Hafta 1: anlık doğru sayısı", "Hafta 2: anlık doğru sayısı", square=True)
    ax.plot([0, 8], [0, 8], color=AXIS, linewidth=1)
    ax.annotate("değişim yok", (0.5, 0.5), xytext=(4, -10), textcoords="offset points", color=INK, fontsize=9,
                fontfamily="DejaVu Sans")  # fmt: skip
    people = ds.participants
    for group, style in {**GROUPS, "bilinmiyor": UNKNOWN}.items():
        rows = people[people.group == group].dropna(subset=["immediate_correct_week1", "immediate_correct_week2"])
        if len(rows):
            ax.scatter(
                rows.immediate_correct_week1, rows.immediate_correct_week2, s=42, color=style["color"],
                marker=style["marker"], edgecolors="white", linewidths=1, label=style["label"],
            )  # fmt: skip
    ax.set_xlim(0, 8)
    ax.set_ylim(0, 8)
    ax.set_aspect("equal")
    _legend(ax, loc="lower right")
    return fig


def save(fig: Figure, path: Path, *, simulated: bool) -> None:
    if simulated:
        # Grafik belgeye tek başına konsa da etiketi üzerindedir.
        fig.suptitle(LABEL, x=0.99, ha="right", fontsize=10, fontweight="bold", color=INK, fontfamily="DejaVu Sans")
    with matplotlib.rc_context(_RC):
        fig.savefig(path, dpi=300)
