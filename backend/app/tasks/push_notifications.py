"""Celery tasks — morning APNs push dispatch after daily readings (NS-34).

Flow
----
1. ``dispatch_due_timezone_pushes`` (Beat, hourly) — find timezones at ~08:00
2. ``send_timezone_morning_pushes`` — deliver personalized copy for that cohort
"""

from __future__ import annotations

import logging
from datetime import datetime
from typing import Any
from zoneinfo import ZoneInfo

from app.api.push import get_push_device_repo
from app.celery_app import celery_app
from app.services.push_dispatch import (
    PUSH_LOCAL_HOUR,
    MemoryReadingLookup,
    dispatch_timezone_pushes,
    timezones_due_for_push,
)

logger = logging.getLogger(__name__)

_MEMORY_READINGS = MemoryReadingLookup()


def get_reading_lookup() -> MemoryReadingLookup:
    return _MEMORY_READINGS


def reset_reading_lookup() -> None:
    _MEMORY_READINGS.rows.clear()


def _utcnow() -> datetime:
    return datetime.now(ZoneInfo("UTC"))


@celery_app.task(name="app.tasks.push_notifications.dispatch_due_timezone_pushes")
def dispatch_due_timezone_pushes(
    now_iso: str | None = None,
    hour: int = PUSH_LOCAL_HOUR,
) -> dict[str, Any]:
    """Hourly Beat entry: enqueue push cohorts whose local hour is ~08:00."""
    when = datetime.fromisoformat(now_iso) if now_iso else _utcnow()
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))

    devices = get_push_device_repo()
    due = timezones_due_for_push(devices.list_timezones(), when, hour=hour)
    enqueued: list[str] = []
    for tz in due:
        send_timezone_morning_pushes.delay(tz, when.isoformat())
        enqueued.append(tz)
    logger.info("dispatch_due_timezone_pushes hour=%s due=%s", hour, enqueued)
    return {"hour": hour, "due_timezones": enqueued, "now": when.isoformat()}


@celery_app.task(
    name="app.tasks.push_notifications.send_timezone_morning_pushes",
    bind=True,
    max_retries=3,
    autoretry_for=(Exception,),
    retry_backoff=True,
    retry_jitter=True,
)
def send_timezone_morning_pushes(
    self,
    timezone: str,
    now_iso: str | None = None,
) -> dict[str, Any]:
    """Deliver morning pushes for one timezone after daily readings are ready."""
    when = datetime.fromisoformat(now_iso) if now_iso else _utcnow()
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))

    result = dispatch_timezone_pushes(
        timezone=timezone,
        when=when,
        devices=get_push_device_repo(),
        readings=get_reading_lookup(),
    )
    return {
        "timezone": result.timezone,
        "reading_date": result.reading_date.isoformat(),
        "attempted": result.attempted,
        "sent": result.sent,
        "skipped": result.skipped,
        "failed": result.failed,
        "errors": list(result.errors),
    }


__all__ = [
    "dispatch_due_timezone_pushes",
    "send_timezone_morning_pushes",
    "get_reading_lookup",
    "reset_reading_lookup",
    "PUSH_LOCAL_HOUR",
]
