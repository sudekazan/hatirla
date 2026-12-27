"""Analiz paketinin simülasyonla sınanması (T4)."""

import pytest

from analysis.verify import StudyResult, main, passed, summarise


def _study(p=0.5, cv=0.5, fatigue=-0.1, converged=True):
    return StudyResult(converged, p if converged else None, cv, fatigue if converged else None)


def test_summarise():
    effect = [_study(0.01, 0.01)] * 7 + [_study(0.2, 0.01), _study(0.05, 0.3), _study(converged=False, cv=None)]
    null = [_study(0.04, 0.6)] + [_study(0.5, 0.02)] + [_study()] * 8
    s = summarise(effect, null)
    assert (s.studies, s.power, s.false_positive, s.not_converged) == (10, 0.7, 0.1, 1)
    assert (s.cv_power, s.cv_false_positive) == (0.8, 0.1)
    assert s.fatigue_mean == pytest.approx(-0.1)
    # Wilson aralığı, 7/10 ve 1/10
    assert s.power_ci == (pytest.approx(0.397, abs=1e-3), pytest.approx(0.892, abs=1e-3))
    assert s.false_positive_ci == (pytest.approx(0.018, abs=1e-3), pytest.approx(0.404, abs=1e-3))


@pytest.mark.parametrize(
    ("found", "false", "expected"),
    [(800, 50, True), (799, 50, False), (900, 35, True), (900, 65, True), (900, 34, False), (900, 66, False)],
)
def test_passed_limits(found, false, expected):
    effect = [_study(0.01)] * found + [_study(0.9)] * (1000 - found)
    null = [_study(0.01)] * false + [_study(0.9)] * (1000 - false)
    assert passed(summarise(effect, null)) is expected


def test_verify_command(tmp_path, capsys):
    out = tmp_path / "sonuc.md"
    assert main(["--studies", "4", "--jobs", "2", "--out", str(out)]) == 0
    text = out.read_text(encoding="utf-8")
    assert "Simüle veri" in text and "Güç" in text and "Yanlış pozitif" in text and "4 + 4" in text
    assert "düzeltmesiz" in text  # sonuç sayfasındaki H2'den farklı olarak Holm uygulanmaz
    assert "Ölçüt tutmadı" in text  # dört çalışmada oran 0,25'in katıdır; %3,5–%6,5 aralığına giremez
    assert "4 + 4" in capsys.readouterr().out


def test_verify_refuses_to_overwrite(tmp_path, capsys):
    out = tmp_path / "sonuc.md"
    out.write_text("eski")
    assert main(["--studies", "1", "--out", str(out)]) == 2
    assert out.read_text() == "eski" and "zaten var" in capsys.readouterr().err
