from app.ratelimit import SlidingWindowLimiter


def test_sliding_window():
    t = [0.0]
    lim = SlidingWindowLimiter(2, 60, clock=lambda: t[0])
    assert lim.hit("a") and lim.hit("a") and not lim.hit("a")
    assert lim.hit("b")
    t[0] = 61.0
    assert lim.hit("a")


def test_denied_hits_do_not_extend_window():
    t = [0.0]
    lim = SlidingWindowLimiter(1, 60, clock=lambda: t[0])
    assert lim.hit("a")
    t[0] = 30.0
    assert not lim.hit("a")
    t[0] = 60.5
    assert lim.hit("a")
