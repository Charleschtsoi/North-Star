"""Morning push 「稍後再看」 calm-window snooze (NS-143).

Same-day agency defer — not mute (NS-61), not Pause (NS-70), not
auto-ignore cooldown (NS-114). Finite: one snooze per ritual local day.

Fire target::

    max(now + default_offset, quiet_hours_end, ritual_clock)

evaluated in ``timezone_iana``. Never inside quiet hours; never overnight
breakthrough (same ``YYYY-MM-DD`` ritual day only).
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Literal
from zoneinfo import ZoneInfo

from app.services.push_cadence import (
    DEFAULT_QUIET_END_HOUR,
    DEFAULT_QUIET_START_HOUR,
    MORNING_HOUR,
    QuietHours,
    in_quiet_hours,
)
from app.services.user_local_time import (
    next_quiet_hours_open,
    resolve_timezone_iana,
    ritual_local_date_key,
)

SnoozeState = Literal["none", "snoozed", "delivered", "suppressed"]

DEFAULT_OFFSET_MINUTES = 45
MIN_OFFSET_MINUTES = 30
MAX_OFFSET_MINUTES = 60

# Keep in sync with iOS ``MorningSnoozeCopy`` / ``PushCadenceSettings``.
ACTION_ZH = "稍後再看"
REMIND_LATER_ZH = "等一下再提醒我"
SETTINGS_NOTE_ZH = (
    "忙的時候可點「稍後再看」，會在下一個安靜空檔再提醒一次——不會關掉通知。"
)
MORNING_SNOOZE_ACTION = "MORNING_SNOOZE"
TAPPED_ANALYTICS = "push_snooze_tapped"
DELIVERED_ANALYTICS = "push_snooze_delivered"

BANNED_FRAGMENTS: tuple[str, ...] = (
    "錯過",
    "再不看就",
    "再不看",
    "趕緊",
    "最後機會",
    "streak",
    "斷簽",
    "你忽略了命運",
    "delayed your destiny",
    "FOMO",
    "missed fate",
)


@dataclass(frozen=True, slots=True)
class CalmWindowResult:
    """Resolved calm-window fire (or why it was suppressed)."""

    fire_at: datetime | None
    ritual_day_key: str
    reason: str | None = None


def clamp_offset_minutes(minutes: int | None = None) -> int:
    """Clamp snooze offset into the calm 30–60 minute band."""
    raw = DEFAULT_OFFSET_MINUTES if minutes is None else int(minutes)
    return max(MIN_OFFSET_MINUTES, min(MAX_OFFSET_MINUTES, raw))


def contains_banned_language(text: str) -> bool:
    """True when copy contains FOMO / guilt fragments banned by NS-143."""
    lowered = text.lower()
    for fragment in BANNED_FRAGMENTS:
        if fragment.lower() in lowered or fragment in text:
            return True
    return False


def next_calm_window(
    tz_name: str | None,
    when: datetime,
    *,
    offset_minutes: int | None = None,
    ritual_hour: int = MORNING_HOUR,
    ritual_minute: int = 0,
    quiet: QuietHours | None = None,
    ritual_done: bool = False,
    already_snoozed: bool = False,
) -> CalmWindowResult:
    """Compute ``max(now + offset, quiet_hours_end, ritual_clock)`` same day.

    Returns ``fire_at=None`` when snooze is unavailable (already done, already
    snoozed, or no same-day slot remains).
    """
    resolved = resolve_timezone_iana(tz_name)
    tz = ZoneInfo(resolved.iana)
    window = quiet or QuietHours(
        start_hour=DEFAULT_QUIET_START_HOUR,
        end_hour=DEFAULT_QUIET_END_HOUR,
    )
    if when.tzinfo is None:
        when = when.replace(tzinfo=timezone.utc)
    local = when.astimezone(tz)
    day_key = ritual_local_date_key(resolved.iana, local)

    if ritual_done:
        return CalmWindowResult(fire_at=None, ritual_day_key=day_key, reason="ritual_done")
    if already_snoozed:
        return CalmWindowResult(fire_at=None, ritual_day_key=day_key, reason="already_snoozed")

    delay = clamp_offset_minutes(offset_minutes)
    offset_target = local + timedelta(minutes=delay)

    quiet_end = next_quiet_hours_open(resolved.iana, local, quiet=window).astimezone(tz)
    quiet_candidate = quiet_end if ritual_local_date_key(resolved.iana, quiet_end) == day_key else None

    ritual_clock = local.replace(
        hour=ritual_hour,
        minute=ritual_minute,
        second=0,
        microsecond=0,
    )
    ritual_candidate = ritual_clock if ritual_clock > local else None

    candidates: list[datetime] = [offset_target]
    if quiet_candidate is not None:
        candidates.append(quiet_candidate)
    if ritual_candidate is not None:
        candidates.append(ritual_candidate)

    fire = max(candidates)

    if ritual_local_date_key(resolved.iana, fire) != day_key:
        return CalmWindowResult(fire_at=None, ritual_day_key=day_key, reason="overnight")

    if in_quiet_hours(resolved.iana, fire, quiet=window):
        open_at = next_quiet_hours_open(resolved.iana, fire, quiet=window).astimezone(tz)
        if ritual_local_date_key(resolved.iana, open_at) != day_key:
            return CalmWindowResult(fire_at=None, ritual_day_key=day_key, reason="quiet_overnight")
        fire = open_at

    if fire <= local:
        return CalmWindowResult(fire_at=None, ritual_day_key=day_key, reason="not_after_now")
    if ritual_local_date_key(resolved.iana, fire) != day_key:
        return CalmWindowResult(fire_at=None, ritual_day_key=day_key, reason="overnight")

    return CalmWindowResult(
        fire_at=fire.astimezone(timezone.utc),
        ritual_day_key=day_key,
        reason=None,
    )
