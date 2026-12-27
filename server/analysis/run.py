"""Analizleri çalıştıran komut: tablolar, grafikler ve tek sayfalık sonuç.

    python -m analysis.run zip hatirla-veri-20270220.zip --out sonuc [--demo]
    python -m analysis.run sim --out sonuc [--seed 1] [--per-group 26] [--no-effect]
"""

import argparse
import base64
import csv
import math
import sys
from collections.abc import Callable, Sequence
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from jinja2 import Environment, FileSystemLoader, StrictUndefined
from matplotlib.figure import Figure

from analysis import figures, stats
from analysis.cohort import EFFECT, NO_EFFECT, cohort_dataset, make_cohort
from analysis.dataset import CODE, Dataset, DatasetError, read_export

PAGE = "sonuclar.html"
NOT_SOLVED, TOO_FEW = "Model çözülemedi", "Veri yetersiz"
METRICS = {  # ölçüm → (adı, ondalık basamak)
    "immediate_correct": ("Anlık doğru sayısı", 2),
    "delayed_correct": ("Gecikmeli doğru sayısı", 2),
    "flanker_mean_ms": ("Oklu dikkat, ortalama (ms)", 1),
    "flanker_sd_ms": ("Oklu dikkat, standart sapma (ms)", 1),
    "flanker_cv": ("Oklu dikkat, değişim katsayısı", 3),
    "distractor_ms": ("Oklu dikkat, dikkat dağıtıcı etkisi (ms)", 1),
    "choice_mean_ms": ("Seçimli tepki, ortalama (ms)", 1),
    "choice_sd_ms": ("Seçimli tepki, standart sapma (ms)", 1),
    "choice_cv": ("Seçimli tepki, değişim katsayısı", 3),
    "span_longest": ("Uzamsal dizi, en uzun doğru dizi", 2),
    "immediate_s1": ("Oturum 1'de anlık doğru sayısı", 2),
    "immediate_slope": ("Anlık doğru sayısının eğimi", 2),
    "immediate_mean": ("Anlık doğru sayısı, ortalama", 2),
    "delayed_mean": ("Gecikmeli doğru sayısı, ortalama", 2),
    "flanker_sd_mean": ("Oklu dikkat, standart sapma", 2),
    "flanker_cv_mean": ("Oklu dikkat, değişim katsayısı", 2),
    "choice_sd_mean": ("Seçimli tepki, standart sapma", 2),
    "choice_cv_mean": ("Seçimli tepki, değişim katsayısı", 2),
    "span_mean": ("Uzamsal dizi, en uzun doğru dizi", 2),
}
COVARIATES = {
    "age": "Yaş (yıl)",
    "education_years": "Eğitim (yıl)",
    "sleep": "Uyku (1–5)",
    "fatigue": "Yorgunluk (1–5)",
    "start_hour": "Oturum saati",
    "missed_days": "Kaçırılan gün",
}
MODELS = {"a": "Yalnızca oturum 1", "b": "14 oturum ortalaması", "c": "Ortalama + eğim + değişkenlik"}


def number(value: float | None, digits: int) -> str:
    if value is None or not math.isfinite(value):
        return "—"
    text = f"{value:.{digits}f}"
    if float(text) == 0:
        text = text.lstrip("-")
    return text.replace("-", "−").replace(".", ",")


def p_value(p: float | None) -> str:
    if p is None or not math.isfinite(p):
        return "—"
    return "< 0,001" if p < 0.001 else number(p, 3)


# --- Sayfanın parçaları ---


@dataclass(frozen=True)
class Column:
    key: str  # CSV'deki ad
    title: str
    show: Callable[[Any], str] = str


@dataclass(frozen=True)
class EstimateColumn:
    """Tahmin: sayfada "değer (alt; üst)" ve p, CSV'de dört ayrı sütun."""

    key: str
    title: str


@dataclass(frozen=True)
class Table:
    file: str
    caption: str
    columns: Sequence[Column | EstimateColumn]
    rows: Sequence[Sequence[Any]]

    def titles(self) -> list[str]:
        out = []
        for c in self.columns:
            out += [f"{c.title} (%95 GA)", "p"] if isinstance(c, EstimateColumn) else [c.title]
        return out

    def shown(self) -> list[list[str]]:
        out = []
        for row in self.rows:
            cells = []
            for c, v in zip(self.columns, row, strict=True):
                cells += v.shown() if isinstance(c, EstimateColumn) else [c.show(v)]
            out.append(cells)
        return out

    def csv_columns(self) -> list[str]:
        out = []
        for c in self.columns:
            suffixes = ("", "_alt", "_ust", "_p") if isinstance(c, EstimateColumn) else ("",)
            out += [c.key + suffix for suffix in suffixes]
        return out

    def csv_rows(self) -> list[list[Any]]:
        return [[x for v in row for x in (v.cells() if isinstance(v, EstimateCell) else [v])] for row in self.rows]


@dataclass(frozen=True)
class Picture:
    file: str
    figure: Figure
    alt: str
    src: str = ""


@dataclass
class Section:
    title: str
    question: str
    findings: list[str] = field(default_factory=list)
    tables: list[Table] = field(default_factory=list)
    pictures: list[Picture] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)
    error: str | None = None


def _num(digits: int) -> Callable[[float | None], str]:
    return lambda value: number(value, digits)


def _metric(name: str) -> str:
    return METRICS[name][0]


# Farklı ölçümler aynı sütunda farklı basamak ister; hücre (değer, basamak) çiftidir.
@dataclass(frozen=True)
class Scaled:
    value: float | None
    digits: int


def _scaled(cell: Scaled) -> str:
    return number(cell.value, cell.digits)


@dataclass(frozen=True)
class EstimateCell:
    estimate: stats.Estimate | None
    digits: int
    missing: str = NOT_SOLVED  # tahmin yoksa yazılacak

    def shown(self) -> list[str]:
        e = self.estimate
        if e is None:
            return [self.missing, "—"]
        low, high = number(e.low, self.digits), number(e.high, self.digits)
        return [f"{number(e.value, self.digits)} ({low}; {high})", p_value(e.p)]

    def cells(self) -> list[float | None]:
        e = self.estimate
        return [None] * 4 if e is None else [e.value, e.low, e.high, e.p]


_PEOPLE = [Column("kisi", "Kişi"), Column("eksik_kisi", "Verisi eksik kişi")]
_COUNTS = [Column("kisi", "Kişi"), Column("oturum", "Oturum"), Column("cikarilan", "Çıkarılan")]


def _cell(r: stats.MixedResult, estimate: stats.Estimate | None, digits: int) -> EstimateCell:
    return EstimateCell(estimate, digits, TOO_FEW if r.reason else NOT_SOLVED)


def _interval(e: stats.Estimate, digits: int) -> str:
    p = p_value(e.p)
    return f"(%95 GA {number(e.low, digits)}; {number(e.high, digits)}), p {p if p.startswith('<') else '= ' + p}"


def _h1(ds: Dataset, section: Section) -> None:
    results = stats.h1(ds)
    main = results[0]
    if main.interaction is None:
        section.findings.append(f"{NOT_SOLVED}: ölçüm hiç değişmiyor ya da hesap yakınsamadı.")
    else:
        section.findings.append(
            f"Oturum × grup etkileşimi: {number(main.interaction.value, 2)} doğru/oturum "
            f"{_interval(main.interaction, 2)}."
        )
    rows = []
    for r in results:
        time = "oturum" if r.time == "linear" else "ln(oturum)"
        rows.append(
            [_metric(r.outcome), time, r.n_people, r.n_sessions, r.n_dropped,
             _cell(r, r.interaction, 3), _cell(r, r.group, 2)]
        )  # fmt: skip
        if r.reason:
            section.notes.append(f"{_metric(r.outcome)}, {time}: {r.reason}")
    section.tables.append(
        Table(
            "h1_ogrenme.csv", "Asıl analiz ilk satırdır; diğer ikisi ek analizdir.",
            [Column("olcum", "Ölçüm"), Column("zaman", "Zaman"), *_COUNTS,
             EstimateColumn("etkilesim", "Eğim farkı"), EstimateColumn("grup", "Dönem ortasında fark")],
            rows,
        )
    )  # fmt: skip
    if main.covariates:
        section.tables.append(
            Table(
                "h1_ortak_degiskenler.csv",
                "Asıl modelde ortak değişkenlerin etkisi (bir birim artış başına doğru sayısı)",
                [Column("degisken", "Değişken"), EstimateColumn("etki", "Etki")],
                [[COVARIATES[name], EstimateCell(e, 3)] for name, e in main.covariates.items()],
            )
        )  # fmt: skip
    section.pictures.append(
        Picture(
            "ogrenme.png", figures.learning_figure(ds),
            "İki grubun oturum 1–14'teki ortalama anlık doğru sayısı ve %95 güven aralıkları. "
            "Modelin bulduğu değerler tablodadır.",
        )
    )  # fmt: skip


def _h2(ds: Dataset, section: Section) -> None:
    rows = []
    for r, p_holm in stats.h2(ds):
        digits = METRICS[r.outcome][1]
        rows.append(
            [_metric(r.outcome), r.n_people, r.n_sessions, r.n_dropped,
             _cell(r, r.group, digits), p_holm, _cell(r, r.interaction, digits + 1)]
        )  # fmt: skip
        if r.reason:
            section.notes.append(f"{_metric(r.outcome)}: {r.reason}")
        if r.group is not None:
            section.findings.append(
                f"{_metric(r.outcome)}, grup farkı: {number(r.group.value, digits)} {_interval(r.group, digits)}; "
                f"Holm ile düzeltilmiş p: {p_value(p_holm)}."
            )
    section.tables.append(
        Table(
            "h2_degiskenlik.csv", "Asıl test, dönem ortasındaki grup farkıdır (HBB − sağlıklı).",
            [Column("olcum", "Ölçüm"), *_COUNTS, EstimateColumn("grup", "Grup farkı"),
             Column("grup_p_holm", "p (Holm)", p_value), EstimateColumn("etkilesim", "Eğim farkı")],
            rows,
        )
    )  # fmt: skip
    section.pictures.append(
        Picture(
            "degiskenlik.png", figures.variability_figure(ds),
            "Kişilerin oklu dikkatteki değişim katsayısı, gruplara göre noktalar ve ortanca çizgisi.",
        )
    )  # fmt: skip


def _h3(ds: Dataset, section: Section) -> None:
    results = stats.h3(ds)
    section.findings.append(
        "AUC: " + "; ".join(
            f"{MODELS[r.name].lower()} {number(r.auc, 2)} (%95 GA {number(r.low, 2)}; {number(r.high, 2)})"
            for r in results
        ) + "."
    )  # fmt: skip
    section.tables.append(
        Table(
            "h3_ayirt_etme.csv", "AUC 1 kusursuz ayırt etme, 0,5 yazı tura demektir.",
            [Column("model", "Model"), *_PEOPLE,
             Column("auc", "AUC", _num(2)), Column("auc_alt", "%95 GA alt", _num(2)),
             Column("auc_ust", "%95 GA üst", _num(2))],
            [[MODELS[r.name], r.n_people, r.n_dropped, r.auc, r.low, r.high] for r in results],
        )
    )  # fmt: skip
    section.notes.append(
        "Her modelde yaş ve eğitim de vardır. Her kişinin tahmini, o kişi dışarıda bırakılarak kurulan modelden "
        "gelir. Bu yöntemde gruplar arasında hiç fark yokken AUC 0,5'in altına düşebilir."
    )
    section.pictures.append(
        Picture(
            "ayirt-etme.png", figures.roc_figure(results, [MODELS[r.name] for r in results]),
            "Üç modelin ROC eğrisi. AUC değerleri: "
            + ", ".join(f"{MODELS[r.name].lower()} {number(r.auc, 2)}" for r in results) + ".",
        )
    )  # fmt: skip


def _h4(ds: Dataset, section: Section) -> None:
    weeks, slope = stats.h4(ds)
    section.findings.append(
        f"Öğrenme eğiminin güvenirliği (tek ve çift oturumlar, Spearman-Brown ile düzeltilmiş): "
        f"{number(slope.corrected, 2)}."
    )
    section.tables += [
        Table(
            "h4_guvenirlik.csv", "Hafta 1 ve hafta 2 ortalamalarının tutarlılığı, ICC(3,1)",
            [Column("olcum", "Ölçüm"), *_PEOPLE, Column("icc", "ICC", _num(2)),
             Column("icc_alt", "%95 GA alt", _num(2)), Column("icc_ust", "%95 GA üst", _num(2)),
             Column("degisim", "Hafta 2 − hafta 1", _scaled)],
            [[_metric(r.metric), r.n_people, r.n_dropped, r.icc, r.low, r.high,
              Scaled(r.mean_change, METRICS[r.metric][1])]
             for r in weeks],
        ),
        Table(
            "h4_egim.csv", "Öğrenme eğiminin güvenirliği",
            [*_PEOPLE, Column("korelasyon", "Tek–çift korelasyonu", _num(2)),
             Column("duzeltilmis", "Spearman-Brown", _num(2))],
            [[slope.n_people, slope.n_dropped, slope.r, slope.corrected]],
        ),
    ]  # fmt: skip
    section.pictures.append(
        Picture(
            "haftalar.png", figures.weeks_figure(ds),
            "Kişilerin hafta 1 ve hafta 2'deki ortalama anlık doğru sayısı; çizginin üstündekiler ikinci hafta "
            "daha çok doğru yapmıştır.",
        )
    )  # fmt: skip


def _moca(ds: Dataset, section: Section) -> None:
    section.tables.append(
        Table(
            "moca.csv", "Spearman korelasyonu",
            [Column("olcum", "Ölçüm"), *_PEOPLE, Column("rho", "rho", _num(2)),
             Column("p", "p", p_value), Column("p_holm", "p (Holm)", p_value)],
            [[_metric(r.metric), r.n_people, r.n_dropped, r.rho, r.p, r.p_holm] for r in stats.validity(ds)],
        )
    )  # fmt: skip


def _effects(ds: Dataset, section: Section) -> None:
    section.tables.append(
        Table(
            "etki_buyuklukleri.csv",
            "Cohen d (HBB − sağlıklı), kişi ortalamalarından; "
            f"her grupta verisi olan en az {stats.MIN_PER_GROUP} kişi yoksa boş",
            [Column("olcum", "Ölçüm"), Column("saglikli_kisi", "Sağlıklı kişi"), Column("hbb_kisi", "HBB kişi"),
             Column("d", "d", _num(2))],
            [[_metric(r.metric), r.n_healthy, r.n_impaired, r.d] for r in stats.effect_sizes(ds)],
        )
    )  # fmt: skip


SECTIONS: tuple[tuple[str, str, Callable[[Dataset, Section], None]], ...] = (
    ("Öğrenme (H1)", "İki grup 14 gün boyunca aynı hızda mı öğreniyor?", _h1),
    ("Tepki süresi değişkenliği (H2)", "İki grubun tepki süreleri aynı ölçüde mi oynuyor?", _h2),
    ("Grupları ayırt etme (H3)", "14 günlük ölçüm, tek günlük ölçümden daha iyi ayırt ediyor mu?", _h3),
    ("Güvenirlik (H4)", "Ölçümler iki hafta arasında tutarlı mı?", _h4),
    ("MoCA ile ilişki", "Uygulamanın ölçümleri kâğıt-kalem testiyle birlikte değişiyor mu?", _moca),
    ("Etki büyüklükleri", "İki grup arasındaki farklar ne kadar büyük?", _effects),
)
LIMITS = (
    "Telefonların dokunuşu bildirme gecikmesi birbirinden farklıdır (yavaş çekimde iki telefon arasında yaklaşık "
    "15 ms). Bu fark ayrıca düzeltilmez; değişim katsayısını ve kişiler arası karşılaştırmaları az da olsa etkiler.",
    "Nesne–konum görevi, nesneler gösterildikten sonra kesilip baştan yapıldıysa o günün gecikmeli doğru sayısı "
    "olduğundan yüksek çıkabilir.",
    "Değeri eksik olan oturumlar ilgili modelden çıkarılır; eksik değer tahmin edilmez.",
)


def _sections(ds: Dataset) -> list[Section]:
    out = []
    for title, question, build in SECTIONS:
        section = Section(title, question)
        try:
            build(ds, section)
        except stats.NotEnoughData as reason:
            section = Section(title, question, error=str(reason))
        out.append(section)
    return out


def _csv_cell(value: Any) -> Any:
    if isinstance(value, Scaled):
        value = value.value
    if value is None or (isinstance(value, float) and not math.isfinite(value)):
        return ""
    return value


def _write_csv(path: Path, columns: Sequence[str], rows: Sequence[Sequence[Any]]) -> None:
    with path.open("w", encoding="utf-8", newline="") as file:
        writer = csv.writer(file)
        writer.writerow(columns)
        writer.writerows([_csv_cell(v) for v in row] for row in rows)


def analyse(ds: Dataset, out: Path, *, notes: Sequence[str] = ()) -> None:
    """Bütün analizleri yapar ve `out` klasörüne yazar; `notes` sayfanın başında gösterilir."""
    sections = _sections(ds)
    (out / "tablolar").mkdir(parents=True)
    (out / "grafikler").mkdir()
    # kisiler.csv kişi düzeyinde veridir; klasör git'e hiç eklenmesin (repo herkese açık).
    (out / ".gitignore").write_text("*\n")

    people = stats.person_table(ds).reset_index()
    _write_csv(out / "tablolar" / "kisiler.csv", list(people.columns), people.astype(object).values.tolist())
    for section in sections:
        for table in section.tables:
            _write_csv(out / "tablolar" / table.file, table.csv_columns(), table.csv_rows())
        embedded = []
        for picture in section.pictures:
            path = out / "grafikler" / picture.file
            figures.save(picture.figure, path, simulated=ds.simulated)
            src = "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode()
            embedded.append(Picture(picture.file, picture.figure, picture.alt, src))
        section.pictures = embedded

    counts = ds.participants.group.value_counts()
    environment = Environment(
        loader=FileSystemLoader(Path(__file__).parent), autoescape=True, undefined=StrictUndefined, trim_blocks=True,
        lstrip_blocks=True,
    )  # fmt: skip
    summary = [
        f"{len(ds.participants)} kişi: {counts.get(stats.HEALTHY, 0)} sağlıklı, {counts.get(stats.IMPAIRED, 0)} HBB, "
        f"{counts.get('bilinmiyor', 0)} grubu bilinmeyen.",
        f"{len(ds.sessions)} oturum (oturum 1–15).",
    ]
    last = ds.sessions.groupby(CODE).session_index.max()
    summary.append(f"14. oturuma gelmeyen: {int((last < 14).sum()) + len(ds.participants) - len(last)} kişi.")
    html = environment.get_template(PAGE).render(
        label=figures.LABEL if ds.simulated else None, notes=notes, summary=summary, sections=sections, limits=LIMITS
    )
    (out / PAGE).write_text(html, encoding="utf-8")


# --- Komut satırı ---


def _positive(text: str) -> int:
    value = int(text)
    if value < 1:
        raise argparse.ArgumentTypeError("1 ya da daha büyük olmalı")
    return value


def _parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="python -m analysis.run", description="Hatırla verisinin istatistikleri")
    commands = parser.add_subparsers(dest="command", required=True)
    from_zip = commands.add_parser("zip", help="Panelden indirilen dışa aktarımı inceler")
    from_zip.add_argument("file", type=Path)
    from_zip.add_argument("--demo", action="store_true", help="Yalnızca örnek (simüle) katılımcılar")
    sim = commands.add_parser("sim", help="İki sahte grup üretip inceler")
    sim.add_argument("--seed", type=_positive, default=1)
    sim.add_argument("--per-group", type=_positive, default=26)
    sim.add_argument("--no-effect", action="store_true", help="İki grup arasında fark olmasın")
    for command in (from_zip, sim):
        command.add_argument("--out", type=Path, required=True, help="Sonuçların yazılacağı yeni klasör")
    return parser


def _load(args: argparse.Namespace) -> tuple[Dataset, list[str]]:
    if args.command == "zip":
        ds = read_export(args.file, demo=args.demo)
        if ds.participants.empty:
            hint = "" if args.demo else " Örnek katılımcılar için --demo ekleyin."
            raise DatasetError(f"{args.file.name} içinde uygun katılımcı yok.{hint}")
        return ds, []

    from tools.generate_stimuli import generate

    people = make_cohort(args.seed, NO_EFFECT if args.no_effect else EFFECT, per_group=args.per_group)
    notes = [
        "Buradaki kişiler bilgisayarda üretildi, gerçek kişi değildir. Grupların özellikleri varsayımdır; "
        "literatürden ya da hastalardan gelmez. MoCA puanları öğrenmeyle bağlantılı üretildi. "
        "Sayfa yalnızca analiz kodunun çalıştığını gösterir."
    ]
    if args.no_effect:
        notes.append("Bu kohortta iki grup arasında fark konmadı; bulunan her fark rastlantıdır.")
    return cohort_dataset(people, generate()), notes


def main(argv: list[str] | None = None) -> int:
    args = _parser().parse_args(argv)
    try:
        if args.out.exists() and (not args.out.is_dir() or any(args.out.iterdir())):
            raise DatasetError(f"{args.out} boş değil. Eski sonuçlar silinmesin diye yeni bir klasör adı verin.")
        ds, notes = _load(args)
        analyse(ds, args.out, notes=notes)
    except (DatasetError, OSError) as error:
        print(f"Hata: {error}", file=sys.stderr)
        return 2
    print(f"Sonuçlar yazıldı: {args.out / PAGE}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
