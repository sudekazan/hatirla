"""Test fikstürleri. Testler gerçek bir PostgreSQL veritabanına karşı çalışır.

Veritabanı adresi HATIRLA_TEST_DATABASE_URL ortam değişkeninden alınır.
Bu veritabanındaki her şey test oturumunun başında silinir.
"""

import os
from pathlib import Path

import pytest
from alembic import command
from alembic.config import Config
from fastapi.testclient import TestClient
from sqlalchemy import text
from sqlalchemy.orm import sessionmaker

from app.config import Settings
from app.db import make_engine
from app.main import create_app
from app.models import Base

SERVER_DIR = Path(__file__).resolve().parent.parent
TEST_DATABASE_URL = os.environ.get(
    "HATIRLA_TEST_DATABASE_URL",
    "postgresql+psycopg://hatirla:hatirla@localhost:5432/hatirla_test",
)


def alembic_config(url: str) -> Config:
    cfg = Config(str(SERVER_DIR / "alembic.ini"))
    cfg.set_main_option("script_location", str(SERVER_DIR / "migrations"))
    cfg.set_main_option("sqlalchemy.url", url.replace("%", "%%"))
    return cfg


@pytest.fixture(scope="session")
def settings() -> Settings:
    return Settings(
        database_url=TEST_DATABASE_URL,
        secret_key="test-" + "x" * 40,
        min_app_version="1.0.0",
        enroll_rate_limit_per_minute=1000,
        login_rate_limit_per_minute=1000,
    )


@pytest.fixture(scope="session")
def engine(settings):
    eng = make_engine(settings.database_url)
    with eng.begin() as conn:
        conn.execute(text("DROP SCHEMA public CASCADE"))
        conn.execute(text("CREATE SCHEMA public"))
    command.upgrade(alembic_config(settings.database_url), "head")
    yield eng
    eng.dispose()


@pytest.fixture(autouse=True)
def _clean_tables(engine):
    yield
    tables = [t.name for t in Base.metadata.sorted_tables]
    if tables:
        with engine.begin() as conn:
            conn.execute(
                text(f"TRUNCATE {', '.join(tables)} RESTART IDENTITY CASCADE")
            )


@pytest.fixture
def db(engine):
    session = sessionmaker(bind=engine, expire_on_commit=False)()
    yield session
    session.close()


@pytest.fixture
def app(settings, engine):
    return create_app(settings)


@pytest.fixture
def client(app):
    with TestClient(
        app,
        base_url="https://testserver",
        follow_redirects=False,
        headers={"X-App-Version": "1.0.0"},
    ) as c:
        yield c
