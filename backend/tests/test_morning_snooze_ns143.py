"""NS-143 acceptance smoke — morning 「稍後再看」 calm-window snooze.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from app.services.morning_snooze import (
    ACTION_ZH,
    BANNED_FRAGMENTS,
    DEFAULT_OFFSET_MINUTES,
    DELIVERED_ANALYTICS,
    MORNING_SNOOZE_ACTION,
    REMIND_LATER_ZH,
    SETTINGS_NOTE_ZH,
    TAPPED_ANALYTICS,
    clamp_offset_minutes,
    contains_banned_language,
    next_calm_window,
)
from app.services.push_cadence import QuietHours
from app.services.push_interruption import PASSIVE, PushInterruptionPolicy

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: copy 繁中 — 「稍後再看」 / 「等一下再提醒我」; no FOMO ---


def test_copy_traditional_chinese_no_fomo():
    assert ACTION_ZH == "稍後再看"
    assert REMIND_LATER_ZH == "等一下再提醒我"
    assert "安靜空檔" in SETTINGS_NOTE_ZH or "稍後再看" in SETTINGS_NOTE_ZH
    assert not contains_banned_language(ACTION_ZH)
    assert not contains_banned_language(REMIND_LATER_ZH)
    assert not contains_banned_language(SETTINGS_NOTE_ZH)
    assert contains_banned_language("錯過今天就來不及")
    assert contains_banned_language("再不看就沒了")
    assert "錯過" in BANNED_FRAGMENTS


# --- AC: calm window = max(now+offset, quietHoursEnd, ritualClock) ---


def test_calm_window_max_formula_taipei():
    tz = ZoneInfo("Asia/Taipei")
    quiet = QuietHours(start_hour=22, end_hour=7)

    # 06:30 quiet → max(07:15, 07:00, 08:00) = 08:00 ritual.
    early = datetime(2026, 12, 18, 6, 30, tzinfo=tz)
    result = next_calm_window(
        "Asia/Taipei",
        early,
        offset_minutes=45,
        ritual_hour=8,
        ritual_minute=0,
        quiet=quiet,
    )
    assert result.fire_at is not None
    assert result.ritual_day_key == "2026-12-18"
    local = result.fire_at.astimezone(tz)
    assert local.hour == 8 and local.minute == 0

    # 08:10 past ritual → max(08:55, quietEnd, —) = 08:55.
    late = datetime(2026, 12, 18, 8, 10, tzinfo=tz)
    result2 = next_calm_window(
        "Asia/Taipei",
        late,
        offset_minutes=45,
        ritual_hour=8,
        ritual_minute=0,
        quiet=quiet,
    )
    assert result2.fire_at is not None
    local2 = result2.fire_at.astimezone(tz)
    assert local2.hour == 8 and local2.minute == 55


def test_calm_window_never_overnight_or_when_done():
    tz = ZoneInfo("Asia/Taipei")
    night = datetime(2026, 12, 18, 23, 30, tzinfo=tz)
    overnight = next_calm_window("Asia/Taipei", night, offset_minutes=45)
    assert overnight.fire_at is None
    assert overnight.reason in {"overnight", "quiet_overnight", "not_after_now"}

    morning = datetime(2026, 12, 18, 9, 0, tzinfo=tz)
    done = next_calm_window("Asia/Taipei", morning, ritual_done=True)
    assert done.fire_at is None
    assert done.reason == "ritual_done"

    snoozed = next_calm_window("Asia/Taipei", morning, already_snoozed=True)
    assert snoozed.fire_at is None
    assert snoozed.reason == "already_snoozed"


def test_offset_clamp_and_action_id():
    assert clamp_offset_minutes(None) == DEFAULT_OFFSET_MINUTES
    assert clamp_offset_minutes(10) == 30
    assert clamp_offset_minutes(90) == 60
    assert MORNING_SNOOZE_ACTION == "MORNING_SNOOZE"
    assert TAPPED_ANALYTICS == "push_snooze_tapped"
    assert DELIVERED_ANALYTICS == "push_snooze_delivered"


# --- AC: iOS wiring — category action + scheduler + Passive + Settings ---


def test_ios_morning_snooze_wiring():
    model = _read("ios/NorthStar/Models/MorningSnooze.swift")
    assert "enum MorningSnoozeStore" in model
    assert "func calmWindowFireDate(" in model
    assert "稍後再看" in model
    assert "等一下再提醒我" in model
    assert 'tappedAnalyticsName = "push_snooze_tapped"' in model
    assert 'deliveredAnalyticsName = "push_snooze_delivered"' in model

    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert 'morningSnoozeActionId = "MORNING_SNOOZE"' in settings

    push = _read("ios/NorthStar/Services/PushNotificationService.swift")
    assert "morningSnoozeActionId" in push
    assert "MorningSnoozeCopy.actionZh" in push
    assert "snoozeMorningOnce" in push

    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "snoozeMorningOnce" in scheduler
    assert "isSnoozeFollowUp" in scheduler
    assert "PushInterruptionPolicy.apply" in scheduler

    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "isMorningSnooze" in app
    assert "trackPushSnoozeDelivered" in app

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "profile.pushSnoozeNote" in profile
    assert "MorningSnoozeCopy.settingsNoteZh" in profile

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningSnoozeBanner" in daily
    assert "showMorningSnoozeOffer" in daily

    banner = _read("ios/NorthStar/Views/MorningSnoozeBanner.swift")
    assert "稍後再看" in banner or "MorningSnoozeCopy" in banner


def test_snooze_still_passive_interruption():
    assert (
        PushInterruptionPolicy.level_for(slot="morning", push_type="daily_morning").value
        == PASSIVE
    )
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    # Snooze follow-up path must still apply Passive policy (NS-142).
    assert "isSnoozeFollowUp" in scheduler
    assert scheduler.count("PushInterruptionPolicy.apply") >= 2


def test_analytics_events_registered():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case pushSnoozeTapped = "push_snooze_tapped"' in events
    assert 'case pushSnoozeDelivered = "push_snooze_delivered"' in events
    assert 'case .pushSnoozeTapped: return "稍後再看"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackPushSnoozeTapped(" in service
    assert "func trackPushSnoozeDelivered(" in service


def test_ban_list_not_in_live_ui_copy():
    model = _read("ios/NorthStar/Models/MorningSnooze.swift")
    assert "bannedUIFragments" in model
    assert "再不看就" in model
    assert "錯過" in model
    # Live action / settings strings (before the ban array) stay FOMO-free.
    copy_block = _code_lines(model.split("bannedUIFragments")[0])
    assert "再不看就" not in copy_block
    assert "delayed your destiny" not in copy_block
    assert ACTION_ZH in copy_block
    assert REMIND_LATER_ZH in copy_block
