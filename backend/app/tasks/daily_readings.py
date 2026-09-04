"""Celery tasks — daily reading batch job (NS-33).

Flow
----
1. ``dispatch_due_timezone_batches`` (Beat, hourly) — find timezones at ~4:00am
2. ``generate_timezone_batch`` — fan out / process users in that timezone
3. ``generate_user_daily_reading_task`` — one user, with retry + failure alerting
"""

from __future__ import annotations

import logging
from datetime import date, datetime
from typing import Any
from uuid import UUID
from zoneinfo import ZoneInfo

from app.celery_app import celery_app
from app.services.daily_batch import (
    BATCH_LOCAL_HOUR,
    DEFAULT_READING_CATEGORY,
    DEFAULT_USER_TIMEZONE,
    DailyBatchUser,
    MemoryDailyReadingRepository,
    alert_batch_failure,
    birth_input_from_user_fields,
    gender_from_chart_json,
    generate_user_daily_reading,
    local_reading_date,
    normalize_timezone,
    run_timezone_batch,
    timezones_due_for_batch,
)
from engine.bazi.chart import BirthInput

logger = logging.getLogger(__name__)

# Process-local memory repo for tests / when AUTH_PERSIST_DB is false.
_MEMORY_REPO = MemoryDailyReadingRepository()


def get_batch_repository():
    """Return SQL repo when DB persistence is on; else in-memory."""
    from app.config import get_settings

    if get_settings().auth_persist_db:
        from app.services.daily_batch_sql import SqlDailyReadingRepository

        return SqlDailyReadingRepository()
    return _MEMORY_REPO


def reset_memory_batch_repo() -> None:
    """Clear the in-memory repository (unit tests)."""
    _MEMORY_REPO.clear()


def _utcnow() -> datetime:
    return datetime.now(ZoneInfo("UTC"))


def load_batch_users_for_timezone(timezone: str) -> list[DailyBatchUser]:
    """Load users whose scheduling timezone matches ``timezone``.

    When Postgres is unavailable, returns an empty list (tasks are no-ops
    until users are injected via the memory path / tests).
    """
    from app.config import get_settings

    if not get_settings().auth_persist_db:
        return []

    from sqlalchemy import select

    from app.db import session_scope
    from app.models.chart import Chart
    from app.models.user import User

    tz = normalize_timezone(timezone)
    users: list[DailyBatchUser] = []
    with session_scope() as session:
        rows = session.scalars(
            select(User).where(User.birth_date.is_not(None))
        ).all()
        for user in rows:
            user_tz = normalize_timezone(user.timezone_at_birth)
            if user_tz != tz:
                continue
            if user.birth_date is None:
                continue
            chart = session.scalars(
                select(Chart)
                .where(Chart.user_id == user.id)
                .order_by(Chart.created_at.desc())
            ).first()
            gender = gender_from_chart_json(chart.chart_json if chart else None)
            if gender is None:
                logger.warning(
                    "Skip user %s — gender missing from chart_json (batch needs gender)",
                    user.id,
                )
                continue
            birth = birth_input_from_user_fields(
                birth_date=user.birth_date,
                birth_time=user.birth_time,
                gender=gender,
                latitude=user.birth_lat,
                longitude=user.birth_lng,
                timezone_name=user.timezone_at_birth or DEFAULT_USER_TIMEZONE,
            )
            users.append(
                DailyBatchUser(user_id=user.id, birth=birth, timezone=user_tz)
            )
    return users


def list_known_user_timezones() -> list[str]:
    """Distinct IANA timezones from users (fallback: Asia/Taipei)."""
    from app.config import get_settings

    if not get_settings().auth_persist_db:
        return [DEFAULT_USER_TIMEZONE]

    from sqlalchemy import select

    from app.db import session_scope
    from app.models.user import User

    zones: set[str] = set()
    with session_scope() as session:
        for tz in session.scalars(select(User.timezone_at_birth)).all():
            zones.add(normalize_timezone(tz))
    if not zones:
        zones.add(DEFAULT_USER_TIMEZONE)
    return sorted(zones)


@celery_app.task(
    name="app.tasks.daily_readings.dispatch_due_timezone_batches",
    bind=True,
)
def dispatch_due_timezone_batches(
    self,
    now_iso: str | None = None,
    hour: int = BATCH_LOCAL_HOUR,
) -> dict[str, Any]:
    """Hourly Beat entry: enqueue batches for timezones at ~4:00am local."""
    when = datetime.fromisoformat(now_iso) if now_iso else _utcnow()
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))

    due = timezones_due_for_batch(list_known_user_timezones(), when, hour=hour)
    enqueued: list[str] = []
    for tz in due:
        reading_date = local_reading_date(tz, when).isoformat()
        generate_timezone_batch.delay(tz, reading_date)
        enqueued.append(tz)
    logger.info(
        "dispatch_due_timezone_batches hour=%s due=%s",
        hour,
        enqueued,
    )
    return {"hour": hour, "due_timezones": enqueued, "now": when.isoformat()}


@celery_app.task(
    name="app.tasks.daily_readings.generate_timezone_batch",
    bind=True,
    max_retries=3,
    autoretry_for=(Exception,),
    retry_backoff=True,
    retry_jitter=True,
)
def generate_timezone_batch(
    self,
    timezone: str,
    reading_date: str | None = None,
    users_payload: list[dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """Generate daily readings for all users in one timezone cohort.

    ``users_payload`` lets tests inject users without a live database:
    ``[{"user_id": "...", "birth": {...BirthInput fields...}, "timezone": "..."}]``.
    """
    tz = normalize_timezone(timezone)
    when = _utcnow()
    target = (
        date.fromisoformat(reading_date)
        if reading_date
        else local_reading_date(tz, when)
    )

    if users_payload is not None:
        users = [_user_from_payload(item) for item in users_payload]
    else:
        users = load_batch_users_for_timezone(tz)

    repo = get_batch_repository()
    result = run_timezone_batch(users, target, timezone=tz, repo=repo)
    return {
        "timezone": result.timezone,
        "reading_date": result.reading_date.isoformat(),
        "processed": result.processed,
        "created": result.created,
        "skipped_existing": result.skipped_existing,
        "failed": result.failed,
        "errors": list(result.errors),
    }


@celery_app.task(
    name="app.tasks.daily_readings.generate_user_daily_reading_task",
    bind=True,
    max_retries=3,
    autoretry_for=(Exception,),
    retry_backoff=True,
    retry_jitter=True,
)
def generate_user_daily_reading_task(
    self,
    user_payload: dict[str, Any],
    reading_date: str,
) -> dict[str, Any]:
    """Generate one user's daily reading with retry + failure alerting."""
    user = _user_from_payload(user_payload)
    target = date.fromisoformat(reading_date)
    repo = get_batch_repository()
    try:
        row = generate_user_daily_reading(user, target, repo=repo)
    except Exception as exc:
        alert_batch_failure(
            user_id=str(user.user_id),
            reading_date=reading_date,
            error=str(exc),
        )
        raise
    return {
        "user_id": str(row.user_id),
        "reading_date": row.reading_date.isoformat(),
        "reading_category": row.reading_category,
        "created_new": row.created_new,
        "reading_text": row.reading_text,
        "transit_data": row.transit_data,
    }


def _user_from_payload(item: dict[str, Any]) -> DailyBatchUser:
    """Deserialize a test/API payload into :class:`DailyBatchUser`."""
    birth_raw = item["birth"]
    birth = BirthInput(
        calendar=birth_raw.get("calendar", "solar"),
        year=int(birth_raw["year"]),
        month=int(birth_raw["month"]),
        day=int(birth_raw["day"]),
        hour=int(birth_raw.get("hour", 12)),
        minute=int(birth_raw.get("minute", 0)),
        gender=birth_raw["gender"],
        latitude=float(birth_raw.get("latitude", 25.0330)),
        longitude=float(birth_raw.get("longitude", 121.5654)),
        timezone_name=birth_raw.get("timezone_name", DEFAULT_USER_TIMEZONE),
        is_leap=bool(birth_raw.get("is_leap", False)),
        zi_policy=birth_raw.get("zi_policy", "unified"),
    )
    return DailyBatchUser(
        user_id=UUID(str(item["user_id"])),
        birth=birth,
        timezone=normalize_timezone(item.get("timezone") or birth.timezone_name),
    )


# Re-export for tests inspecting schedule constants
__all__ = [
    "dispatch_due_timezone_batches",
    "generate_timezone_batch",
    "generate_user_daily_reading_task",
    "get_batch_repository",
    "reset_memory_batch_repo",
    "load_batch_users_for_timezone",
    "list_known_user_timezones",
    "BATCH_LOCAL_HOUR",
]
