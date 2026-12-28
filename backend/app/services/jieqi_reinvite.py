"""NS-152 — Retention 「節氣新氣」 solar-term soft re-invite.

Mirrors iOS ``JieQiReinvitePolicy`` for Linux CI smoke. Eligibility is a quiet
gap (≥7 local days by default) plus a new 節氣 since last ``daily_open``, with
Pause users excluded and ≤1 outbound invite per term.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from typing import Literal
from zoneinfo import ZoneInfo

from engine.calendar.solar_terms import (
    BEIJING_TZ,
    SolarTerm,
    current_solar_term,
    new_solar_term_since,
    term_id,
)

QUIET_DAYS_DEFAULT = 7

ELIGIBLE_ANALYTICS: Literal["jieqi_reinvite_eligible"] = "jieqi_reinvite_eligible"
SHOWN_ANALYTICS: Literal["jieqi_reinvite_shown"] = "jieqi_reinvite_shown"
PUSH_SENT_ANALYTICS: Literal["jieqi_reinvite_push_sent"] = "jieqi_reinvite_push_sent"
OPENED_ANALYTICS: Literal["jieqi_reinvite_opened"] = "jieqi_reinvite_opened"
DISMISSED_ANALYTICS: Literal["jieqi_reinvite_dismissed"] = "jieqi_reinvite_dismissed"

TITLE_ZH = "節氣新氣"
HEADLINE_TEMPLATE_ZH = "{term}到了 · 今日新氣"
CTA_ZH = "今日指引"
CTA_SECONDARY_ZH = "稍後"
PUSH_TITLE_SUFFIX_ZH = "節氣新氣"

BANNED_FRAGMENTS: tuple[str, ...] = (
    "錯過了",
    "離開了",
    "你已離開",
    "斷簽",
    "破功",
    "連續打卡",
    "streak",
    "missed",
    "days away",
    "大凶",
    "化忌入",
    "保證",
    "必賺",
    "解鎖完整",
    "訂閱才能",
    "paywall",
    "FOMO",
    "再不打開",
    "錯過運勢",
)


@dataclass(frozen=True, slots=True)
class JieQiReinviteDecision:
    """Eligibility snapshot for one evaluation (banner and/or push)."""

    eligible: bool
    term: SolarTerm | None
    term_key: str | None
    quiet_days: int
    reason: str


def contains_banned(text: str) -> bool:
    """Return True when copy contains a banned guilt / fear / paywall fragment."""
    lowered = text.lower()
    for frag in BANNED_FRAGMENTS:
        if frag.isascii():
            if frag.lower() in lowered:
                return True
        elif frag in text:
            return True
    return False


def headline_zh(term_name: str) -> str:
    """Build 「{節氣}到了 · 今日新氣」 without absence guilt."""
    name = term_name.strip() or "節氣"
    return HEADLINE_TEMPLATE_ZH.format(term=name)


def calm_line_zh(term_name: str) -> str:
    """One calm life-guidance line naming the term (繁中 primary)."""
    name = term_name.strip() or "節氣"
    return f"{name}換氣——把力氣留給今天就好。"


def parse_day_key(day_key: str) -> date | None:
    """Parse ``YYYY-MM-DD`` into a civil date."""
    try:
        y, m, d = day_key.split("-")
        return date(int(y), int(m), int(d))
    except (ValueError, AttributeError):
        return None


def quiet_days_between(last_open_day: str, today_key: str) -> int | None:
    """Local civil-day gap between last ``daily_open`` and today."""
    last = parse_day_key(last_open_day)
    today = parse_day_key(today_key)
    if last is None or today is None:
        return None
    return (today - last).days


def evaluate(
    *,
    last_open_day_key: str | None,
    today_key: str,
    last_open_at: datetime | None,
    now: datetime | None = None,
    is_paused: bool = False,
    already_invited_term_id: str | None = None,
    quiet_days_threshold: int = QUIET_DAYS_DEFAULT,
    morning_nudge_same_day: bool = False,
    reactivation_quiet_active: bool = False,
) -> JieQiReinviteDecision:
    """Decide whether a 「節氣新氣」 invite may fire.

    Parameters
    ----------
    last_open_day_key:
        Last local ``daily_open`` day key (``YYYY-MM-DD``).
    today_key:
        Today's local day key.
    last_open_at:
        Instant approximating last open (noon local of last open day is fine).
    is_paused:
        NS-70 Pause — excluded until Pause ends.
    already_invited_term_id:
        Prior outbound invite term key (cap ≤1 per 節氣).
    morning_nudge_same_day:
        When True, skip push/outbound stacking with the morning Daily nudge.
    reactivation_quiet_active:
        NS-153 — after ignored re-activation touches, suppress 節氣 outbound.
    """
    instant = now or datetime.now(tz=BEIJING_TZ)
    if is_paused:
        return JieQiReinviteDecision(
            eligible=False,
            term=None,
            term_key=None,
            quiet_days=0,
            reason="paused",
        )
    if reactivation_quiet_active:
        return JieQiReinviteDecision(
            eligible=False,
            term=None,
            term_key=None,
            quiet_days=0,
            reason="reactivation_quiet",
        )
    if not last_open_day_key or last_open_at is None:
        return JieQiReinviteDecision(
            eligible=False,
            term=None,
            term_key=None,
            quiet_days=0,
            reason="no_prior_open",
        )

    gap = quiet_days_between(last_open_day_key, today_key)
    if gap is None or gap < quiet_days_threshold:
        return JieQiReinviteDecision(
            eligible=False,
            term=None,
            term_key=None,
            quiet_days=gap or 0,
            reason="not_quiet",
        )

    crossed = new_solar_term_since(last_open_at, instant)
    if crossed is None:
        return JieQiReinviteDecision(
            eligible=False,
            term=None,
            term_key=None,
            quiet_days=gap,
            reason="same_term",
        )

    key = term_id(crossed)
    if already_invited_term_id == key:
        return JieQiReinviteDecision(
            eligible=False,
            term=crossed,
            term_key=key,
            quiet_days=gap,
            reason="already_invited",
        )

    if morning_nudge_same_day:
        return JieQiReinviteDecision(
            eligible=False,
            term=crossed,
            term_key=key,
            quiet_days=gap,
            reason="morning_nudge_stack",
        )

    return JieQiReinviteDecision(
        eligible=True,
        term=crossed,
        term_key=key,
        quiet_days=gap,
        reason="eligible",
    )


def prefer_jieqi_over_gap_sheet(
    *,
    jieqi_eligible: bool,
    gap_band: str,
) -> bool:
    """When both would apply, prefer 節氣-framed welcome over mid/long gap."""
    if not jieqi_eligible:
        return False
    return gap_band in {"midQuiet", "longGap", "shortGap", "mid_quiet", "long_gap", "short_gap"}


def last_open_noon(day_key: str, tz: ZoneInfo = BEIJING_TZ) -> datetime | None:
    """Helper: noon on ``day_key`` in ``tz`` for term-crossing probes."""
    d = parse_day_key(day_key)
    if d is None:
        return None
    return datetime(d.year, d.month, d.day, 12, 0, tzinfo=tz)


def today_key(now: datetime | None = None, tz: ZoneInfo = BEIJING_TZ) -> str:
    """Local civil day key."""
    instant = now or datetime.now(tz=tz)
    local = instant.astimezone(tz)
    return local.date().isoformat()
