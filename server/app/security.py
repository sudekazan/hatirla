"""Katılımcı kodu, araştırmacı PIN'i, cihaz anahtarı ve parola özetleri."""

import base64
import hashlib
import hmac
import secrets

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError

# 0/O ve 1/I birbirine karıştığı için alfabede yoktur.
CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
CODE_LENGTH = 6

PIN_ALGORITHM = "pbkdf2_sha256"
PIN_ITERATIONS = 100_000
PIN_SALT_BYTES = 16

_password_hasher = PasswordHasher()  # argon2id


def new_participant_code() -> str:
    return "".join(secrets.choice(CODE_ALPHABET) for _ in range(CODE_LENGTH))


def normalize_code(raw: str) -> str:
    """Boşlukları ve tireleri siler, ASCII küçük harfleri büyütür."""
    kept = (ch for ch in raw if not ch.isspace() and ch != "-")
    return "".join(ch.upper() if "a" <= ch <= "z" else ch for ch in kept)


def new_pin() -> str:
    return f"{secrets.randbelow(10_000):04d}"


def _b64(data: bytes) -> str:
    return base64.b64encode(data).decode("ascii")


def _pbkdf2(pin: str, salt: bytes, iterations: int) -> bytes:
    return hashlib.pbkdf2_hmac("sha256", pin.encode("utf-8"), salt, iterations)


def hash_pin(pin: str) -> str:
    """Biçim: pbkdf2_sha256$<tur>$<tuz_b64>$<özet_b64>. Cihaz da aynı biçimi doğrular."""
    salt = secrets.token_bytes(PIN_SALT_BYTES)
    digest = _pbkdf2(pin, salt, PIN_ITERATIONS)
    return f"{PIN_ALGORITHM}${PIN_ITERATIONS}${_b64(salt)}${_b64(digest)}"


def verify_pin(pin: str, encoded: str) -> bool:
    try:
        algorithm, iterations, salt_b64, digest_b64 = encoded.split("$")
        if algorithm != PIN_ALGORITHM:
            return False
        salt = base64.b64decode(salt_b64, validate=True)
        expected = base64.b64decode(digest_b64, validate=True)
        actual = _pbkdf2(pin, salt, int(iterations))
    except ValueError:
        return False
    return hmac.compare_digest(actual, expected)


def new_device_token() -> str:
    return secrets.token_urlsafe(32)


def hash_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def hash_password(pw: str) -> str:
    return _password_hasher.hash(pw)


def verify_password(stored: str, pw: str) -> bool:
    try:
        return _password_hasher.verify(stored, pw)
    except (VerificationError, InvalidHashError):
        return False
