"""Shared environment configuration for dev / staging / prod."""

from __future__ import annotations

import os
from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

REPO_ROOT = Path(__file__).resolve().parents[2]
CONFIG_DIR = REPO_ROOT / "config"


def _env_files(app_env: str) -> tuple[str, ...]:
    """Load example defaults, then optional local overrides (gitignored)."""
    files: list[str] = []
    example = CONFIG_DIR / f"env.{app_env}.example"
    local = CONFIG_DIR / f"env.{app_env}"
    dotenv = REPO_ROOT / ".env"
    if example.exists():
        files.append(str(example))
    if local.exists():
        files.append(str(local))
    if dotenv.exists():
        files.append(str(dotenv))
    return tuple(files)


class Settings(BaseSettings):
    app_env: Literal["dev", "staging", "prod"] = "dev"
    app_name: str = "NorthStar"
    debug: bool = True
    api_host: str = "0.0.0.0"
    api_port: int = 8000
    api_base_url: str = "http://127.0.0.1:8000"
    cors_origins: str = "http://localhost:3000"

    database_url: str = "postgresql+asyncpg://beichen:beichen@localhost:5432/beichen_dev"
    redis_url: str = "redis://localhost:6379/0"

    jwt_secret: str = "dev-only-change-me"
    jwt_algorithm: str = "HS256"
    jwt_expire_minutes: int = 60 * 24 * 7

    # Sign in with Apple (NS-04). ``mock`` accepts ``mock.<sub>[.<email>]`` tokens.
    apple_auth_mode: Literal["mock", "live"] = "mock"
    apple_client_id: str = "app.beichen.ios"
    auth_persist_db: bool = False
    firebase_project_id: str = ""

    # APNs (NS-34). Empty key_id → log-only client.
    apns_key_id: str = ""
    apns_team_id: str = ""
    apns_bundle_id: str = "app.beichen.ios"
    apns_key_path: str = ""
    apns_use_sandbox: bool = True

    # Share cards → S3 / CloudFront (NS-46). Empty bucket → local share-assets dir.
    share_s3_bucket: str = ""
    share_s3_region: str = "ap-southeast-1"
    share_cdn_base_url: str = ""
    share_local_dir: str = ""

    model_config = SettingsConfigDict(
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    @field_validator("app_env", mode="before")
    @classmethod
    def normalize_env(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip().lower()
        return value

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]

    @property
    def is_prod(self) -> bool:
        return self.app_env == "prod"


@lru_cache
def get_settings() -> Settings:
    app_env = os.getenv("APP_ENV", "dev").strip().lower()
    env_files = _env_files(app_env)

    class ResolvedSettings(Settings):
        model_config = SettingsConfigDict(
            env_file=env_files or None,
            env_file_encoding="utf-8",
            case_sensitive=False,
            extra="ignore",
        )

    return ResolvedSettings()  # type: ignore[call-arg]


def reset_settings_cache() -> None:
    get_settings.cache_clear()
