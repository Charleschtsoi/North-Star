"""NS-153 — 「先安靜一陣子」 re-activation quiet exit.

Mirrors iOS ``ReactivationQuietSettings``. After M=2 consecutive ignored
re-activation touches (distinct from morning Daily nudges), suppress further
節氣 / dormant outbound until the user returns of their own accord.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Literal

# Default consecutive ignored reactivation touches before quiet (M=2).
DEFAULT_IGNORE_THRESHOLD = 2

# Hours after send with no open → count as ignore.
IGNORE_WINDOW_HOURS = 48

IGNORE_COUNT_ANALYTICS: Literal["reactivation_ignore_count"] = "reactivation_ignore_count"
QUIET_ENTERED_ANALYTICS: Literal["reactivation_quiet_entered"] = "reactivation_quiet_entered"
QUIET_EXITED_ANALYTICS: Literal["reactivation_quiet_exited"] = "reactivation_quiet_exited"
OPT_OUT_ANALYTICS: Literal["push_opt_out"] = "push_opt_out"

QUIET_NOTICE_ZH = "我們先安靜一陣子。你想回來時，今日指引都在。"
PROFILE_STATUS_ZH = "再啟通知：等你回來再說"
RESUME_CTA_ZH = "恢復季節提醒"

# Distinct from morning Daily nudges (NS-114).
REACTIVATION_TOUCH_TYPES: tuple[str, ...] = (
    "jieqi_reinvite",  # NS-152
    "kind_value_restatement",  # reserved future kind restatement
)

BANNED_FRAGMENTS: tuple[str, ...] = (
    "you missed",
    "錯過",
    "斷簽",
    "streak",
    "guilt",
    "shame",
    "再不回來",
    "破功",
    "FOMO",
    "come back or else",
    "last chance",
    "最後機會",
    "折扣",
    "discount",
    "uninstall",
    "abandoned",
    "你已離開",
    "destiny",
    "注定",
)


@dataclass(frozen=True, slots=True)
class IgnoreResult:
    """Result of applying one ignore toward the streak."""

    streak: int
    entered_quiet: bool
    already_counted: bool


def is_reactivation_touch(slot: str | None, type_hint: str | None = None) -> bool:
    """Return True when payload markers identify a reactivation touch."""
    if slot in REACTIVATION_TOUCH_TYPES:
        return True
    if type_hint in REACTIVATION_TOUCH_TYPES:
        return True
    return False


def should_count_delivered_as_ignored(
    *,
    sent_at: datetime | None,
    engaged_at: datetime | None,
    now: datetime,
    window_hours: int = IGNORE_WINDOW_HOURS,
) -> bool:
    """True when a prior send had no engagement within the ignore window."""
    if sent_at is None:
        return False
    window = timedelta(hours=max(1, window_hours))
    if now - sent_at < window:
        return False
    if engaged_at is not None and engaged_at >= sent_at:
        return False
    return True


def next_streak_after_ignore(
    *,
    current_streak: int,
    last_ignored_touch_id: str | None,
    touch_id: str,
    quiet_active: bool,
    threshold: int = DEFAULT_IGNORE_THRESHOLD,
) -> IgnoreResult:
    """Pure streak / quiet transition for one ignore (once per touch id)."""
    limit = max(1, threshold)
    if last_ignored_touch_id == touch_id:
        return IgnoreResult(
            streak=max(0, current_streak),
            entered_quiet=quiet_active,
            already_counted=True,
        )
    next_streak = max(0, current_streak) + 1
    newly_entered = (not quiet_active) and next_streak >= limit
    return IgnoreResult(
        streak=next_streak,
        entered_quiet=newly_entered,
        already_counted=False,
    )


def should_skip_reactivation_outbound(*, quiet_active: bool) -> bool:
    """While quiet: no further 節氣 / dormant outbound."""
    return bool(quiet_active)


def outbound_precedence() -> tuple[str, ...]:
    """Documented outbound precedence for QA (Pause → mute → quiet → …)."""
    return (
        "pause",
        "mute",
        "reactivation_quiet",
        "jieqi_eligibility",
        "morning_cooldown",
    )


def contains_banned(text: str) -> bool:
    """Return True when copy contains a banned guilt / urgency fragment."""
    lowered = text.lower()
    for frag in BANNED_FRAGMENTS:
        if frag.isascii():
            if frag.lower() in lowered:
                return True
        elif frag in text:
            return True
    return False


def exit_quiet_on_meaningful_open() -> tuple[int, bool]:
    """Reset counter; clear quiet. Returns (streak, quiet_active) after exit."""
    return 0, False


__all__ = [
    "DEFAULT_IGNORE_THRESHOLD",
    "IGNORE_COUNT_ANALYTICS",
    "IGNORE_WINDOW_HOURS",
    "OPT_OUT_ANALYTICS",
    "PROFILE_STATUS_ZH",
    "QUIET_ENTERED_ANALYTICS",
    "QUIET_EXITED_ANALYTICS",
    "QUIET_NOTICE_ZH",
    "REACTIVATION_TOUCH_TYPES",
    "RESUME_CTA_ZH",
    "IgnoreResult",
    "contains_banned",
    "exit_quiet_on_meaningful_open",
    "is_reactivation_touch",
    "next_streak_after_ignore",
    "outbound_precedence",
    "should_count_delivered_as_ignored",
    "should_skip_reactivation_outbound",
]
