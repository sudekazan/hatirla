"""Komut satırı: python -m app.cli <komut> ...

Sunucuda: docker compose exec app python -m app.cli create-admin --email ...
"""

import argparse
import getpass
import sys
from datetime import UTC, datetime

from sqlalchemy.orm import Session, sessionmaker

from app.config import get_settings
from app.db import make_engine
from app.models import User
from app.models.choices import GROUPS, ROLES, SEXES
from app.services.demo import create_demo, delete_demo
from app.services.participants import create_participant, get_by_code, revoke_active_device
from app.services.progress import panel_today
from app.services.users import create_user, get_by_email


class CliError(Exception):
    """Kullanıcıya gösterilecek hata; çıkış kodu 2."""


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="python -m app.cli", description="Hatırla yönetim komutları")
    sub = parser.add_subparsers(dest="command", required=True, metavar="komut")

    p = sub.add_parser("create-admin", help="İlk yöneticiyi oluşturur")
    p.add_argument("--email", required=True)
    p.add_argument("--password-stdin", action="store_true", help="Parolayı standart girdiden oku")

    p = sub.add_parser("create-user", help="Panel kullanıcısı oluşturur")
    p.add_argument("--email", required=True)
    p.add_argument("--role", required=True, choices=ROLES)
    p.add_argument("--password-stdin", action="store_true", help="Parolayı standart girdiden oku")

    p = sub.add_parser("create-participant", help="Katılımcı oluşturur; kodu ve PIN'i yazar")
    p.add_argument("--created-by", required=True, help="Oluşturan kullanıcının e-postası")
    p.add_argument("--age", required=True, type=int)
    p.add_argument("--sex", required=True, choices=SEXES)
    p.add_argument("--education-years", required=True, type=int)
    p.add_argument("--group", default="bilinmiyor", choices=GROUPS)
    p.add_argument("--moca", type=int, default=None, help="MoCA toplam puanı")

    p = sub.add_parser("revoke-device", help="Katılımcının etkin cihazını iptal eder")
    p.add_argument("--code", required=True, help="Katılımcı kodu")

    p = sub.add_parser("create-demo", help="Raporu göstermek için 3 simüle örnek katılımcı oluşturur")
    p.add_argument("--created-by", required=True, help="Örneklerin ait olacağı kullanıcının e-postası")

    sub.add_parser("delete-demo", help="Bütün örnek katılımcıları siler; gerçek katılımcılara dokunmaz")
    return parser


def _read_password(from_stdin: bool) -> str:
    if from_stdin:
        return sys.stdin.readline().rstrip("\r\n")
    first = getpass.getpass("Parola: ")
    second = getpass.getpass("Parola (tekrar): ")
    if first != second:
        raise CliError("Parolalar eşleşmiyor.")
    return first


def _creator(db: Session, email: str) -> User:
    user = get_by_email(db, email)
    if user is None:
        raise CliError(f"Kullanıcı bulunamadı: {email}")
    return user


def _run(args: argparse.Namespace, db: Session) -> int:
    if args.command in ("create-admin", "create-user"):
        role = "admin" if args.command == "create-admin" else args.role
        password = _read_password(args.password_stdin)
        user = create_user(db, email=args.email, password=password, role=role)
        if args.command == "create-admin":
            print(f"Yönetici oluşturuldu: {user.email}")
        else:
            print(f"Kullanıcı oluşturuldu: {user.email} ({user.role})")
        return 0

    if args.command == "create-participant":
        creator = _creator(db, args.created_by)
        participant, pin = create_participant(
            db,
            created_by=creator,
            age=args.age,
            sex=args.sex,
            education_years=args.education_years,
            group=args.group,
            moca_total=args.moca,
        )
        print(f"Kod: {participant.code}")
        print(f"PIN: {pin}")
        return 0

    if args.command == "revoke-device":
        participant = get_by_code(db, args.code)
        if participant is None:
            raise CliError(f"Katılımcı bulunamadı: {args.code}")
        if revoke_active_device(db, participant, now=datetime.now(UTC)) is None:
            print("Etkin cihaz yok.")
            return 1
        print("Cihaz iptal edildi.")
        return 0

    if args.command == "create-demo":
        created = create_demo(db, created_by=_creator(db, args.created_by), today=panel_today())
        for participant, profile_name in created:
            print(f"{participant.code}  {profile_name}")
        print("Örnek (simüle) katılımcılar oluşturuldu.")
        return 0

    if args.command == "delete-demo":
        print(f"{delete_demo(db)} örnek katılımcı silindi.")
        return 0

    raise CliError(f"Bilinmeyen komut: {args.command}")


def main(argv: list[str] | None = None) -> int:
    args = _build_parser().parse_args(argv)
    engine = make_engine(get_settings().database_url)
    db = sessionmaker(bind=engine, expire_on_commit=False)()
    try:
        return _run(args, db)
    except (CliError, ValueError) as exc:
        db.rollback()
        print(f"Hata: {exc}", file=sys.stderr)
        return 2
    finally:
        db.close()
        engine.dispose()


if __name__ == "__main__":
    sys.exit(main())
