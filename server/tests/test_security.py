from app.security import (
    CODE_ALPHABET,
    hash_password,
    hash_pin,
    hash_token,
    new_device_token,
    new_participant_code,
    new_pin,
    normalize_code,
    verify_password,
    verify_pin,
)


def test_code_alphabet_and_length():
    codes = {new_participant_code() for _ in range(300)}
    assert all(len(c) == 6 and set(c) <= set(CODE_ALPHABET) for c in codes)
    assert not set("".join(codes)) & set("01IO")


def test_normalize_code():
    assert normalize_code(" k7m4-qx ") == "K7M4QX"


def test_new_pin_is_four_digits():
    pins = {new_pin() for _ in range(200)}
    assert all(len(p) == 4 and p.isdigit() for p in pins)
    assert len(pins) > 1


def test_pin_roundtrip():
    h = hash_pin("4821")
    assert h.startswith("pbkdf2_sha256$100000$")
    assert verify_pin("4821", h) and not verify_pin("4822", h)
    assert hash_pin("4821") != h  # tuz her seferinde farklı


def test_verify_pin_rejects_malformed_hash():
    assert not verify_pin("4821", "x")
    assert not verify_pin("4821", "md5$1$abc$def")


def test_token_hash():
    t = new_device_token()
    assert len(t) >= 43 and hash_token(t) == hash_token(t) and len(hash_token(t)) == 64
    assert new_device_token() != t


def test_password_hash_is_argon2id():
    h = hash_password("uzun-bir-parola-123")
    assert h.startswith("$argon2id$") and verify_password(h, "uzun-bir-parola-123")
    assert not verify_password(h, "yanlis")


def test_verify_password_rejects_malformed_hash():
    assert not verify_password("x", "uzun-bir-parola-123")
