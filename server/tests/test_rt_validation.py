"""Yavaş çekim doğrulaması hesabı (tasarım belgesi Bölüm 16.4)."""

import pytest

from tools.rt_validation import main, read_csv, report


def rows(*items):
    return [
        {"trial": str(i), "app_rt_ms": a, "onset_frame": str(o), "touch_frame": str(t)}
        for i, (a, o, t) in enumerate(items, start=1)
    ]


def test_report_known_values():
    # 240 fps: 96 kare = 400 ms.
    r = report(rows(("400", 100, 196), ("410", 300, 396), ("390", 500, 596)), fps=240)
    assert r["n"] == 3
    assert r["mean_diff_ms"] == pytest.approx(0)
    assert r["sd_diff_ms"] == pytest.approx(10)
    assert r["min_diff_ms"] == pytest.approx(-10)
    assert r["max_diff_ms"] == pytest.approx(10)


def test_report_skips_timeouts():
    r = report(rows(("400", 100, 196), ("", 300, ""), ("412.5", 500, 596)), fps=240)
    assert r["n"] == 2
    assert r["mean_diff_ms"] == pytest.approx(6.25)


def test_report_needs_two_rows():
    with pytest.raises(ValueError):
        report(rows(("400", 100, 196)), fps=240)


def test_csv_and_command(tmp_path, capsys):
    p = tmp_path / "iphone.csv"
    p.write_text(
        "trial,app_rt_ms,onset_frame,touch_frame\n1,400,100,196\n\n2,410,300,396\n3,,500,\n",
        encoding="utf-8",
    )
    assert len(read_csv(p)) == 3
    assert main([str(p), "--fps", "240"]) == 0
    out = capsys.readouterr().out
    assert "n=2" in out
    assert "ortalama sapma: +5.0 ms" in out
