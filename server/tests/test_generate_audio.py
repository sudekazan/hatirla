"""Ses üretim betiği."""

import wave
from pathlib import Path

import pytest

from tools.generate_audio import read_texts, write_placeholder

REPO = Path(__file__).resolve().parents[2]


def test_read_texts_rejects_duplicates(tmp_path):
    p = tmp_path / "t.txt"
    p.write_text("home_start\tbir\nhome_start\tiki\n", encoding="utf-8")
    with pytest.raises(ValueError):
        read_texts(p)


def test_read_texts_rejects_empty_text(tmp_path):
    p = tmp_path / "t.txt"
    p.write_text("home_start\t  \n", encoding="utf-8")
    with pytest.raises(ValueError):
        read_texts(p)


def test_read_texts_skips_comments_and_blank_lines(tmp_path):
    p = tmp_path / "t.txt"
    p.write_text("# açıklama\n\nq_sleep\tDün gece nasıl uyudunuz?\n", encoding="utf-8")
    assert read_texts(p) == {"q_sleep": "Dün gece nasıl uyudunuz?"}


def test_placeholder_is_valid_wav(tmp_path):
    out = tmp_path / "x.wav"
    write_placeholder(out)
    with wave.open(str(out)) as w:
        assert (w.getnchannels(), w.getframerate(), w.getsampwidth()) == (1, 22050, 2)
        assert w.getnframes() == int(22050 * 0.4)


def test_repo_texts_parse():
    texts = read_texts(REPO / "mobile/assets/audio/metinler.tr.txt")
    assert "home_start" in texts
    wavs = {p.stem for p in (REPO / "mobile/assets/audio").glob("*.wav")}
    # Alıştırma tonları konuşma değildir, metinleri yoktur (generate_tones.py).
    tones = {"tone_correct", "tone_wrong"}
    assert tones <= wavs
    assert wavs - tones == set(texts)
