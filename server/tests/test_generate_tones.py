"""Alıştırma tonlarının üretimi."""

import wave

from tools.generate_tones import SAMPLE_RATE, main, tone_samples


def _ms(samples: list[int]) -> float:
    return len(samples) * 1000 / SAMPLE_RATE


def test_tones_have_expected_length():
    assert abs(_ms(tone_samples("correct")) - 240) <= 1
    assert abs(_ms(tone_samples("wrong")) - 300) <= 1


def test_tones_fade_in_and_out():
    for kind in ("correct", "wrong"):
        s = tone_samples(kind)
        fade = int(SAMPLE_RATE * 0.010)
        assert s[0] == 0 and s[-1] == 0
        middle = max(abs(x) for x in s[fade:-fade])
        assert max(abs(x) for x in s[: fade // 2]) < middle
        assert max(abs(x) for x in s[-fade // 2 :]) < middle


def test_cli_writes_both_files(tmp_path):
    assert main(["--out", str(tmp_path)]) == 0
    for name, ms in (("tone_correct", 240), ("tone_wrong", 300)):
        with wave.open(str(tmp_path / f"{name}.wav"), "rb") as w:
            assert w.getnchannels() == 1
            assert w.getsampwidth() == 2
            assert w.getframerate() == 44100
            assert abs(w.getnframes() * 1000 / 44100 - ms) <= 1
