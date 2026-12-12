"""Panel kullanıcıları: oluşturma ve giriş."""

from datetime import datetime, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import User
from app.models.choices import ROLES
from app.security import hash_password, verify_password
from app.text import is_clean_text

MAX_FAILED_LOGINS = 5
LOCK_MINUTES = 15
MIN_PASSWORD_LENGTH = 12

# Bilinmeyen e-postada da bir parola doğrulaması yapılır; böylece cevap süresi
# e-postanın kayıtlı olup olmadığını belli etmez.
_DUMMY_HASH = hash_password("hatirla-yok-boyle-bir-kullanici")


class AccountLocked(Exception):
    def __init__(self, until: datetime):
        super().__init__(f"Hesap {until.isoformat()} zamanına kadar kilitli")
        self.until = until


def normalize_email(email: str) -> str:
    return email.strip().lower()


def get_by_email(db: Session, email: str) -> User | None:
    email = normalize_email(email)
    if not is_clean_text(email):
        return None
    return db.scalar(select(User).where(User.email == email))


def create_user(db: Session, *, email: str, password: str, role: str) -> User:
    email = normalize_email(email)
    if "@" not in email:
        raise ValueError("Geçerli bir e-posta adresi girin.")
    if len(password) < MIN_PASSWORD_LENGTH:
        raise ValueError(f"Parola en az {MIN_PASSWORD_LENGTH} karakter olmalı.")
    if role not in ROLES:
        raise ValueError(f"Geçersiz rol: {role}")
    if get_by_email(db, email) is not None:
        raise ValueError(f"Bu e-posta zaten kayıtlı: {email}")
    user = User(email=email, password_hash=hash_password(password), role=role)
    db.add(user)
    db.commit()
    return user


def authenticate(db: Session, email: str, password: str, *, now: datetime) -> User | None:
    # Satır kilitlenir: aynı hesaba aynı anda gelen denemeler sırayla işlenir ve
    # hatalı deneme sayacı kaybolmaz.
    email = normalize_email(email)
    user = None
    if is_clean_text(email):
        user = db.scalar(
            select(User)
            .where(User.email == email)
            .with_for_update()
            .execution_options(populate_existing=True)
        )
    if user is None:
        verify_password(_DUMMY_HASH, password)
        return None
    if not user.is_active:
        return None
    if user.locked_until is not None and user.locked_until > now:
        raise AccountLocked(user.locked_until)

    if not verify_password(user.password_hash, password):
        user.failed_login_count += 1
        if user.failed_login_count >= MAX_FAILED_LOGINS:
            user.locked_until = now + timedelta(minutes=LOCK_MINUTES)
            user.failed_login_count = 0
        db.commit()
        return None

    user.failed_login_count = 0
    user.locked_until = None
    db.commit()
    return user
