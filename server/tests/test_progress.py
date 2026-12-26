from datetime import UTC, date, datetime, timedelta

from app.services.progress import SessionFact, compute_progress, panel_today

D = date(2027, 3, 1)


def facts(*items):
    """(sıra, gün farkı, tamamlandı) üçlülerinden SessionFact listesi; gün farkı D'den."""
    return [SessionFact(index=i, local_date=D + timedelta(days=d), completed=c) for i, d, c in items]


def test_no_sessions():
    p = compute_progress([], status="enrolled", session1_date=None, today=D)
    assert p.done == 0
    assert p.compliance_pct is None
    assert p.last_session is None
    assert p.missing is False


def test_done_counts_daily_sessions_including_partial():
    s = facts((0, 0, True), (1, 1, True), (2, 2, False))
    p = compute_progress(s, status="active", session1_date=D + timedelta(days=1), today=D + timedelta(days=2))
    assert p.done == 2


def test_compliance_counts_completed_over_expected():
    s = facts((1, 0, True), (2, 1, True), (3, 2, False), (4, 3, True))
    p = compute_progress(s, status="active", session1_date=D, today=D + timedelta(days=3))
    assert p.compliance_pct == 75


def test_compliance_capped_at_14_and_100():
    today = D + timedelta(days=30)
    full = facts(*[(i, i - 1, True) for i in range(1, 15)])
    assert compute_progress(full, status="completed", session1_date=D, today=today).compliance_pct == 100
    half = facts(*[(i, i - 1, True) for i in range(1, 8)])
    assert compute_progress(half, status="active", session1_date=D, today=today).compliance_pct == 50


def test_compliance_rounds():
    s = facts((1, 0, True), (2, 1, True))
    p = compute_progress(s, status="active", session1_date=D, today=D + timedelta(days=2))
    assert p.compliance_pct == 67


def test_compliance_never_above_100():
    # Saat dilimi farkıyla bir oturum "bugün"den ileri tarihli olabilir.
    s = facts((1, 0, True), (2, 1, True))
    p = compute_progress(s, status="active", session1_date=D, today=D)
    assert p.compliance_pct == 100


def test_missing_after_two_empty_days():
    s = facts((1, 0, True))
    assert compute_progress(s, status="active", session1_date=D, today=D + timedelta(days=2)).missing is False
    p = compute_progress(s, status="active", session1_date=D, today=D + timedelta(days=3))
    assert p.missing is True
    assert p.last_session == D


def test_missing_only_for_enrolled_or_active():
    s = facts((1, 0, True))
    for status in ("completed", "withdrawn", "expired"):
        assert compute_progress(s, status=status, session1_date=D, today=D + timedelta(days=5)).missing is False
    only_setup = facts((0, 0, True))
    p = compute_progress(only_setup, status="enrolled", session1_date=None, today=D + timedelta(days=3))
    assert p.missing is True


def test_panel_today_uses_istanbul_date():
    assert panel_today(datetime(2027, 3, 1, 22, 30, tzinfo=UTC)) == date(2027, 3, 2)
    assert panel_today(datetime(2027, 3, 1, 21, 0, tzinfo=UTC)) == date(2027, 3, 2)
    assert panel_today(datetime(2027, 3, 1, 20, 59, tzinfo=UTC)) == date(2027, 3, 1)
