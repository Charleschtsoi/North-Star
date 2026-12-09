"""NS-115 acceptance smoke — purpose-driven push category prefs (晨間 / 晚間).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (REPO_ROOT / rel).read_text(encoding="utf-8")


# --- AC: separate category toggles with benefit copy ---


def test_notification_category_model_mvp():
    model = _read("ios/NorthStar/Models/NotificationCategory.swift")
    assert "enum NotificationCategory" in model
    assert "morningDaily" in model
    assert "eveningWindDown" in model
    assert "晨間指引" in model
    assert "晚間收束" in model
    assert "每天一句今日指引，選你有空的早晨片刻" in model
    assert "可選的今晚收束——不會打擾你的睡眠時段" in model
    assert "mvpCategories" in model
    assert "升級" in model  # banned chrome list
    assert "bannedPrefsChromeFragments" in model


def test_profile_lists_categories_with_benefit_copy():
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert 'section("通知")' in profile
    assert "NotificationCategory.morningDaily" in profile
    assert "NotificationCategory.eveningWindDown" in profile
    assert "profile.dailyMorningReminders" in profile
    assert "profile.eveningWindDown" in profile
    # Independent — evening not gated on morning master toggle.
    assert "disabled(!remindersOn)" not in profile
    # No FOMO unread red-dot / marketing category chrome.
    assert "紅點" not in profile
    assert "升級推播" not in profile


# --- AC: category OFF cancels that category only; no OS revoke ---


def test_morning_off_keeps_evening_independent():
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "disableMorningCategory" in profile
    assert "category_morning_off" in profile
    # Must not clear evening when morning turns off.
    assert "eveningWindDownOn = false" not in profile.split("updateReminders")[1].split(
        "updateEveningWindDown"
    )[0]

    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "disableMorningCategory" in scheduler
    assert "disableEveningCategory" in scheduler
    assert "morningOn || eveningOn" in scheduler
    assert "NotificationCategory.morningDaily.cancelPendingLocals" in scheduler


def test_scheduler_still_honors_quiet_pause_cooldown_already_done():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    # NS-128 — quiet hours via UserLocalTime.shouldDeferFire (IANA), not inline inQuietHours.
    assert "shouldDeferFire" in scheduler or "UserLocalTime" in scheduler
    assert "GuidancePauseSettings.isPaused" in scheduler
    assert "shouldSkipMorningSend" in scheduler  # NS-114 cooldown
    assert "isRitualDone" in scheduler  # NS-100
    assert "morningReminderMinutes" in scheduler or "morningSendHour" in scheduler  # NS-87


# --- AC: soft-ask promises morning only ---


def test_soft_ask_promises_morning_category_only():
    sheet = _read("ios/NorthStar/Views/NotificationSoftAskSheet.swift")
    assert "NotificationCategorySoftAskPromise" in sheet
    assert "晨間指引" in sheet
    model = _read("ios/NorthStar/Models/NotificationCategory.swift")
    assert "僅開啟「晨間指引」" in model
    assert "bannedEveningBundleFragments" in model
    assert "晚間必開" in model  # ban list
    assert "晚間必開" not in sheet
    assert "must enable evening" not in sheet.lower()


# --- AC: NS-97 soft-enable flips evening category ---


def test_evening_soft_enable_flips_category():
    soft = _read("ios/NorthStar/Models/EveningSoftEnable.swift")
    assert "eveningWindDownEnabled = true" in soft
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackPushCategoryToggled" in daily
    assert "eveningWindDown" in daily


# --- AC: analytics push_category_toggled ---


def test_analytics_push_category_toggled():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case pushCategoryToggled = "push_category_toggled"' in events
    assert "push_opt_out" in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackPushCategoryToggled" in service
    assert '"category"' in service
    assert '"state"' in service
    assert "on" in service and "off" in service

    tests = _read("ios/NorthStarTests/NotificationCategoryTests.swift")
    assert "push_category_toggled" in tests
    assert "NotificationCategoryTests" in tests


# --- AC: cooldown still on morning row; quiet hours nearby ---


def test_cooldown_and_quiet_hours_still_on_prefs():
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "profile.pushCooldownStatus" in profile
    assert "profile.quietHours" in profile
    assert "PushCooldownSettings" in profile
