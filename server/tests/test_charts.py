import base64
import math
import re
from concurrent.futures import ThreadPoolExecutor

from app.panel.charts import Series, line_chart

A = Series("Anlık", [(1, 3.0), (2, None), (3, 5.0), (5, 6.0)])
B = Series("Gecikmeli", [(2, 1.0), (3, 2.0)], errors=[0.5, None])


def _chart(*series, **kw):
    return line_chart(series or (A, B), y_label="Doğru sayısı", y_range=(0, 8), x_max=15, alt="açıklama", **kw)


def _svg(chart) -> str:
    prefix = "data:image/svg+xml;base64,"
    assert chart.src.startswith(prefix)
    return base64.b64decode(chart.src[len(prefix) :]).decode()


def test_svg_has_no_external_reference():
    svg = _svg(_chart())
    assert svg.startswith("<svg")
    links = re.findall(r'(?:href|src)="([^"]*)"|url\(([^)]*)\)', svg)
    assert links and all((a or b).startswith("#") for a, b in links)
    assert "<script" not in svg
    assert "<text" not in svg  # yazılar yola çevrili; yazı tipine bağlı değil


def test_gap_breaks_line():
    whole = Series("Anlık", [(1, 3.0), (2, 4.0), (3, 5.0)])
    broken = Series("Anlık", [(1, 3.0), (2, None), (3, 5.0)])
    skipped = Series("Anlık", [(1, 3.0), (3, 5.0)])
    assert _svg(_chart(whole)) != _svg(_chart(broken))
    # Hiç yapılmamış oturum da boş ölçüm gibi çizilir: çizgi üstünden atlamaz.
    assert _svg(_chart(broken)) == _svg(_chart(skipped))


def test_empty_series_does_not_fail():
    assert "nan" not in _svg(_chart(Series("Anlık", []), Series("Gecikmeli", [(1, None)]))).lower()


def test_same_data_same_svg():
    assert _chart() == _chart()


def test_charts_in_parallel():
    expected = _chart()
    with ThreadPoolExecutor(8) as pool:
        assert all(c == expected for c in pool.map(lambda _: _chart(), range(24)))


def test_auto_range_covers_error_bars():
    s = Series("Oklu dikkat", [(1, 600.0)], errors=[250.0])
    chart = line_chart((s,), y_label="ms", y_range=None, x_max=14, alt="x")
    assert math.isclose(chart.y_max, 900.0)
