"""Celery application for NorthStar background jobs (NS-33).

Broker / result backend: Redis (``Settings.redis_url``).
Beat schedule: hourly tick that dispatches timezone cohorts at ~4:00am local.
"""

from __future__ import annotations

import os

from celery import Celery
from celery.schedules import crontab

from app.config import get_settings


def _broker_url() -> str:
    return os.getenv("CELERY_BROKER_URL") or get_settings().redis_url


def create_celery_app() -> Celery:
    """Build the shared Celery app (worker + beat import this)."""
    app = Celery(
        "northstar",
        broker=_broker_url(),
        backend=_broker_url(),
        include=["app.tasks.daily_readings", "app.tasks.push_notifications"],
    )
    app.conf.update(
        timezone="UTC",
        enable_utc=True,
        task_acks_late=True,
        task_reject_on_worker_lost=True,
        worker_prefetch_multiplier=1,
        task_default_retry_delay=60,
        task_serializer="json",
        accept_content=["json"],
        result_serializer="json",
        # Hourly: pick timezones whose local clock just entered the 4am hour.
        beat_schedule={
            "dispatch-daily-reading-batches": {
                "task": "app.tasks.daily_readings.dispatch_due_timezone_batches",
                "schedule": crontab(minute=0),  # every hour at :00 UTC
            },
            "dispatch-morning-pushes": {
                "task": "app.tasks.push_notifications.dispatch_due_timezone_pushes",
                "schedule": crontab(minute=0),  # every hour — filters to ~08:00 local
            },
        },
    )
    return app


celery_app = create_celery_app()
