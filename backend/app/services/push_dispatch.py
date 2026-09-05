"""Daily morning push dispatch — ~08:00 local after NS-33 readings (NS-34)."""

from __future__ import annotations

import logging
from dataclasses import dataclass, field
from datetime import date, datetime
from typing import Any, Protocol
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from app.services.apns import APNsMessage, get_apns_client
from app.services.push_copy import build_morning_push_copy

logger = logging.getLogger(__name__)

PUSH_LOCAL_HOUR = 8
DEFAULT_PUSH_TIMEZONE = "Asia/Taipei"


def normalize_timezone(name: str | None) -> str:
    raw = (name or DEFAULT_PUSH_TIMEZONE).strip() or DEFAULT_PUSH_TIMEZONE
    try:
        ZoneInfo(raw)
    except ZoneInfoNotFoundError:
        return DEFAULT_PUSH_TIMEZONE
    return raw


def local_hour(tz_name: str, when: datetime) -> int:
    tz = ZoneInfo(normalize_timezone(tz_name))
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))
    return when.astimezone(tz).hour


def local_date(tz_name: str, when: datetime) -> date:
    tz = ZoneInfo(normalize_timezone(tz_name))
    if when.tzinfo is None:
        when = when.replace(tzinfo=ZoneInfo("UTC"))
    return when.astimezone(tz).date()


def is_push_hour(tz_name: str, when: datetime, *, hour: int = PUSH_LOCAL_HOUR) -> bool:
    return local_hour(tz_name, when) == hour


def timezones_due_for_push(
    timezones: list[str],
    when: datetime,
    *,
    hour: int = PUSH_LOCAL_HOUR,
) -> list[str]:
    """Return unique IANA zones whose local clock is in the morning push hour."""
    due: list[str] = []
    seen: set[str] = set()
    for raw in timezones:
        tz = normalize_timezone(raw)
        if tz in seen:
            continue
        seen.add(tz)
        if is_push_hour(tz, when, hour=hour):
            due.append(tz)
    return due


@dataclass(frozen=True, slots=True)
class PushTarget:
    """One opted-in device ready for a morning push."""

    device_id: UUID
    user_id: UUID
    apns_token: str
    timezone: str
    environment: str = "sandbox"
    daily_push_enabled: bool = True
    last_sent_on: str | None = None


@dataclass(frozen=True, slots=True)
class PushDispatchResult:
    timezone: str
    reading_date: date
    attempted: int
    sent: int
    skipped: int
    failed: int
    errors: list[str] = field(default_factory=list)


class PushDeviceRepository(Protocol):
    def upsert(
        self,
        *,
        user_id: UUID,
        apns_token: str,
        timezone: str,
        environment: str,
        daily_push_enabled: bool,
    ) -> PushTarget: ...

    def set_preferences(
        self,
        *,
        user_id: UUID,
        daily_push_enabled: bool,
    ) -> PushTarget | None: ...

    def get_preferences(self, user_id: UUID) -> PushTarget | None: ...

    def list_enabled_for_timezone(self, timezone: str) -> list[PushTarget]: ...

    def list_timezones(self) -> list[str]: ...

    def mark_sent(self, device_id: UUID, local_day: str) -> None: ...


class MemoryPushDeviceRepository:
    """In-memory device store for unit tests / AUTH_PERSIST_DB=false."""

    def __init__(self) -> None:
        self._by_token: dict[str, PushTarget] = {}
        self._by_user: dict[UUID, str] = {}

    def clear(self) -> None:
        self._by_token.clear()
        self._by_user.clear()

    def upsert(
        self,
        *,
        user_id: UUID,
        apns_token: str,
        timezone: str,
        environment: str,
        daily_push_enabled: bool,
    ) -> PushTarget:
        existing = self._by_token.get(apns_token)
        device_id = existing.device_id if existing else uuid4()
        last = existing.last_sent_on if existing else None
        target = PushTarget(
            device_id=device_id,
            user_id=user_id,
            apns_token=apns_token,
            timezone=normalize_timezone(timezone),
            environment=environment,
            daily_push_enabled=daily_push_enabled,
            last_sent_on=last,
        )
        old_token = self._by_user.get(user_id)
        if old_token and old_token != apns_token:
            self._by_token.pop(old_token, None)
        self._by_token[apns_token] = target
        self._by_user[user_id] = apns_token
        return target

    def set_preferences(
        self,
        *,
        user_id: UUID,
        daily_push_enabled: bool,
    ) -> PushTarget | None:
        token = self._by_user.get(user_id)
        if not token:
            return None
        current = self._by_token[token]
        updated = PushTarget(
            device_id=current.device_id,
            user_id=current.user_id,
            apns_token=current.apns_token,
            timezone=current.timezone,
            environment=current.environment,
            daily_push_enabled=daily_push_enabled,
            last_sent_on=current.last_sent_on,
        )
        self._by_token[token] = updated
        return updated

    def get_preferences(self, user_id: UUID) -> PushTarget | None:
        token = self._by_user.get(user_id)
        if not token:
            return None
        return self._by_token.get(token)

    def list_enabled_for_timezone(self, timezone: str) -> list[PushTarget]:
        tz = normalize_timezone(timezone)
        return [
            t
            for t in self._by_token.values()
            if t.daily_push_enabled and normalize_timezone(t.timezone) == tz
        ]

    def list_timezones(self) -> list[str]:
        return sorted({normalize_timezone(t.timezone) for t in self._by_token.values()})

    def mark_sent(self, device_id: UUID, local_day: str) -> None:
        for token, target in list(self._by_token.items()):
            if target.device_id == device_id:
                self._by_token[token] = PushTarget(
                    device_id=target.device_id,
                    user_id=target.user_id,
                    apns_token=target.apns_token,
                    timezone=target.timezone,
                    environment=target.environment,
                    daily_push_enabled=target.daily_push_enabled,
                    last_sent_on=local_day,
                )
                return


class ReadingLookup(Protocol):
    def get_reading(
        self, user_id: UUID, reading_date: date
    ) -> tuple[dict[str, Any], str] | None:
        """Return (transit_data, reading_text) or None."""


@dataclass
class MemoryReadingLookup:
    """Test double keyed by (user_id, date)."""

    rows: dict[tuple[UUID, date], tuple[dict[str, Any], str]] = field(default_factory=dict)

    def get_reading(
        self, user_id: UUID, reading_date: date
    ) -> tuple[dict[str, Any], str] | None:
        return self.rows.get((user_id, reading_date))

    def put(
        self,
        user_id: UUID,
        reading_date: date,
        transit_data: dict[str, Any],
        reading_text: str,
    ) -> None:
        self.rows[(user_id, reading_date)] = (transit_data, reading_text)


def dispatch_timezone_pushes(
    *,
    timezone: str,
    when: datetime,
    devices: PushDeviceRepository,
    readings: ReadingLookup,
    hour: int = PUSH_LOCAL_HOUR,
) -> PushDispatchResult:
    """Send morning pushes for one timezone cohort after daily readings exist.

    Idempotent per device + local calendar day via ``last_sent_on``.
    """
    tz = normalize_timezone(timezone)
    reading_date = local_date(tz, when)
    day_key = reading_date.isoformat()
    targets = devices.list_enabled_for_timezone(tz)
    client = get_apns_client()

    attempted = 0
    sent = 0
    skipped = 0
    failed = 0
    errors: list[str] = []

    for target in targets:
        if not target.daily_push_enabled:
            skipped += 1
            continue
        if target.last_sent_on == day_key:
            skipped += 1
            continue
        if not is_push_hour(target.timezone, when, hour=hour):
            skipped += 1
            continue

        attempted += 1
        row = readings.get_reading(target.user_id, reading_date)
        if row is None:
            skipped += 1
            logger.info(
                "push_skip_no_reading user=%s date=%s",
                target.user_id,
                day_key,
            )
            continue
        transit_data, reading_text = row
        copy = build_morning_push_copy(
            transit_data=transit_data,
            reading_text=reading_text,
        )
        result = client.send(
            APNsMessage(
                device_token=target.apns_token,
                title=copy.title,
                body=copy.body,
                payload={
                    "type": "daily_morning",
                    "reading_date": day_key,
                    "bazi": copy.bazi_fragment,
                    "ziwei": copy.ziwei_fragment,
                },
                environment=target.environment,
            )
        )
        if result.ok:
            devices.mark_sent(target.device_id, day_key)
            sent += 1
        else:
            failed += 1
            errors.append(f"{target.device_id}:{result.detail}")

    return PushDispatchResult(
        timezone=tz,
        reading_date=reading_date,
        attempted=attempted,
        sent=sent,
        skipped=skipped,
        failed=failed,
        errors=errors,
    )
