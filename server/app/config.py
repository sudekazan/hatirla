"""Uygulama ayarları. Değerler HATIRLA_ önekli ortam değişkenlerinden okunur."""

from functools import lru_cache

from pydantic import SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

from app.versions import parse_version

MIN_SECRET_KEY_LENGTH = 32


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="HATIRLA_")

    database_url: str
    secret_key: SecretStr
    min_app_version: str = "0.0.0"
    enroll_rate_limit_per_minute: int = 10
    login_rate_limit_per_minute: int = 10
    session_max_age_seconds: int = 28800
    # Swagger sayfası (/api/docs) üçüncü taraf CDN'den betik yükler; yalnızca
    # geliştirme ortamında açılır. /api/openapi.json her zaman açıktır.
    api_docs: bool = False

    @field_validator("secret_key")
    @classmethod
    def _secret_key_long_enough(cls, v: SecretStr) -> SecretStr:
        if len(v.get_secret_value()) < MIN_SECRET_KEY_LENGTH:
            raise ValueError(
                f"secret_key en az {MIN_SECRET_KEY_LENGTH} karakter olmalı"
            )
        return v

    @field_validator("min_app_version")
    @classmethod
    def _min_app_version_parses(cls, v: str) -> str:
        parse_version(v)  # okunamazsa ValueError → uygulama hiç açılmaz
        return v


@lru_cache
def get_settings() -> Settings:
    return Settings()
