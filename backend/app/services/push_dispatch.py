"""Daily push dispatch — morning + optional evening wind-down (NS-34 / NS-61)."""

from __future__ import annotations

import logging
from dataclasses import dataclass, field, replace
from datetime import date, datetime
from typing import Any, Protocol
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from app.services.apns import APNsMessage, get_apns_client
from app.services.push_cadence import (
    DEFAULT_QUIET_END_HOUR,
    DEFAULT_QUIET_START_HOUR,
    MORNING_HOUR,
    PUSH_CATEGORY_ID,
    PushSlot,
    may_send_slot,
    slot_hour,
)
from app.services.push_copy import build_morning_push_copy
from app.services.push_interruption import PushInterruptionPolicy
from app.services.user_local_time import (
    evaluate_send_path,
    ritual_local_date,
    ritual_local_date_key,
)

logger = logging.getLogger(__name__)

# Back-compat aliases for NS-34 callers / tests.
PUSH_LOCAL_HOUR = MORNING_HOUR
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
    """Return unique IANA zones whose local clock matches ``hour``."""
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


def timezones_due_for_slot(
    timezones: list[str],
    when: datetime,
    *,
    slot: PushSlot,
) -> list[str]:
    return timezones_due_for_push(timezones, when, hour=slot_hour(slot))


@dataclass(frozen=True, slots=True)
class PushTarget:
    """One opted-in device ready for ethical cadence pushes (NS-34 / NS-61 / NS-87)."""

    device_id: UUID
    user_id: UUID
    apns_token: str
    timezone: str
    environment: str = "sandbox"
    daily_push_enabled: bool = True
    last_sent_on: str | None = None
    evening_wind_down_enabled: bool = False
    quiet_hours_start: int = DEFAULT_QUIET_START_HOUR
    quiet_hours_end: int = DEFAULT_QUIET_END_HOUR
    morning_send_hour: int = MORNING_HOUR
    mute_until: str | None = None
    pause_until: str | None = None
    morning_sent_on: str | None = None
    evening_sent_on: str | None = None
    opt_out_reason: str | None = None
    # NS-100 — local civil day (yyyy-MM-dd) when ritual was reported done.
    ritual_done_on: str | None = None
    ritual_done_signal: str | None = None
    # NS-114 — auto-cooldown after consecutive morning ignores.
    cooldown_active: bool = False
    morning_ignore_streak: int = 0
    # NS-153 — reactivation quiet after ignored 節氣 / dormant touches.
    reactivation_quiet_active: bool = False
    reactivation_ignore_streak: int = 0
    # NS-156 — ISO-8601 instant; morning APNs wait until next ritual after Allow.
    first_guidance_eligible_at: str | None = None


@dataclass(frozen=True, slots=True)
class PushDispatchResult:
    timezone: str
    reading_date: date
    attempted: int
    sent: int
    skipped: int
    failed: int
    slot: PushSlot = "morning"
    # NS-128 — quiet-hours / low-confidence TZ deferrals (explicit, not silent-drop).
    deferred: int = 0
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
        evening_wind_down_enabled: bool = False,
        quiet_hours_start: int = DEFAULT_QUIET_START_HOUR,
        quiet_hours_end: int = DEFAULT_QUIET_END_HOUR,
    ) -> PushTarget: ...

    def set_preferences(
        self,
        *,
        user_id: UUID,
        daily_push_enabled: bool | None = None,
        evening_wind_down_enabled: bool | None = None,
        quiet_hours_start: int | None = None,
        quiet_hours_end: int | None = None,
        morning_send_hour: int | None = None,
        mute_until: str | None = None,
        clear_mute: bool = False,
        pause_until: str | None = None,
        clear_pause: bool = False,
        opt_out_reason: str | None = None,
        first_guidance_eligible_at: str | None = None,
    ) -> PushTarget | None: ...

    def get_preferences(self, user_id: UUID) -> PushTarget | None: ...

    def list_enabled_for_timezone(self, timezone: str) -> list[PushTarget]: ...

    def list_timezones(self) -> list[str]: ...

    def mark_sent(
        self, device_id: UUID, local_day: str, *, slot: PushSlot = "morning"
    ) -> None: ...

    def mark_ritual_done(
        self,
        *,
        user_id: UUID,
        day_key: str,
        signal: str,
    ) -> PushTarget | None: ...

    def set_cooldown(
        self,
        *,
        user_id: UUID,
        cooldown_active: bool,
        morning_ignore_streak: int = 0,
    ) -> PushTarget | None: ...

    def set_reactivation_quiet(
        self,
        *,
        user_id: UUID,
        quiet_active: bool,
        ignore_streak: int = 0,
    ) -> PushTarget | None: ...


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
        evening_wind_down_enabled: bool = False,
        quiet_hours_start: int = DEFAULT_QUIET_START_HOUR,
        quiet_hours_end: int = DEFAULT_QUIET_END_HOUR,
    ) -> PushTarget:
        existing = self._by_token.get(apns_token)
        device_id = existing.device_id if existing else uuid4()
        # Re-registration keeps cadence prefs; only daily_push_enabled / token refresh.
        target = PushTarget(
            device_id=device_id,
            user_id=user_id,
            apns_token=apns_token,
            timezone=normalize_timezone(timezone),
            environment=environment,
            daily_push_enabled=daily_push_enabled,
            last_sent_on=existing.last_sent_on if existing else None,
            evening_wind_down_enabled=(
                existing.evening_wind_down_enabled
                if existing
                else evening_wind_down_enabled
            ),
            quiet_hours_start=(
                existing.quiet_hours_start if existing else quiet_hours_start
            ),
            quiet_hours_end=existing.quiet_hours_end if existing else quiet_hours_end,
            morning_send_hour=(
                existing.morning_send_hour if existing else MORNING_HOUR
            ),
            mute_until=existing.mute_until if existing else None,
            pause_until=existing.pause_until if existing else None,
            morning_sent_on=existing.morning_sent_on if existing else None,
            evening_sent_on=existing.evening_sent_on if existing else None,
            opt_out_reason=existing.opt_out_reason if existing else None,
            ritual_done_on=existing.ritual_done_on if existing else None,
            ritual_done_signal=existing.ritual_done_signal if existing else None,
            cooldown_active=existing.cooldown_active if existing else False,
            morning_ignore_streak=(
                existing.morning_ignore_streak if existing else 0
            ),
            reactivation_quiet_active=(
                existing.reactivation_quiet_active if existing else False
            ),
            reactivation_ignore_streak=(
                existing.reactivation_ignore_streak if existing else 0
            ),
            first_guidance_eligible_at=(
                existing.first_guidance_eligible_at if existing else None
            ),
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
        daily_push_enabled: bool | None = None,
        evening_wind_down_enabled: bool | None = None,
        quiet_hours_start: int | None = None,
        quiet_hours_end: int | None = None,
        morning_send_hour: int | None = None,
        mute_until: str | None = None,
        clear_mute: bool = False,
        pause_until: str | None = None,
        clear_pause: bool = False,
        opt_out_reason: str | None = None,
        first_guidance_eligible_at: str | None = None,
    ) -> PushTarget | None:
        token = self._by_user.get(user_id)
        if not token:
            return None
        current = self._by_token[token]
        next_pause: str | None
        if clear_pause:
            next_pause = None
        elif pause_until is not None:
            next_pause = pause_until
        else:
            next_pause = current.pause_until
        updated = replace(
            current,
            daily_push_enabled=(
                current.daily_push_enabled
                if daily_push_enabled is None
                else daily_push_enabled
            ),
            evening_wind_down_enabled=(
                current.evening_wind_down_enabled
                if evening_wind_down_enabled is None
                else evening_wind_down_enabled
            ),
            quiet_hours_start=(
                current.quiet_hours_start
                if quiet_hours_start is None
                else quiet_hours_start
            ),
            quiet_hours_end=(
                current.quiet_hours_end if quiet_hours_end is None else quiet_hours_end
            ),
            morning_send_hour=(
                current.morning_send_hour
                if morning_send_hour is None
                else morning_send_hour
            ),
            mute_until=None if clear_mute else (mute_until if mute_until is not None else current.mute_until),
            pause_until=next_pause,
            opt_out_reason=(
                opt_out_reason
                if opt_out_reason is not None
                else (
                    None
                    if daily_push_enabled is True
                    else current.opt_out_reason
                )
            ),
            first_guidance_eligible_at=(
                current.first_guidance_eligible_at
                if first_guidance_eligible_at is None
                else first_guidance_eligible_at
            ),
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

    def mark_sent(
        self, device_id: UUID, local_day: str, *, slot: PushSlot = "morning"
    ) -> None:
        for token, target in list(self._by_token.items()):
            if target.device_id == device_id:
                kwargs: dict[str, Any] = {"last_sent_on": local_day}
                if slot == "morning":
                    kwargs["morning_sent_on"] = local_day
                else:
                    kwargs["evening_sent_on"] = local_day
                self._by_token[token] = replace(target, **kwargs)
                return

    def mark_ritual_done(
        self,
        *,
        user_id: UUID,
        day_key: str,
        signal: str,
    ) -> PushTarget | None:
        """Record ritual-done for ``day_key`` (NS-100 send-time eligibility)."""
        token = self._by_user.get(user_id)
        if not token:
            return None
        current = self._by_token[token]
        updated = replace(
            current,
            ritual_done_on=day_key,
            ritual_done_signal=signal,
        )
        self._by_token[token] = updated
        return updated

    def set_cooldown(
        self,
        *,
        user_id: UUID,
        cooldown_active: bool,
        morning_ignore_streak: int = 0,
    ) -> PushTarget | None:
        """Set morning auto-cooldown state (NS-114). Keeps daily_push_enabled."""
        token = self._by_user.get(user_id)
        if not token:
            return None
        current = self._by_token[token]
        updated = replace(
            current,
            cooldown_active=bool(cooldown_active),
            morning_ignore_streak=max(0, int(morning_ignore_streak)),
        )
        self._by_token[token] = updated
        return updated

    def set_reactivation_quiet(
        self,
        *,
        user_id: UUID,
        quiet_active: bool,
        ignore_streak: int = 0,
    ) -> PushTarget | None:
        """Set reactivation quiet state (NS-153). Keeps daily_push_enabled."""
        token = self._by_user.get(user_id)
        if not token:
            return None
        current = self._by_token[token]
        updated = replace(
            current,
            reactivation_quiet_active=bool(quiet_active),
            reactivation_ignore_streak=max(0, int(ignore_streak)),
        )
        self._by_token[token] = updated
        return updated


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
    hour: int | None = None,
    slot: PushSlot = "morning",
) -> PushDispatchResult:
    """Send pushes for one timezone cohort after daily readings exist.

    Idempotent per device + local calendar day + slot (morning / evening).
    """
    tz = normalize_timezone(timezone)
    # NS-128 — shared ritual day-key contract (IANA local civil date).
    reading_date = ritual_local_date(tz, when)
    day_key = ritual_local_date_key(tz, when)
    targets = devices.list_enabled_for_timezone(tz)
    client = get_apns_client()
    expected_hour = hour if hour is not None else slot_hour(slot)

    attempted = 0
    sent = 0
    skipped = 0
    failed = 0
    deferred = 0
    errors: list[str] = []

    for target in targets:
        # Idempotency key is the ritual local date — one morning send max
        # even across DST spring-forward / fall-back edges (NS-128).
        allowed, reason = may_send_slot(
            slot=slot,
            day_key=day_key,
            morning_sent_on=target.morning_sent_on or target.last_sent_on,
            evening_sent_on=target.evening_sent_on,
            evening_wind_down_enabled=target.evening_wind_down_enabled,
            daily_push_enabled=target.daily_push_enabled,
            mute_until=target.mute_until,
            pause_until=target.pause_until,
            timezone_name=target.timezone,
            when=when,
            quiet_start_hour=target.quiet_hours_start,
            quiet_end_hour=target.quiet_hours_end,
            morning_send_hour=target.morning_send_hour,
            ritual_done_on=target.ritual_done_on,
            cooldown_active=target.cooldown_active,
            first_guidance_eligible_at=target.first_guidance_eligible_at,
        )
        decision = evaluate_send_path(
            tz_name=target.timezone,
            when=when,
            quiet_start_hour=target.quiet_hours_start,
            quiet_end_hour=target.quiet_hours_end,
            base_allowed=allowed,
            base_reason=reason,
        )
        # Hour filter: may_send_slot already checks per-user morning hour;
        # if caller passes a custom hour (NS-34 tests), also enforce it.
        if hour is not None and local_hour(target.timezone, when) != expected_hour:
            skipped += 1
            continue
        if decision.action == "defer":
            deferred += 1
            skipped += 1
            logger.info(
                "push_deferred_quiet_hours reason=%s user=%s slot=%s "
                "ritual_day=%s defer_until=%s tz=%s",
                decision.reason,
                target.user_id,
                slot,
                decision.ritual_day_key,
                decision.defer_until.isoformat() if decision.defer_until else None,
                decision.timezone_iana,
            )
            continue
        if decision.action != "send":
            skipped += 1
            logger.info(
                "push_skip reason=%s user=%s slot=%s date=%s",
                decision.reason,
                target.user_id,
                slot,
                day_key,
            )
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
            day_key=day_key,
        )
        push_type = "daily_morning" if slot == "morning" else "daily_evening"
        # NS-142 — guidance always ships with explicit Passive interruption level.
        interruption_level = PushInterruptionPolicy.assert_guidance_safe(
            PushInterruptionPolicy.level_for(
                category=PUSH_CATEGORY_ID,
                slot=slot,
                push_type=push_type,
            )
        )
        aps_fields = PushInterruptionPolicy.build_aps_alert_fields(
            category=PUSH_CATEGORY_ID,
            slot=slot,
            push_type=push_type,
            requested=interruption_level,
        )
        result = client.send(
            APNsMessage(
                device_token=target.apns_token,
                title=copy.title,
                body=copy.body,
                payload={
                    "type": push_type,
                    "slot": slot,
                    "reading_date": day_key,
                    "ritual_local_date": day_key,
                    "timezone_iana": decision.timezone_iana,
                    "bazi": copy.bazi_fragment,
                    "ziwei": copy.ziwei_fragment,
                    "category": PUSH_CATEGORY_ID,
                    "actions": ["MUTE_24H", "MUTE_7D"],
                    # NS-101 — 「今日一句」 contract + Daily deep link (no paywall).
                    "payload_source": copy.payload_source,
                    "deep_link": copy.deep_link,
                    # NS-142 — mirror aps.interruption-level for analytics / local parity.
                    "interruption_level": interruption_level,
                    "aps": aps_fields,
                },
                environment=target.environment,
                category=PUSH_CATEGORY_ID,
                interruption_level=interruption_level,
            )
        )
        logger.info(
            "push_interruption_level level=%s user=%s slot=%s date=%s",
            interruption_level,
            target.user_id,
            slot,
            day_key,
        )
        if result.ok:
            devices.mark_sent(target.device_id, day_key, slot=slot)
            sent += 1
            if slot == "morning":
                logger.info(
                    "push_morning_sent user=%s date=%s ritual_day=%s "
                    "push_interruption_level=%s",
                    target.user_id,
                    day_key,
                    decision.ritual_day_key,
                    interruption_level,
                )
                logger.info(
                    "push_ritual_day_key user=%s day=%s tz=%s",
                    target.user_id,
                    decision.ritual_day_key,
                    decision.timezone_iana,
                )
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
        slot=slot,
        deferred=deferred,
        errors=errors,
    )
