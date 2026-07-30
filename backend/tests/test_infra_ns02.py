"""NS-02 acceptance tests — staging infra as code + observability hooks."""

from __future__ import annotations

import json
import os
import re
from pathlib import Path

import pytest
import yaml
from fastapi.testclient import TestClient

REPO_ROOT = Path(__file__).resolve().parents[2]
INFRA = REPO_ROOT / "infra"
TF_STAGING = INFRA / "terraform" / "staging"
TF_MODULES = INFRA / "terraform" / "modules"


def _read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def _all_tf_files() -> list[Path]:
    return sorted((INFRA / "terraform").rglob("*.tf"))


# --- AC: PostgreSQL 16 + Redis 7 available in staging ---


def test_docker_compose_postgres16_and_redis7() -> None:
    compose = yaml.safe_load(_read(INFRA / "docker-compose.yml"))
    services = compose["services"]
    assert services["postgres"]["image"].startswith("postgres:16")
    assert services["redis"]["image"].startswith("redis:7")


def test_terraform_rds_engine_postgres_16() -> None:
    text = _read(TF_MODULES / "rds_postgres" / "main.tf")
    assert 'engine                     = "postgres"' in text
    assert 'engine_version             = "16"' in text


def test_terraform_redis_engine_7() -> None:
    text = _read(TF_MODULES / "elasticache_redis" / "main.tf")
    assert 'engine                     = "redis"' in text
    assert 'engine_version             = "7.1"' in text or 'engine_version             = "7"' in text


def test_staging_region_ap_southeast_1() -> None:
    text = _read(TF_STAGING / "variables.tf")
    assert 'default     = "ap-southeast-1"' in text


# --- AC: FastAPI deployable to ECS Fargate ---


def test_dockerfile_exists_for_fastapi() -> None:
    dockerfile = REPO_ROOT / "backend" / "Dockerfile"
    assert dockerfile.exists()
    text = _read(dockerfile)
    assert "python:3.12" in text
    assert "uvicorn" in text
    assert "app.main:app" in text
    assert "EXPOSE 8000" in text


def test_ecs_fargate_task_definition() -> None:
    text = _read(TF_MODULES / "ecs_api" / "main.tf")
    assert '"FARGATE"' in text or "FARGATE" in text
    assert "aws_ecs_service" in text
    assert "aws_ecs_task_definition" in text
    assert "/health" in text


def test_staging_wires_ecs_module() -> None:
    text = _read(TF_STAGING / "main.tf")
    assert 'source                = "../modules/ecs_api"' in text or 'source                 = "../modules/ecs_api"' in text or "../modules/ecs_api" in text


# --- AC: S3 + CloudFront for share assets ---


def test_s3_cloudfront_module() -> None:
    text = _read(TF_MODULES / "s3_cdn" / "main.tf")
    assert "aws_s3_bucket" in text
    assert "aws_cloudfront_distribution" in text
    assert "share-assets" in text or "share_assets" in text or "share" in text.lower()


# --- AC: Secrets managed (no secrets in repo) ---


SECRETISH = re.compile(
    r"(?i)(password\s*=\s*\"[^\"]{8,}\"|jwt[_-]?secret\s*=\s*\"[a-zA-Z0-9]{16,}\""
    r"|dsn\s*=\s*\"https://[a-f0-9]+@"
    r"|AKIA[0-9A-Z]{16}"
    r"|-----BEGIN (RSA |OPENSSH )?PRIVATE KEY-----)"
)


def test_no_hardcoded_secrets_in_infra() -> None:
    offenders: list[str] = []
    for path in _all_tf_files():
        text = _read(path)
        if SECRETISH.search(text):
            offenders.append(str(path.relative_to(REPO_ROOT)))
    # Placeholder sentry string is allowed
    compose = _read(INFRA / "docker-compose.yml")
    assert "beichen_dev_only" in compose  # local-only compose password is fine
    assert offenders == []


def test_staging_env_example_uses_secret_refs() -> None:
    text = _read(REPO_ROOT / "config" / "env.staging.example")
    assert "${DB_PASSWORD}" in text or "DB_PASSWORD" in text
    assert "${JWT_SECRET}" in text
    assert "${SENTRY_DSN}" in text
    assert "Secrets Manager" in text or "secrets" in text.lower()
    # Must not contain a literal high-entropy secret assignment
    assert not re.search(r"^JWT_SECRET=[A-Za-z0-9+/]{20,}$", text, re.M)


def test_secrets_module_uses_secrets_manager() -> None:
    text = _read(TF_MODULES / "secrets" / "main.tf")
    assert "aws_secretsmanager_secret" in text
    assert "random_password" in text


def test_gitignore_excludes_local_env_files() -> None:
    text = _read(REPO_ROOT / ".gitignore")
    assert "config/env.staging" in text
    assert ".env" in text


# --- AC: Basic Datadog/CloudWatch + Sentry hooks ---


def test_monitoring_module_cloudwatch() -> None:
    text = _read(TF_MODULES / "monitoring" / "main.tf")
    assert "aws_cloudwatch_log_group" in text
    assert "datadog" in text.lower()


def test_observability_module_api() -> None:
    from app.observability import (
        configure_logging,
        datadog_enabled,
        init_sentry,
        observability_status,
    )

    configure_logging("INFO")
    assert init_sentry() is False  # no DSN in test env
    assert datadog_enabled() is False
    status = observability_status()
    assert "cloudwatch_log_group" in status
    assert status["sentry"]["configured"] is False


def test_observability_detects_sentry_and_datadog(monkeypatch: pytest.MonkeyPatch) -> None:
    from app import observability as obs

    monkeypatch.setenv("SENTRY_DSN", "https://abc123@o0.ingest.sentry.io/1")
    monkeypatch.setenv("DD_AGENT_HOST", "127.0.0.1")
    monkeypatch.setenv("DD_SERVICE", "beichen-api")
    monkeypatch.setenv("DD_ENV", "staging")
    monkeypatch.setenv("CLOUDWATCH_LOG_GROUP", "/beichen/beichen-staging/api")

    # sentry_sdk may or may not be installed; init should not crash either way
    try:
        obs.init_sentry()
    except Exception as exc:  # pragma: no cover
        pytest.fail(f"init_sentry raised unexpectedly: {exc}")

    assert obs.datadog_enabled() is True
    status = obs.observability_status()
    assert status["datadog"]["enabled"] is True
    assert status["sentry"]["configured"] is True
    assert status["cloudwatch_log_group"] == "/beichen/beichen-staging/api"


def test_json_log_formatter_includes_service() -> None:
    import logging

    from app.observability import JsonLogFormatter

    record = logging.LogRecord(
        name="test",
        level=logging.INFO,
        pathname=__file__,
        lineno=1,
        msg="hello",
        args=(),
        exc_info=None,
    )
    payload = json.loads(JsonLogFormatter().format(record))
    assert payload["message"] == "hello"
    assert payload["level"] == "INFO"
    assert "service" in payload


def test_app_boots_with_observability(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("APP_ENV", "dev")
    from app.config import reset_settings_cache
    from app.main import create_app

    reset_settings_cache()
    client = TestClient(create_app())
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_required_infra_files_exist() -> None:
    required = [
        INFRA / "docker-compose.yml",
        TF_STAGING / "main.tf",
        TF_STAGING / "variables.tf",
        TF_STAGING / "outputs.tf",
        TF_STAGING / "versions.tf",
        TF_MODULES / "rds_postgres" / "main.tf",
        TF_MODULES / "elasticache_redis" / "main.tf",
        TF_MODULES / "ecs_api" / "main.tf",
        TF_MODULES / "s3_cdn" / "main.tf",
        TF_MODULES / "secrets" / "main.tf",
        TF_MODULES / "monitoring" / "main.tf",
        REPO_ROOT / "backend" / "Dockerfile",
        REPO_ROOT / "backend" / "app" / "observability.py",
    ]
    missing = [str(p.relative_to(REPO_ROOT)) for p in required if not p.exists()]
    assert missing == []
