from __future__ import annotations

import os

from app.config import get_settings, reset_settings_cache


def test_settings_load_dev_example(monkeypatch) -> None:
    monkeypatch.setenv("APP_ENV", "dev")
    reset_settings_cache()
    settings = get_settings()
    assert settings.app_env == "dev"
    assert settings.app_name == "NorthStar"
    assert settings.api_port == 8000
    assert "127.0.0.1" in settings.api_base_url


def test_cors_origin_list_splits(monkeypatch) -> None:
    monkeypatch.setenv("APP_ENV", "dev")
    monkeypatch.setenv("CORS_ORIGINS", "https://a.example, https://b.example")
    reset_settings_cache()
    settings = get_settings()
    assert settings.cors_origin_list == ["https://a.example", "https://b.example"]
    # Avoid leaking into other tests
    monkeypatch.delenv("CORS_ORIGINS", raising=False)
    reset_settings_cache()
    _ = os.environ
