"""Observability hooks for CloudWatch structured logs, Datadog tags, and Sentry.

NS-02: Basic Datadog/CloudWatch + Sentry hooks. Secrets (e.g. SENTRY_DSN) must
come from the environment / Secrets Manager — never hard-coded.
"""

from __future__ import annotations

import json
import logging
import os
import sys
from typing import Any


class JsonLogFormatter(logging.Formatter):
    """Emit one JSON object per log line for CloudWatch Logs Insights / Datadog."""

    def format(self, record: logging.LogRecord) -> str:
        payload: dict[str, Any] = {
            "level": record.levelname,
            "logger": record.name,
            "message": record.getMessage(),
            "service": os.getenv("DD_SERVICE", os.getenv("APP_NAME", "NorthStar")),
            "env": os.getenv("DD_ENV", os.getenv("APP_ENV", "dev")),
        }
        if record.exc_info:
            payload["exc_info"] = self.formatException(record.exc_info)
        cloudwatch_group = os.getenv("CLOUDWATCH_LOG_GROUP")
        if cloudwatch_group:
            payload["awslogs_group"] = cloudwatch_group
        return json.dumps(payload, ensure_ascii=False)


def configure_logging(level: str | int = "INFO") -> None:
    """Configure root logger for JSON (staging/prod) or plain text (dev)."""
    root = logging.getLogger()
    root.handlers.clear()
    handler = logging.StreamHandler(sys.stdout)
    app_env = os.getenv("APP_ENV", "dev").lower()
    if app_env in {"staging", "prod"}:
        handler.setFormatter(JsonLogFormatter())
    else:
        handler.setFormatter(logging.Formatter("%(levelname)s %(name)s %(message)s"))
    root.addHandler(handler)
    root.setLevel(level if isinstance(level, int) else getattr(logging, str(level).upper(), logging.INFO))


def init_sentry() -> bool:
    """Initialize Sentry if ``SENTRY_DSN`` is set and looks like a real DSN.

    Returns True when Sentry was initialized. Placeholder / empty values are ignored
    so local and fresh-staging boots stay quiet.
    """
    dsn = (os.getenv("SENTRY_DSN") or "").strip()
    if not dsn or dsn.startswith("REPLACE_ME") or "://" not in dsn:
        return False

    try:
        import sentry_sdk
        from sentry_sdk.integrations.fastapi import FastApiIntegration
        from sentry_sdk.integrations.logging import LoggingIntegration
    except ImportError:
        logging.getLogger(__name__).warning("sentry-sdk not installed; skipping Sentry init")
        return False

    integrations: list[Any] = [
        FastApiIntegration(),
        LoggingIntegration(level=logging.INFO, event_level=logging.ERROR),
    ]
    # Celery worker failures surface as Sentry events (NS-33 alerting).
    try:
        from sentry_sdk.integrations.celery import CeleryIntegration

        integrations.append(CeleryIntegration())
    except ImportError:
        pass

    sentry_sdk.init(
        dsn=dsn,
        environment=os.getenv("APP_ENV", "dev"),
        traces_sample_rate=float(os.getenv("SENTRY_TRACES_SAMPLE_RATE", "0.1")),
        integrations=integrations,
        send_default_pii=False,
    )
    return True


def datadog_enabled() -> bool:
    """Return True when Datadog agent / tracer env vars are present."""
    return bool(os.getenv("DD_AGENT_HOST") or os.getenv("DD_TRACE_AGENT_URL") or os.getenv("DD_API_KEY"))


def observability_status() -> dict[str, Any]:
    """Snapshot of observability wiring for health/ready diagnostics."""
    dsn = (os.getenv("SENTRY_DSN") or "").strip()
    return {
        "cloudwatch_log_group": os.getenv("CLOUDWATCH_LOG_GROUP"),
        "datadog": {
            "enabled": datadog_enabled(),
            "service": os.getenv("DD_SERVICE"),
            "env": os.getenv("DD_ENV"),
        },
        "sentry": {
            "configured": bool(dsn) and "://" in dsn and not dsn.startswith("REPLACE_ME"),
            "dsn_present": bool(dsn),
        },
    }
