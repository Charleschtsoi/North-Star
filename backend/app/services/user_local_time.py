"""User-local IANA time helpers for push send-path (NS-128).

Shared day-key contract
-----------------------
``ritual_local_date(tz, when)`` → ``YYYY-MM-DD`` in the user's current IANA
zone. Morning push idempotency (this module + ``push_dispatch``), NS-100
already-done, NS-113 Daily, and NS-110 widget all resolve against the same
civil day key — never a raw UTC date or a bare ``+08:00`` offset.

Travel / quiet-hours policy
---------------------------
Quiet hours and the ritual clock evaluate in ``timezone_iana`` at **send
time**. When a fire would land inside quiet hours after a TZ shift, **defer**
to the next allowed local window — never fire-through, never silent-drop
without a reschedule marker. Low-confidence TZ (missing / offset-only /
unknown IANA) conservatively defers until a reliable device read overwrites.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from typing import Literal
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from app.services.push_cadence import (
    DEFAULT_QUIET_END_HOUR,
    DEFAULT_QUIET_START_HOUR,
    MORNING_HOUR,
    QuietHours,
    in_quiet_hours,
)

DEFAULT_IANA = "Asia/Taipei"
Confidence = Literal["high", "low"]

# Bare offsets like "+08:00" / "UTC+8" are not IANA identifiers.
_OFFSET_ONLY = re.compile(
    r"^(?:UTC)?(?P<sign>[+-])(?P<h>\d{1,2})(?::?(?P<m>\d{2}))?$",
    re.IGNORECASE,
)


@dataclass(frozen=True, slots=True)
class ResolvedTimezone:
    """Resolved IANA zone with confidence for send-path decisions."""

    iana: str
    confidence: Confidence
    raw: str | None = None
    reason: str | None = None


def is_offset_only(name: str | None) -> bool:
    """True when ``name`` looks like a raw UTC offset, not an IANA id."""
    if not name:
        return False
    raw = name.strip()
    if not raw:
        return False
    if "/" in raw:
        return False
    return _OFFSET_ONLY.match(raw) is not None


def resolve_timezone_iana(name: str | None) -> ResolvedTimezone:
    """Resolve a device/server timezone string to IANA + confidence.

    High confidence requires a loadable IANA identifier (e.g. ``Asia/Taipei``).
    Missing, blank, offset-only, or unknown names are **low** confidence —
    callers must defer rather than send.
    """
    raw = (name or "").strip()
    if not raw:
        return ResolvedTimezone(
            iana=DEFAULT_IANA,
            confidence="low",
            raw=name,
            reason="missing",
        )
    if is_offset_only(raw):
        return ResolvedTimezone(
            iana=DEFAULT_IANA,
            confidence="low",
            raw=raw,
            reason="offset_only",
        )
    try:
        ZoneInfo(raw)
    except ZoneInfoNotFoundError:
        return ResolvedTimezone(
            iana=DEFAULT_IANA,
            confidence="low",
            raw=raw,
            reason="unknown_iana",
        )
    return ResolvedTimezone(iana=raw, confidence="high", raw=raw, reason=None)


def normalize_timezone_iana(name: str | None) -> str:
    """Return a loadable IANA id (falls back to Asia/Taipei)."""
    return resolve_timezone_iana(name).iana


def ritual_local_date(tz_name: str | None, when: datetime) -> date:
    """Civil local date in ``tz_name`` — shared push/Daily/widget day key."""
    resolved = resolve_timezone_iana(tz_name)
    tz = ZoneInfo(resolved.iana)
    if when.tzinfo is None:
        when = when.replace(tzinfo=timezone.utc)
    return when.astimezone(tz).date()


def ritual_local_date_key(tz_name: str | None, when: datetime) -> str:
    """``YYYY-MM-DD`` ritual day key in the user's IANA zone."""
    return ritual_local_date(tz_name, when).isoformat()


def timezone_changed(
    stored_iana: str | None,
    device_iana: str | None,
) -> bool:
    """True when device IANA differs from stored (identifier change)."""
    stored = resolve_timezone_iana(stored_iana)
    device = resolve_timezone_iana(device_iana)
    if device.confidence == "low":
        # Unreliable read — do not treat as a travel change yet.
        return False
    if stored.confidence == "low":
        return True
    return stored.iana != device.iana


def next_quiet_hours_open(
    tz_name: str | None,
    when: datetime,
    *,
    quiet: QuietHours | None = None,
) -> datetime:
    """Next local instant at quiet-hours end (exclusive end → first allowed hour).

    Used to **defer** a morning that would otherwise fire inside quiet hours
    after a TZ jump — never fire-through.
    """
    resolved = resolve_timezone_iana(tz_name)
    tz = ZoneInfo(resolved.iana)
    window = quiet or QuietHours()
    if when.tzinfo is None:
        when = when.replace(tzinfo=timezone.utc)
    local = when.astimezone(tz)
    end = window.end_hour
    # Candidate: today at quiet-end :00 local.
    candidate = local.replace(hour=end, minute=0, second=0, microsecond=0)
    if candidate <= local:
        candidate = candidate + timedelta(days=1)
    # Guarantee we are outside quiet hours (handles same-day quiet windows).
    guard = 0
    while in_quiet_hours(resolved.iana, candidate, quiet=window) and guard < 48:
        candidate = candidate + timedelta(hours=1)
        guard += 1
    return candidate.astimezone(timezone.utc)


@dataclass(frozen=True, slots=True)
class SendPathDecision:
    """Send-path result after IANA quiet-hours / confidence checks (NS-128)."""

    action: Literal["send", "skip", "defer"]
    reason: str
    ritual_day_key: str
    defer_until: datetime | None = None
    timezone_iana: str = DEFAULT_IANA
    confidence: Confidence = "high"


def evaluate_send_path(
    *,
    tz_name: str | None,
    when: datetime,
    quiet_start_hour: int = DEFAULT_QUIET_START_HOUR,
    quiet_end_hour: int = DEFAULT_QUIET_END_HOUR,
    base_allowed: bool,
    base_reason: str,
) -> SendPathDecision:
    """Layer NS-128 TZ confidence + quiet-hours defer on top of ``may_send_slot``.

    Precedence for quiet hours stays inside ``may_send_slot``; this helper
    upgrades a ``quiet_hours`` skip into an explicit **defer** with a next-open
    timestamp, and forces defer when TZ confidence is low.
    """
    resolved = resolve_timezone_iana(tz_name)
    day_key = ritual_local_date_key(resolved.iana, when)
    quiet = QuietHours(start_hour=quiet_start_hour, end_hour=quiet_end_hour)

    if resolved.confidence == "low":
        defer_until = next_quiet_hours_open(resolved.iana, when, quiet=quiet)
        return SendPathDecision(
            action="defer",
            reason="low_confidence_tz",
            ritual_day_key=day_key,
            defer_until=defer_until,
            timezone_iana=resolved.iana,
            confidence="low",
        )

    if base_allowed:
        return SendPathDecision(
            action="send",
            reason="ok",
            ritual_day_key=day_key,
            timezone_iana=resolved.iana,
            confidence="high",
        )

    if base_reason == "quiet_hours":
        defer_until = next_quiet_hours_open(resolved.iana, when, quiet=quiet)
        return SendPathDecision(
            action="defer",
            reason="quiet_hours",
            ritual_day_key=day_key,
            defer_until=defer_until,
            timezone_iana=resolved.iana,
            confidence="high",
        )

    return SendPathDecision(
        action="skip",
        reason=base_reason,
        ritual_day_key=day_key,
        timezone_iana=resolved.iana,
        confidence="high",
    )


# Back-compat alias used by suggested approach / docs.
UserLocalTime = resolve_timezone_iana


__all__ = [
    "DEFAULT_IANA",
    "Confidence",
    "ResolvedTimezone",
    "SendPathDecision",
    "UserLocalTime",
    "evaluate_send_path",
    "is_offset_only",
    "next_quiet_hours_open",
    "normalize_timezone_iana",
    "resolve_timezone_iana",
    "ritual_local_date",
    "ritual_local_date_key",
    "timezone_changed",
    "MORNING_HOUR",
]
