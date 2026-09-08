"""Daily reading batch job — core logic (NS-33).

Precomputes each active user's daily fortune (~4:00am local) so morning
pushes (NS-34) can read ``transit_data`` + ``reading_text`` from Redis /
``daily_readings`` without cold-path engine work.

Tech Spec §4.4 Daily Batch Job; Product Spec §5.1 Push.
"""

from __future__ import annotations

import logging
from dataclasses import dataclass
from datetime import date, datetime, time
from decimal import Decimal
from typing import Any, Protocol
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from engine.bazi.chart import BirthInput, CalendarKind, Gender
from engine.daily.transit import (
    DailyTransitError,
    compute_daily_transit,
    serialize_daily_transit,
)

logger = logging.getLogger(__name__)

# ~4:00am local — Celery Beat runs hourly and dispatches when local hour matches.
BATCH_LOCAL_HOUR = 4
DEFAULT_USER_TIMEZONE = "Asia/Taipei"
DEFAULT_READING_CATEGORY = "general"
DEFAULT_LATITUDE = 25.0330  # Taipei fallback when birth coords missing
DEFAULT_LONGITUDE = 121.5654


@dataclass(frozen=True, slots=True)
class DailyBatchUser:
    """Minimal user profile needed to cast a daily reading."""

    user_id: UUID
    birth: BirthInput
    timezone: str  # IANA zone used for ~4am scheduling


@dataclass(frozen=True, slots=True)
class PersistedDailyReading:
    """One ``daily_readings`` row (or in-memory stand-in)."""

    id: UUID
    user_id: UUID
    reading_date: date
    transit_data: dict[str, Any]
    reading_text: str
    reading_category: str
    created_new: bool


class DailyReadingRepository(Protocol):
    """Persistence for daily readings — SQL or in-memory for tests."""

    def get(
        self,
        user_id: UUID,
        reading_date: date,
        *,
        category: str = DEFAULT_READING_CATEGORY,
    ) -> PersistedDailyReading | None: ...

    def insert(
        self,
        *,
        user_id: UUID,
        reading_date: date,
        transit_data: dict[str, Any],
        reading_text: str,
        category: str = DEFAULT_READING_CATEGORY,
    ) -> PersistedDailyReading: ...


class MemoryDailyReadingRepository:
    """Thread-safe in-memory store used by unit tests / local without Postgres."""

    def __init__(self) -> None:
        self._rows: dict[tuple[UUID, date, str], PersistedDailyReading] = {}

    def get(
        self,
        user_id: UUID,
        reading_date: date,
        *,
        category: str = DEFAULT_READING_CATEGORY,
    ) -> PersistedDailyReading | None:
        return self._rows.get((user_id, reading_date, category))

    def insert(
        self,
        *,
        user_id: UUID,
        reading_date: date,
        transit_data: dict[str, Any],
        reading_text: str,
        category: str = DEFAULT_READING_CATEGORY,
    ) -> PersistedDailyReading:
        key = (user_id, reading_date, category)
        existing = self._rows.get(key)
        if existing is not None:
            # Idempotent: return the existing row without overwrite.
            return PersistedDailyReading(
                id=existing.id,
                user_id=existing.user_id,
                reading_date=existing.reading_date,
                transit_data=existing.transit_data,
                reading_text=existing.reading_text,
                reading_category=existing.reading_category,
                created_new=False,
            )
        row = PersistedDailyReading(
            id=uuid4(),
            user_id=user_id,
            reading_date=reading_date,
            transit_data=transit_data,
            reading_text=reading_text,
            reading_category=category,
            created_new=True,
        )
        self._rows[key] = row
        return row

    def clear(self) -> None:
        self._rows.clear()

    @property
    def count(self) -> int:
        return len(self._rows)


@dataclass(frozen=True, slots=True)
class BatchResult:
    """Summary of a timezone (or single-user) batch run."""

    timezone: str
    reading_date: date
    processed: int
    created: int
    skipped_existing: int
    failed: int
    errors: tuple[str, ...] = ()


def normalize_timezone(tz_name: str | None) -> str:
    """Return a valid IANA timezone, falling back to Asia/Taipei."""
    candidate = (tz_name or "").strip() or DEFAULT_USER_TIMEZONE
    try:
        ZoneInfo(candidate)
        return candidate
    except ZoneInfoNotFoundError:
        logger.warning("Unknown timezone %r; using %s", tz_name, DEFAULT_USER_TIMEZONE)
        return DEFAULT_USER_TIMEZONE


def local_hour(tz_name: str, when: datetime) -> int:
    """Wall-clock hour in ``tz_name`` for the given aware/naive UTC ``when``."""
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))
    return when.astimezone(ZoneInfo(normalize_timezone(tz_name))).hour


def is_batch_hour(tz_name: str, when: datetime, *, hour: int = BATCH_LOCAL_HOUR) -> bool:
    """True when local time in ``tz_name`` is within the batch hour window."""
    return local_hour(tz_name, when) == hour


def local_reading_date(tz_name: str, when: datetime) -> date:
    """Calendar date for the reading in the user's timezone."""
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))
    return when.astimezone(ZoneInfo(normalize_timezone(tz_name))).date()


def timezones_due_for_batch(
    timezones: list[str] | set[str],
    when: datetime,
    *,
    hour: int = BATCH_LOCAL_HOUR,
) -> list[str]:
    """Filter known user timezones whose local clock is ~``hour``:00."""
    due: list[str] = []
    seen: set[str] = set()
    for raw in timezones:
        tz = normalize_timezone(raw)
        if tz in seen:
            continue
        seen.add(tz)
        if is_batch_hour(tz, when, hour=hour):
            due.append(tz)
    return sorted(due)


def birth_input_from_user_fields(
    *,
    birth_date: date,
    birth_time: time | None,
    gender: str,
    latitude: float | Decimal | None,
    longitude: float | Decimal | None,
    timezone_name: str | None,
    calendar: str = "solar",
) -> BirthInput:
    """Build a :class:`BirthInput` from persisted user / chart fields."""
    clock = birth_time or time(12, 0)
    lat = float(latitude) if latitude is not None else DEFAULT_LATITUDE
    lng = float(longitude) if longitude is not None else DEFAULT_LONGITUDE
    return BirthInput(
        calendar=CalendarKind(calendar),
        year=birth_date.year,
        month=birth_date.month,
        day=birth_date.day,
        hour=clock.hour,
        minute=clock.minute,
        gender=Gender(gender.lower()),
        latitude=lat,
        longitude=lng,
        timezone_name=normalize_timezone(timezone_name),
    )


def gender_from_chart_json(chart_json: dict[str, Any] | None) -> str | None:
    """Extract ``male``/``female`` from a stored dual-chart payload."""
    if not chart_json:
        return None
    bazi = chart_json.get("bazi") or {}
    gender = bazi.get("gender")
    if isinstance(gender, str) and gender.lower() in {"male", "female"}:
        return gender.lower()
    gender_zh = bazi.get("gender_zh")
    if gender_zh == "男":
        return "male"
    if gender_zh == "女":
        return "female"
    return None


def _transit_rag_cues(transit_data: dict[str, Any]) -> tuple[str | None, str | None, str | None]:
    """Extract 紫微 star/palace + 八字 十神 cues for RAG retrieval (NS-39)."""
    ziwei = transit_data.get("ziwei") if isinstance(transit_data.get("ziwei"), dict) else {}
    bazi = transit_data.get("bazi") if isinstance(transit_data.get("bazi"), dict) else {}
    star = None
    palace = None
    if isinstance(ziwei, dict):
        star = ziwei.get("focus_star") or ziwei.get("star") or ziwei.get("major_star")
        palace = ziwei.get("focus_palace") or ziwei.get("palace") or ziwei.get("ming_palace")
        # Common nested shapes from daily transit serializer.
        overlay = ziwei.get("overlay") if isinstance(ziwei.get("overlay"), dict) else {}
        star = star or overlay.get("star")
        palace = palace or overlay.get("palace")
    shishen = None
    if isinstance(bazi, dict):
        shishen = bazi.get("day_master_shishen") or bazi.get("shishen") or bazi.get("ten_god")
        day = bazi.get("day") if isinstance(bazi.get("day"), dict) else {}
        shishen = shishen or day.get("shishen") or day.get("ten_god")
    return (
        str(star) if star else None,
        str(palace) if palace else None,
        str(shishen) if shishen else None,
    )


def ground_daily_reading_text(
    one_liner: str,
    transit_data: dict[str, Any],
    *,
    locale: str = "zh-TW",
) -> tuple[str, str]:
    """Ground daily copy with RAG fragments; return (reading_text, prompt).

    Retrieval is injected into the daily Jinja prompt (Tech Spec §4.4).
    """
    from app.ai.prompts import render_daily_prompt
    from app.ai.rag.retrieve import format_rag_context, retrieve_for_daily
    from app.ai.safety import sanitize_interpretation

    star, palace, shishen = _transit_rag_cues(transit_data)
    # Prefer explicit cues; fall back to common daily themes so RAG always fires.
    hits = retrieve_for_daily(
        ziwei_star=star or "太陽",
        ziwei_palace=palace or "遷移",
        shishen=shishen or "正官",
    )
    rag_context = format_rag_context(hits, locale=locale)
    prompt = render_daily_prompt(
        one_liner=one_liner,
        ziwei_star=star,
        ziwei_palace=palace,
        shishen=shishen,
        locale=locale,
        rag_context=rag_context,
    )
    # Deterministic grounded line: seed + top fragment (LLM polish = NS-40).
    top = hits[0].chunk if hits else None
    if top:
        fragment = top.text_en if locale.lower().startswith("en") and top.text_en else top.text_zh
        grounded = f"{one_liner} {fragment}".strip()
    else:
        grounded = one_liner
    grounded = sanitize_interpretation(grounded, locale=locale)
    return grounded, prompt


def build_reading_payload(
    user: DailyBatchUser,
    reading_date: date,
    *,
    sihua_school: str = "zhongzhou",
) -> tuple[dict[str, Any], str]:
    """Generate ``transit_data`` + ``reading_text`` for one user/date.

    ``reading_text`` starts from the transit engine one-liner, then is grounded
    with RAG knowledge fragments (NS-39) before cache/persist.
    """
    result = compute_daily_transit(
        user.birth, reading_date, sihua_school=sihua_school
    )
    transit_data = serialize_daily_transit(result)
    reading_text, _prompt = ground_daily_reading_text(result.one_liner, transit_data)
    return transit_data, reading_text


def generate_user_daily_reading(
    user: DailyBatchUser,
    reading_date: date,
    *,
    repo: DailyReadingRepository,
    cache_set: Any | None = None,
    cache_get: Any | None = None,
    category: str = DEFAULT_READING_CATEGORY,
    sihua_school: str = "zhongzhou",
) -> PersistedDailyReading:
    """Idempotently compute, persist, and cache one daily reading.

    Parameters
    ----------
    cache_set / cache_get:
        Optional callables mirroring :func:`set_cached_daily_reading` /
        :func:`get_cached_daily_reading`. Defaults to the module helpers.
    """
    from app.daily_reading_cache import (
        get_cached_daily_reading,
        set_cached_daily_reading,
    )

    _cache_get = cache_get or get_cached_daily_reading
    _cache_set = cache_set or set_cached_daily_reading

    existing = repo.get(user.user_id, reading_date, category=category)
    if existing is not None:
        # Ensure Redis stays warm even on re-runs (idempotent path).
        _cache_set(
            user.user_id,
            reading_date,
            {
                "user_id": str(user.user_id),
                "reading_date": reading_date.isoformat(),
                "reading_category": category,
                "transit_data": existing.transit_data,
                "reading_text": existing.reading_text,
            },
            category=category,
        )
        return PersistedDailyReading(
            id=existing.id,
            user_id=existing.user_id,
            reading_date=existing.reading_date,
            transit_data=existing.transit_data,
            reading_text=existing.reading_text,
            reading_category=existing.reading_category,
            created_new=False,
        )

    # Soft cache hit (e.g. worker retry after DB write succeeded elsewhere).
    cached = _cache_get(user.user_id, reading_date, category=category)
    if cached and isinstance(cached.get("transit_data"), dict):
        transit_data = cached["transit_data"]
        reading_text = str(cached.get("reading_text") or "")
    else:
        transit_data, reading_text = build_reading_payload(
            user, reading_date, sihua_school=sihua_school
        )

    row = repo.insert(
        user_id=user.user_id,
        reading_date=reading_date,
        transit_data=transit_data,
        reading_text=reading_text,
        category=category,
    )
    _cache_set(
        user.user_id,
        reading_date,
        {
            "user_id": str(user.user_id),
            "reading_date": reading_date.isoformat(),
            "reading_category": category,
            "transit_data": row.transit_data,
            "reading_text": row.reading_text,
        },
        category=category,
    )
    return row


def run_timezone_batch(
    users: list[DailyBatchUser],
    reading_date: date,
    *,
    timezone: str,
    repo: DailyReadingRepository,
) -> BatchResult:
    """Generate readings for every user in a timezone cohort."""
    created = 0
    skipped = 0
    failed = 0
    errors: list[str] = []

    for user in users:
        try:
            row = generate_user_daily_reading(user, reading_date, repo=repo)
            if row.created_new:
                created += 1
            else:
                skipped += 1
        except (DailyTransitError, ValueError, TypeError) as exc:
            failed += 1
            msg = f"{user.user_id}: {exc}"
            errors.append(msg)
            logger.exception("Daily reading failed for user %s", user.user_id)
            alert_batch_failure(
                user_id=str(user.user_id),
                reading_date=reading_date.isoformat(),
                error=str(exc),
            )

    return BatchResult(
        timezone=timezone,
        reading_date=reading_date,
        processed=len(users),
        created=created,
        skipped_existing=skipped,
        failed=failed,
        errors=tuple(errors),
    )


def alert_batch_failure(
    *,
    user_id: str,
    reading_date: str,
    error: str,
) -> None:
    """Emit structured failure alert (Sentry when configured + ERROR log)."""
    logger.error(
        "daily_batch_failure user_id=%s reading_date=%s error=%s",
        user_id,
        reading_date,
        error,
    )
    try:
        import sentry_sdk

        sentry_sdk.set_tag("job", "daily_reading_batch")
        sentry_sdk.set_tag("user_id", user_id)
        sentry_sdk.set_extra("reading_date", reading_date)
        sentry_sdk.capture_message(
            f"Daily reading batch failure: {error}",
            level="error",
        )
    except Exception:  # noqa: BLE001 — alerting must never break the worker
        logger.debug("Sentry alert skipped", exc_info=True)
