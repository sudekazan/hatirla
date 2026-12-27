"""Analiz komutu: sonuç sayfası, tablolar ve grafikler."""

import csv
import re
import struct
from dataclasses import replace
from datetime import UTC, datetime

import pytest

from analysis.cohort import cohort_dataset, make_cohort
from analysis.run import analyse, main, number, p_value
from app.services import export
from tests.factories import add_device, add_participant, add_user
from tests.report_helpers import STIMULI, add_demo, upload, visible_text

SECTIONS = (
    "Öğrenme (H1)", "Tepki süresi değişkenliği (H2)", "Grupları ayırt etme (H3)", "Güvenirlik (H4)",
    "MoCA ile ilişki", "Etki büyüklükleri", "Sınırlılıklar",
)  # fmt: skip
WARNING = "Bu analiz tanı amaçlı değildir."
LABEL = "Simüle veri"


def _zip(db, path, *, include_demo=True):
    file = path / "veri.zip"
    file.write_bytes(export.build_export(db, include_demo=include_demo, now=datetime(2027, 2, 20, tzinfo=UTC)))
    return file


def _page(out) -> tuple[str, str]:
    html = (out / "sonuclar.html").read_text(encoding="utf-8")
    text = visible_text(html)
    assert not re.search(r"\b(nan|none|inf)\b", text, re.I)
    assert "http://" not in html.replace("http://www.w3.org", "") and "https://" not in html
    assert WARNING in text
    for section in SECTIONS:
        assert section in text
    return html, text


def test_number_format():
    assert number(-0.1416, 2) == "−0,14" and number(3.0, 1) == "3,0" and number(None, 2) == "—"
    assert number(-0.001, 2) == "0,00" and number(float("nan"), 2) == "—"
    assert [p_value(p) for p in (0.0004, 0.0312, 1.0, None)] == ["< 0,001", "0,031", "1,000", "—"]


@pytest.fixture(scope="module")
def sim(tmp_path_factory):
    out = tmp_path_factory.mktemp("sim") / "sonuc"
    assert main(["sim", "--out", str(out), "--seed", "1"]) == 0
    return out


def test_sim_page(sim):
    html, text = _page(sim)
    assert LABEL in text and "varsayımdır" in text and "Hesaplanmadı" not in text
    assert "Oturum × grup etkileşimi: −0,14 doğru/oturum" in text
    assert html.count("<img ") == 4 == html.count('src="data:image/png;base64,')
    assert all(alt.strip() for alt in re.findall(r'<img [^>]*alt="([^"]*)"', html))
    assert "52 kişi" in text


def test_sim_files(sim):
    images = sorted(p.name for p in (sim / "grafikler").iterdir())
    assert images == ["ayirt-etme.png", "degiskenlik.png", "haftalar.png", "ogrenme.png"]
    for name in images:
        data = (sim / "grafikler" / name).read_bytes()
        width, _ = struct.unpack(">II", data[16:24])
        assert data.startswith(b"\x89PNG") and width >= 1600
    tables = {p.name: list(csv.reader(p.open(encoding="utf-8"))) for p in (sim / "tablolar").iterdir()}
    assert set(tables) == {
        "h1_ogrenme.csv", "h1_ortak_degiskenler.csv", "h2_degiskenlik.csv", "h3_ayirt_etme.csv",
        "h4_guvenirlik.csv", "h4_egim.csv", "moca.csv", "etki_buyuklukleri.csv", "kisiler.csv",
    }  # fmt: skip
    for name, rows in tables.items():
        assert len(rows) > 1, name
        assert not {"nan", "None", "inf"} & {c for row in rows for c in row}, name
    h1 = tables["h1_ogrenme.csv"]
    assert float(dict(zip(h1[0], h1[1], strict=True))["etkilesim"]) == pytest.approx(-0.1416, abs=1e-3)


def test_no_effect_option(tmp_path):
    out = tmp_path / "bos"
    assert main(["sim", "--out", str(out), "--seed", "3", "--per-group", "12", "--no-effect"]) == 0
    _, text = _page(out)
    assert "24 kişi" in text and "iki grup arasında fark konmadı" in text


def test_demo_zip_run(db, tmp_path, capsys):
    """Canlı paneldeki üç örnek katılımcı: analiz için az, ama komut çökmez."""
    user = add_user(db, role="admin", email="admin@example.org")
    for i in range(3):
        add_demo(db, user, i)
    out = tmp_path / "sonuc"
    assert main(["zip", str(_zip(db, tmp_path)), "--demo", "--out", str(out)]) == 0
    html, text = _page(out)
    assert text.count("Hesaplanmadı") == 6 and "en az 10 kişi" in text
    assert LABEL in text and "3 kişi" in text
    assert "varsayımdır" not in text  # bu cümle yalnızca kohort içindir
    assert "sonuclar.html" in capsys.readouterr().out


def test_real_zip_is_not_labelled(db, tmp_path):
    user = add_user(db, role="admin", email="admin@example.org")
    p = add_participant(db, user)
    upload(db, add_device(db, p), 1)
    out = tmp_path / "sonuc"
    assert main(["zip", str(_zip(db, tmp_path)), "--out", str(out)]) == 0
    _, text = _page(out)
    assert LABEL not in text and "simüle" not in text.lower()


def test_zip_without_people(db, tmp_path, capsys):
    add_demo(db, add_user(db, role="admin", email="admin@example.org"))
    out = tmp_path / "sonuc"
    assert main(["zip", str(_zip(db, tmp_path)), "--out", str(out)]) == 2
    assert "--demo" in capsys.readouterr().err and not out.exists()


def test_refuses_non_empty_folder(tmp_path, capsys):
    (tmp_path / "eski.txt").write_text("eski sonuç")
    assert main(["sim", "--out", str(tmp_path)]) == 2
    assert "boş değil" in capsys.readouterr().err
    assert [p.name for p in tmp_path.iterdir()] == ["eski.txt"] and (tmp_path / "eski.txt").read_text() == "eski sonuç"


def test_bad_zip_exit_code(tmp_path, capsys):
    bad = tmp_path / "bozuk.zip"
    bad.write_text("merhaba")
    assert main(["zip", str(bad), "--out", str(tmp_path / "sonuc")]) == 2
    err = capsys.readouterr().err
    assert "bozuk.zip" in err and "Traceback" not in err


def test_constant_measure_is_shown_as_unsolved(tmp_path):
    """Herkes hep 8/8 yaparsa sahte bir p değeri yerine model çözülemedi yazar."""
    ds = cohort_dataset(make_cohort(1, per_group=12), STIMULI)
    sessions = ds.sessions.assign(immediate_correct=8.0)
    analyse(replace(ds, sessions=sessions), tmp_path / "sonuc")
    _, text = _page(tmp_path / "sonuc")
    assert "Model çözülemedi: ölçüm hiç değişmiyor" in text
    row = list(csv.DictReader((tmp_path / "sonuc" / "tablolar" / "h1_ogrenme.csv").open(encoding="utf-8")))[0]
    assert row["etkilesim"] == row["etkilesim_p"] == row["grup_p"] == ""


def test_missing_people_and_reasons_are_on_the_page(tmp_path):
    """Eksik kişiler ve yapılamayan ek analizin nedeni sayfada görünür; asıl sonuç kaybolmaz."""
    ds = cohort_dataset(make_cohort(1, per_group=11), STIMULI)
    people = ds.participants.copy()
    people.loc[people.participant_code == "SIM003", "moca_total"] = float("nan")
    s = ds.sessions
    stopped = s.participant_code.isin(["SIM001", "SIM002"]) & (s.session_index > 1)
    ds = replace(ds, participants=people, sessions=s[~stopped])
    analyse(ds, tmp_path / "sonuc")
    _, text = _page(tmp_path / "sonuc")
    assert "Oturum × grup etkileşimi: " in text and "Veri yetersiz" in text and "sağlıklı: 9, HBB: 11" in text

    def rows(name):
        return list(csv.DictReader((tmp_path / "sonuc" / "tablolar" / name).open(encoding="utf-8")))

    assert rows("moca.csv")[0]["eksik_kisi"] == "1"
    assert {"eksik_kisi", "kisi"} <= rows("h4_guvenirlik.csv")[0].keys() & rows("h4_egim.csv")[0].keys()
    assert {"saglikli_kisi", "hbb_kisi"} <= rows("etki_buyuklukleri.csv")[0].keys()


def test_output_folder_is_ignored_by_git(sim):
    """Klasörde kişi düzeyinde veri vardır; adı ne olursa olsun herkese açık repoya girmez."""
    assert (sim / ".gitignore").read_text() == "*\n"
