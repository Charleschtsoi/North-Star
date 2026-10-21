"""NS-79 — Deploy chart API to Fly.io (sin, scale-to-zero) acceptance tests.

Tier 1: optional dual-chart sync without always-on Postgres/Redis.
Live ``fly deploy`` requires owner ``fly auth login`` (see backend/FLY.md).
"""

from __future__ import annotations

import os
import re
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.chart_cache import MemoryChartCache, _try_redis, reset_chart_cache, set_chart_cache_for_tests
from app.config import reset_settings_cache
from app.db import ping_db, reset_db_caches
from app.main import create_app

REPO_ROOT = Path(__file__).resolve().parents[2]
BACKEND = REPO_ROOT / "backend"
IOS_CONFIG = REPO_ROOT / "ios" / "Config"

_SAMPLE = {
    "calendar": "solar",
    "year": 1992,
    "month": 7,
    "day": 18,
    "hour": 14,
    "minute": 5,
    "gender": "male",
    "latitude": 22.3193,
    "longitude": 114.1694,
    "timezone_name": "Asia/Hong_Kong",
    "is_leap": False,
    "sihua_school": "zhongzhou",
}


def _read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


# --- AC: backend/fly.toml + Dockerfile deployable ---


def test_fly_toml_exists_with_sin_scale_to_zero() -> None:
    """AC: fly.toml targets Singapore + scale-to-zero shared VM."""
    text = _read(BACKEND / "fly.toml")
    assert 'app = "northstar-api"' in text
    assert 'primary_region = "sin"' in text
    assert 'dockerfile = "Dockerfile"' in text
    assert "min_machines_running = 0" in text
    assert 'auto_stop_machines = "stop"' in text
    assert 'auto_start_machines = true' in text
    assert 'path = "/health"' in text
    assert 'memory = "512mb"' in text
    assert "shared-cpu" in text


def test_dockerfile_deployable_for_fly() -> None:
    """AC: Dockerfile builds FastAPI + engine for Fly remote builder."""
    text = _read(BACKEND / "Dockerfile")
    assert "python:3.12" in text
    assert "COPY app ./app" in text
    assert "COPY engine ./engine" in text
    assert "uvicorn" in text
    assert "app.main:app" in text
    assert "EXPOSE 8000" in text
    assert "/health" in text


def test_fly_toml_tier1_disables_persist_and_redis() -> None:
    """AC: No always-on Postgres/Redis on Fly for Tier 1."""
    text = _read(BACKEND / "fly.toml")
    assert 'AUTH_PERSIST_DB = "false"' in text
    assert 'REDIS_URL = ""' in text
    # No Fly Postgres / Redis services attached in this config.
    assert "[[services]]" not in text or "postgres" not in text.lower()
    assert "fly_postgres" not in text.lower()
    assert "upstash" not in text.lower()
    assert "redis.fly" not in text.lower()


# --- AC: Docs + deploy script ---


def test_fly_docs_and_deploy_script() -> None:
    """AC: Docs: backend/FLY.md, deploy script."""
    fly_md = _read(BACKEND / "FLY.md")
    assert "fly deploy" in fly_md
    assert "northstar-api" in fly_md
    assert "sin" in fly_md or "Singapore" in fly_md
    assert "/charts/generate" in fly_md
    assert "min_machines_running" in fly_md or "scale-to-zero" in fly_md.lower()
    assert "Postgres" in fly_md

    script = BACKEND / "scripts" / "fly_deploy.sh"
    assert script.exists()
    assert os.access(script, os.X_OK) or script.read_text(encoding="utf-8").startswith("#!/")
    script_text = _read(script)
    assert "fly deploy" in script_text or "deploy --app" in script_text
    assert "northstar-api" in script_text
    assert "/health" in script_text


def test_env_fly_example_tier1() -> None:
    text = _read(REPO_ROOT / "config" / "env.fly.example")
    assert "northstar-api.fly.dev" in text
    assert "AUTH_PERSIST_DB=false" in text
    assert re.search(r"^REDIS_URL=\s*$", text, re.M)


# --- AC: fly deploy / GET /health contract (local stand-in for *.fly.dev) ---


def test_health_200_under_fly_prod_env(monkeypatch: pytest.MonkeyPatch) -> None:
    """AC: GET /health 200 — same path Fly http_service.checks use."""
    monkeypatch.setenv("APP_ENV", "prod")
    monkeypatch.setenv("AUTH_PERSIST_DB", "false")
    monkeypatch.setenv("REDIS_URL", "")
    monkeypatch.setenv("DEBUG", "false")
    reset_settings_cache()
    reset_db_caches()
    reset_chart_cache()

    client = TestClient(create_app())
    response = client.get("/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert body["service"] == "NorthStar"
    assert body["env"] == "prod"


def test_deploy_script_targets_fly_dev_health() -> None:
    """AC: deploy script probes https://{app}.fly.dev/health after deploy."""
    script = _read(BACKEND / "scripts" / "fly_deploy.sh")
    assert "fly.dev/health" in script
    assert "--config fly.toml" in script or "fly.toml" in script


# --- AC: POST /charts/generate works without Postgres ---


def test_charts_generate_without_postgres_or_redis(monkeypatch: pytest.MonkeyPatch) -> None:
    """AC: POST /charts/generate works without Postgres (Tier 1)."""
    monkeypatch.setenv("APP_ENV", "prod")
    monkeypatch.setenv("AUTH_PERSIST_DB", "false")
    monkeypatch.setenv("REDIS_URL", "")
    reset_settings_cache()
    reset_db_caches()
    reset_chart_cache()
    set_chart_cache_for_tests(None)  # force lazy init → memory via empty REDIS_URL

    assert ping_db()["persist"] is False
    assert _try_redis("") is None
    assert _try_redis("memory") is None

    client = TestClient(create_app())
    response = client.post("/charts/generate", json=_SAMPLE)
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["schema"] == "dual_chart"
    assert "bazi" in body and "ziwei" in body
    assert body["identity"]["summary"]
    assert response.headers.get("X-Cache") in {"HIT", "MISS"}


def test_charts_generate_second_hit_uses_memory_cache(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("APP_ENV", "prod")
    monkeypatch.setenv("AUTH_PERSIST_DB", "false")
    monkeypatch.setenv("REDIS_URL", "")
    reset_settings_cache()
    reset_db_caches()
    reset_chart_cache()
    set_chart_cache_for_tests(MemoryChartCache())

    client = TestClient(create_app())
    cold = client.post("/charts/generate", json=_SAMPLE)
    warm = client.post("/charts/generate", json=_SAMPLE)
    assert cold.status_code == 200 and warm.status_code == 200
    assert cold.headers.get("X-Cache") == "MISS"
    assert warm.headers.get("X-Cache") == "HIT"


# --- AC: iOS Release/Staging can point at Fly URL ---


def test_ios_release_and_staging_point_at_fly() -> None:
    """AC: iOS Release/Staging can point at Fly URL (or api.beichen.app after certs)."""
    release = _read(IOS_CONFIG / "Release.xcconfig")
    staging = _read(IOS_CONFIG / "Staging.xcconfig")
    fly_host = "northstar-api.fly.dev"
    assert fly_host in release or "api.northstar.app" in release or "api.beichen.app" in release
    assert fly_host in staging or "api.northstar.app" in staging or "api.beichen.app" in staging
    assert "API_BASE_URL" in release and "API_BASE_URL" in staging
    # Prefer Fly hostname until custom certs land (documented in FLY.md).
    assert fly_host in release
    assert fly_host in staging


def test_fly_md_documents_ios_base_url() -> None:
    text = _read(BACKEND / "FLY.md")
    assert "Release.xcconfig" in text or "API_BASE_URL" in text
    assert "northstar-api.fly.dev" in text
