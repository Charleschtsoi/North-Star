"""Celery tasks — ethical cadence APNs dispatch (NS-34 / NS-61 / NS-87).

Flow
----
1. ``dispatch_due_timezone_pushes`` (Beat, hourly) — find timezones due for
   morning (per-user ritual clock, default ~08:00) or evening wind-down (~20:00)
2. ``send_timezone_morning_pushes`` — deliver personalized copy for that cohort
"""

from __future__ import annotations

import logging
from datetime import datetime
from typing import Any
from zoneinfo import ZoneInfo

from app.api.push import get_push_device_repo
from app.celery_app import celery_app
from app.services.push_cadence import EVENING_HOUR, MORNING_HOUR, PushSlot
from app.services.push_dispatch import (
    PUSH_LOCAL_HOUR,
    MemoryReadingLookup,
    dispatch_timezone_pushes,
    is_push_hour,
    normalize_timezone,
    timezones_due_for_slot,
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
    """Hourly Beat entry: enqueue push cohorts due for morning or evening slots.

    ``hour`` is retained for NS-34 callers; when left at the morning default the
    task also checks the evening wind-down hour.
    """
    when = datetime.fromisoformat(now_iso) if now_iso else _utcnow()
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))

    devices = get_push_device_repo()
    zones = devices.list_timezones()
    enqueued: list[dict[str, str]] = []

    slots: list[PushSlot]
    if hour == MORNING_HOUR:
        slots = ["morning", "evening"]
    elif hour == EVENING_HOUR:
        slots = ["evening"]
    else:
        # Custom hour → treat as morning-style single-hour filter (tests).
        due = [tz for tz in zones if is_push_hour(tz, when, hour=hour)]
        for tz in due:
            send_timezone_morning_pushes.delay(tz, when.isoformat(), slot="morning")
            enqueued.append({"timezone": tz, "slot": "morning"})
        return {
            "hour": hour,
            "due_timezones": sorted({item["timezone"] for item in enqueued}),
            "due": enqueued,
            "now": when.isoformat(),
        }

    for slot in slots:
        if slot == "morning":
            # NS-87 — per-user morning_send_hour; consider every known TZ each
            # hour and let may_send_slot filter by the stored ritual clock.
            due_zones = sorted({normalize_timezone(z) for z in zones})
        else:
            due_zones = timezones_due_for_slot(zones, when, slot=slot)
        for tz in due_zones:
            send_timezone_morning_pushes.delay(tz, when.isoformat(), slot=slot)
            enqueued.append({"timezone": tz, "slot": slot})

    due_timezones = sorted({item["timezone"] for item in enqueued})
    logger.info("dispatch_due_timezone_pushes due=%s", enqueued)
    return {
        "hour": hour,
        "due_timezones": due_timezones,
        "due": enqueued,
        "now": when.isoformat(),
    }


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
    slot: PushSlot = "morning",
) -> dict[str, Any]:
    """Deliver cadence pushes for one timezone after daily readings are ready."""
    when = datetime.fromisoformat(now_iso) if now_iso else _utcnow()
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))

    result = dispatch_timezone_pushes(
        timezone=timezone,
        when=when,
        devices=get_push_device_repo(),
        readings=get_reading_lookup(),
        slot=slot,
    )
    return {
        "timezone": result.timezone,
        "reading_date": result.reading_date.isoformat(),
        "attempted": result.attempted,
        "sent": result.sent,
        "skipped": result.skipped,
        "failed": result.failed,
        "slot": result.slot,
        "errors": list(result.errors),
    }


__all__ = [
    "dispatch_due_timezone_pushes",
    "send_timezone_morning_pushes",
    "get_reading_lookup",
    "reset_reading_lookup",
    "PUSH_LOCAL_HOUR",
]
