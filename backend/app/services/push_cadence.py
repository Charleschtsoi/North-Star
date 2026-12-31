"""Ethical push cadence + quiet hours (NS-61).

Defaults
--------
- 1 morning push/day (~08:00 local)
- Hard cap ≤2/day; the second slot is evening wind-down and requires opt-in
- Quiet hours 22:00–07:00 local (inclusive start, exclusive end across midnight)
- One-tap mute 24h / 7d pauses delivery without forcing permanent opt-out
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Literal
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

PushSlot = Literal["morning", "evening"]
_DEFAULT_TZ = "Asia/Taipei"


def _normalize_tz(name: str | None) -> str:
    raw = (name or _DEFAULT_TZ).strip() or _DEFAULT_TZ
    try:
        ZoneInfo(raw)
    except ZoneInfoNotFoundError:
        return _DEFAULT_TZ
    return raw

MORNING_HOUR = 8
EVENING_HOUR = 20
DEFAULT_QUIET_START_HOUR = 22
DEFAULT_QUIET_END_HOUR = 7
DEFAULT_DAILY_CAP = 1
HARD_DAILY_CAP = 2

MUTE_DURATIONS: dict[str, timedelta] = {
    "24h": timedelta(hours=24),
    "7d": timedelta(days=7),
}

# NS-70 intentional Pause presets (distinct from short mute actions).
PAUSE_DURATIONS: dict[str, timedelta] = {
    "3d": timedelta(days=3),
    "7d": timedelta(days=7),
    "14d": timedelta(days=14),
}

# Notification action identifiers (iOS UNNotificationAction) — keep in sync with Swift.
MUTE_24H_ACTION = "MUTE_24H"
MUTE_7D_ACTION = "MUTE_7D"
# NS-143 — morning 「稍後再看」 same-day calm-window snooze.
MORNING_SNOOZE_ACTION = "MORNING_SNOOZE"
PUSH_CATEGORY_ID = "northstar.daily.ethical"


@dataclass(frozen=True, slots=True)
class QuietHours:
    """Local quiet window; wraps past midnight when start > end."""

    start_hour: int = DEFAULT_QUIET_START_HOUR
    end_hour: int = DEFAULT_QUIET_END_HOUR

    def __post_init__(self) -> None:
        if not (0 <= self.start_hour <= 23 and 0 <= self.end_hour <= 23):
            raise ValueError("quiet hour must be 0–23")


def parse_hour(value: int | str | None, *, default: int) -> int:
    """Parse an hour int or ``HH:MM`` / ``HH`` string; fall back to default."""
    if value is None:
        return default
    if isinstance(value, int):
        return value if 0 <= value <= 23 else default
    raw = str(value).strip()
    if not raw:
        return default
    try:
        hour = int(raw.split(":", 1)[0])
    except ValueError:
        return default
    return hour if 0 <= hour <= 23 else default


def format_hour(hour: int) -> str:
    """Format hour as ``HH:00`` for API responses."""
    return f"{int(hour):02d}:00"


def format_hhmm(hour: int, minute: int = 0) -> str:
    """Format local clock as ``HH:MM`` for API responses (NS-87)."""
    return f"{int(hour):02d}:{int(minute):02d}"


def parse_hhmm(
    value: str | None,
    *,
    default_hour: int = MORNING_HOUR,
    default_minute: int = 0,
) -> tuple[int, int]:
    """Parse ``HH:MM`` / ``HH`` into (hour, minute); fall back to defaults."""
    if value is None:
        return default_hour, default_minute
    raw = str(value).strip()
    if not raw:
        return default_hour, default_minute
    parts = raw.split(":", 1)
    try:
        hour = int(parts[0])
        minute = int(parts[1]) if len(parts) > 1 and parts[1] != "" else 0
    except ValueError:
        return default_hour, default_minute
    if not (0 <= hour <= 23 and 0 <= minute <= 59):
        return default_hour, default_minute
    return hour, minute


def clamp_morning_send_hour(
    hour: int,
    *,
    quiet_start: int = DEFAULT_QUIET_START_HOUR,
    quiet_end: int = DEFAULT_QUIET_END_HOUR,
) -> tuple[int, bool]:
    """Clamp a morning send hour outside quiet hours (NS-87).

    Returns ``(hour, clamped)``. Overnight quiet (e.g. 22→07): morning-side
    lands clamp to quiet end; evening-side lands clamp to quiet_start - 1.
    """
    if not (0 <= hour <= 23):
        return MORNING_HOUR, True
    # Reuse the same overnight / same-day logic as in_quiet_hours (hour-level).
    start, end = quiet_start, quiet_end
    in_quiet: bool
    if start == end:
        in_quiet = False
    elif start < end:
        in_quiet = start <= hour < end
    else:
        in_quiet = hour >= start or hour < end
    if not in_quiet:
        return hour, False
    if start > end:
        if hour < end:
            return end, True
        return (start + 23) % 24, True
    return end, True


def daily_cap(*, evening_wind_down_enabled: bool) -> int:
    """Return the max pushes/day for this preference set."""
    if evening_wind_down_enabled:
        return HARD_DAILY_CAP
    return DEFAULT_DAILY_CAP


def slot_hour(slot: PushSlot) -> int:
    return MORNING_HOUR if slot == "morning" else EVENING_HOUR


def local_hour(tz_name: str, when: datetime) -> int:
    tz = ZoneInfo(_normalize_tz(tz_name))
    if when.tzinfo is None:
        when = when.replace(tzinfo=timezone.utc)
    return when.astimezone(tz).hour


def in_quiet_hours(
    tz_name: str,
    when: datetime,
    *,
    quiet: QuietHours | None = None,
) -> bool:
    """True when local clock is inside quiet hours (default 22:00–07:00)."""
    window = quiet or QuietHours()
    hour = local_hour(tz_name, when)
    start, end = window.start_hour, window.end_hour
    if start == end:
        return False
    if start < end:
        # Same-day window (unusual): e.g. 01:00–05:00 nap.
        return start <= hour < end
    # Overnight window: e.g. 22:00–07:00 → hour>=22 or hour<7.
    return hour >= start or hour < end


def _until_active(until_iso: str | None, when: datetime) -> bool:
    """True when an ISO-8601 expiry timestamp is still in the future."""
    if not until_iso:
        return False
    try:
        until = datetime.fromisoformat(until_iso.replace("Z", "+00:00"))
    except ValueError:
        return False
    if until.tzinfo is None:
        until = until.replace(tzinfo=timezone.utc)
    if when.tzinfo is None:
        when = when.replace(tzinfo=timezone.utc)
    return when < until


def is_muted(mute_until: str | None, when: datetime) -> bool:
    """True when ``mute_until`` (ISO-8601) is still in the future."""
    return _until_active(mute_until, when)


def is_paused(pause_until: str | None, when: datetime) -> bool:
    """True when intentional Pause (NS-70) is still active."""
    return _until_active(pause_until, when)


def mute_until_iso(duration: str, *, now: datetime | None = None) -> str:
    """Compute mute expiry ISO for ``24h`` / ``7d`` (UTC)."""
    key = duration.strip().lower()
    delta = MUTE_DURATIONS.get(key)
    if delta is None:
        raise ValueError(f"unsupported mute duration: {duration}")
    base = now or datetime.now(timezone.utc)
    if base.tzinfo is None:
        base = base.replace(tzinfo=timezone.utc)
    return (base + delta).astimezone(timezone.utc).isoformat()


def pause_until_iso(
    *,
    duration: str | None = None,
    until: str | None = None,
    now: datetime | None = None,
) -> str:
    """Compute Pause expiry ISO from a preset (``3d``/``7d``/``14d``) or absolute ``until``.

    Does not cancel subscription or delete chart data — prefs overlay only (NS-70).
    """
    if until:
        # Validate / normalize absolute timestamp.
        try:
            parsed = datetime.fromisoformat(until.replace("Z", "+00:00"))
        except ValueError as exc:
            raise ValueError(f"invalid pause_until: {until}") from exc
        if parsed.tzinfo is None:
            parsed = parsed.replace(tzinfo=timezone.utc)
        return parsed.astimezone(timezone.utc).isoformat()
    if not duration:
        raise ValueError("pause requires duration or until")
    key = duration.strip().lower()
    delta = PAUSE_DURATIONS.get(key)
    if delta is None:
        raise ValueError(f"unsupported pause duration: {duration}")
    base = now or datetime.now(timezone.utc)
    if base.tzinfo is None:
        base = base.replace(tzinfo=timezone.utc)
    return (base + delta).astimezone(timezone.utc).isoformat()


def sends_on_day(
    *,
    morning_sent_on: str | None,
    evening_sent_on: str | None,
    day_key: str,
) -> int:
    count = 0
    if morning_sent_on == day_key:
        count += 1
    if evening_sent_on == day_key:
        count += 1
    return count


# NS-114 — consecutive ignored morning nudges before auto-cooldown (default 3).
DEFAULT_IGNORE_THRESHOLD = 3


def next_ritual_instant_after(
    *,
    when: datetime,
    timezone_name: str,
    morning_send_hour: int = MORNING_HOUR,
    morning_send_minute: int = 0,
) -> datetime:
    """Return the next ritual clock instant strictly after ``when`` (NS-156).

    If today's ritual clock is still in the future, returns today; otherwise
    tomorrow (e.g. grant at 07:05 with ritual 07:00 → tomorrow 07:00).
    """
    tz_name = _normalize_tz(timezone_name)
    local = when.astimezone(ZoneInfo(tz_name))
    today_fire = local.replace(
        hour=morning_send_hour,
        minute=morning_send_minute,
        second=0,
        microsecond=0,
    )
    if today_fire > local:
        return today_fire
    return today_fire + timedelta(days=1)


def parse_iso_instant(value: str | None) -> datetime | None:
    """Parse an ISO-8601 instant; returns aware UTC datetime or None."""
    if not value:
        return None
    raw = value.strip()
    if not raw:
        return None
    try:
        if raw.endswith("Z"):
            raw = raw[:-1] + "+00:00"
        parsed = datetime.fromisoformat(raw)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        return parsed.replace(tzinfo=timezone.utc)
    return parsed


def may_send_slot(
    *,
    slot: PushSlot,
    day_key: str,
    morning_sent_on: str | None,
    evening_sent_on: str | None,
    evening_wind_down_enabled: bool,
    daily_push_enabled: bool,
    mute_until: str | None,
    timezone_name: str,
    when: datetime,
    quiet_start_hour: int = DEFAULT_QUIET_START_HOUR,
    quiet_end_hour: int = DEFAULT_QUIET_END_HOUR,
    pause_until: str | None = None,
    morning_send_hour: int = MORNING_HOUR,
    ritual_done_on: str | None = None,
    cooldown_active: bool = False,
    first_guidance_eligible_at: str | None = None,
) -> tuple[bool, str]:
    """Decide whether a slot may fire. Returns (allowed, skip_reason).

    Precedence (NS-100 / NS-114 / NS-156): Pause → mute → quiet hours →
    before_first_guidance → already-done → cooldown → send. Evening wind-down
    is independent of morning ritual-done and of morning auto-cooldown.
    """
    if not daily_push_enabled:
        return False, "opted_out"
    if is_paused(pause_until, when):
        return False, "paused"
    if is_muted(mute_until, when):
        return False, "muted"
    quiet = QuietHours(start_hour=quiet_start_hour, end_hour=quiet_end_hour)
    if in_quiet_hours(timezone_name, when, quiet=quiet):
        return False, "quiet_hours"
    # NS-156 — after Allow, refuse morning until the next ritual window.
    if slot == "morning":
        eligible = parse_iso_instant(first_guidance_eligible_at)
        if eligible is not None:
            when_aware = when if when.tzinfo is not None else when.replace(tzinfo=timezone.utc)
            if when_aware < eligible:
                return False, "before_first_guidance"
    # NS-100 — re-check ritual-done at send time (do not trust enrollment alone).
    if slot == "morning" and ritual_done_on == day_key:
        return False, "already_done"
    # NS-114 — auto-cooldown after consecutive ignores (morning only).
    if slot == "morning" and cooldown_active:
        return False, "cooldown"
    expected_hour = (
        morning_send_hour if slot == "morning" else slot_hour(slot)
    )
    if local_hour(timezone_name, when) != expected_hour:
        return False, "wrong_hour"
    if slot == "evening" and not evening_wind_down_enabled:
        return False, "evening_not_opted_in"
    if slot == "morning" and morning_sent_on == day_key:
        return False, "morning_already_sent"
    if slot == "evening" and evening_sent_on == day_key:
        return False, "evening_already_sent"
    cap = daily_cap(evening_wind_down_enabled=evening_wind_down_enabled)
    already = sends_on_day(
        morning_sent_on=morning_sent_on,
        evening_sent_on=evening_sent_on,
        day_key=day_key,
    )
    if already >= cap:
        return False, "daily_cap"
    if already >= HARD_DAILY_CAP:
        return False, "hard_cap"
    return True, "ok"


__all__ = [
    "DEFAULT_DAILY_CAP",
    "DEFAULT_IGNORE_THRESHOLD",
    "DEFAULT_QUIET_END_HOUR",
    "DEFAULT_QUIET_START_HOUR",
    "EVENING_HOUR",
    "HARD_DAILY_CAP",
    "MORNING_HOUR",
    "MUTE_24H_ACTION",
    "MUTE_7D_ACTION",
    "MUTE_DURATIONS",
    "PAUSE_DURATIONS",
    "PUSH_CATEGORY_ID",
    "PushSlot",
    "QuietHours",
    "clamp_morning_send_hour",
    "daily_cap",
    "format_hhmm",
    "format_hour",
    "in_quiet_hours",
    "is_muted",
    "is_paused",
    "local_hour",
    "may_send_slot",
    "mute_until_iso",
    "next_ritual_instant_after",
    "parse_hhmm",
    "parse_hour",
    "parse_iso_instant",
    "pause_until_iso",
    "sends_on_day",
    "slot_hour",
]
