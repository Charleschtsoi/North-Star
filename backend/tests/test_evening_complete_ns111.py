"""NS-111 acceptance smoke — evening 「今晚已收」 finite wind-down close.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: complete via save note OR 「收起今晚」 → 「今晚已收」 ---


def test_complete_store_and_close_cta():
    model = _read("ios/NorthStar/Models/EveningComplete.swift")
    assert "enum EveningCompleteStore" in model
    assert "func markComplete(" in model
    assert "func shouldPresentGlance(" in model
    assert 'completeAnalyticsName = "evening_complete"' in model
    assert "今晚已收" in model
    assert "收起今晚" in model

    card = _read("ios/NorthStar/Views/EveningWindDownCard.swift")
    assert "onCloseTonight" in card
    assert "eveningWindDown.closeTonight" in card
    assert "EveningCompleteCopy" in card


def test_daily_home_wires_glance_after_complete():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "EveningCompleteGlanceView" in daily
    assert "completeEveningWindDown" in daily
    assert "eveningComplete" in daily
    assert 'via: "save_note"' in daily
    assert 'via: "close_tonight"' in daily
    assert "EveningCompleteStore.shouldPresentGlance" in daily
    assert "cancelEveningWindDownTonight" in daily


# --- AC: same calendar night re-open shows completed glance ---


def test_same_night_glance_not_unread_restart():
    view = _read("ios/NorthStar/Views/EveningCompleteGlanceView.swift")
    assert "struct EveningCompleteGlanceView" in view
    assert "eveningComplete.title" in view
    assert "eveningComplete.takeaway" in view
    assert "eveningComplete.soft" in view
    assert "eveningComplete.expandCTA" in view

    model = _read("ios/NorthStar/Models/EveningComplete.swift")
    assert "func cacheTakeaway(" in model
    assert "func resolveTakeaway(" in model
    assert "今晚的收心已放下" in model


# --- AC: notification actions open / snooze once / 今晚略過 ---


def test_evening_notification_exits():
    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert "eveningCategoryId" in settings
    assert "eveningOpenActionId" in settings
    assert "eveningSnoozeActionId" in settings
    assert "eveningSkipActionId" in settings

    push = _read("ios/NorthStar/Services/PushNotificationService.swift")
    assert "eveningCategoryId" in push
    assert "eveningSnoozeActionId" in push
    assert "eveningSkipActionId" in push
    assert "今晚略過" in push or "EveningCompleteCopy.skipActionZh" in push

    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "snoozeEveningWindDownOnce" in scheduler
    assert "skipEveningWindDownTonight" in scheduler
    assert "eveningCategoryId" in scheduler
    assert "cancelEveningWindDownTonight" in scheduler

    model = _read("ios/NorthStar/Models/EveningComplete.swift")
    assert "func snoozeFireDate(" in model
    assert "snoozeMinutes = 45" in model
    assert "func markSkipped(" in model
    assert "func hasSnoozed(" in model


# --- AC: no streak / bad-night / missed-night chrome ---


def test_banned_guilt_copy():
    model = _read("ios/NorthStar/Models/EveningComplete.swift")
    assert "bannedUIFragments" in model
    for banned in ("streak broken", "missed night", "斷簽", "失眠"):
        assert banned in model

    view = _code_lines(_read("ios/NorthStar/Views/EveningCompleteGlanceView.swift"))
    assert "streak" not in view.lower()
    assert "missed" not in view.lower()
    assert "SoftPaywall" not in view


# --- AC: NS-61 daily cap + Pause suppresses evening ---


def test_daily_cap_and_pause():
    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert "hardDailyCap = 2" in settings
    assert "func dailyCap" in settings

    model = _read("ios/NorthStar/Models/EveningComplete.swift")
    assert "func mayDeliverEveningNudge(" in model
    assert "isPaused" in model

    wind = _read("ios/NorthStar/Models/EveningWindDown.swift")
    assert "EveningCompleteStore.mayDeliverEveningNudge" in wind
    assert "isPaused" in wind


# --- AC: analytics evening_complete / snooze / skip / reopen_glance ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case eveningComplete = "evening_complete"' in events
    assert 'case eveningSnooze = "evening_snooze"' in events
    assert 'case eveningSkip = "evening_skip"' in events
    assert 'case eveningReopenGlance = "evening_reopen_glance"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 500]
    assert "eveningComplete" not in core_block
    assert "eveningSnooze" not in core_block
    assert "eveningSkip" not in core_block
    assert "eveningReopenGlance" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackEveningComplete" in service
    assert "trackEveningSnooze" in service
    assert "trackEveningSkip" in service
    assert "trackEveningReopenGlance" in service


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/EveningCompleteTests.swift")
    assert "EveningCompleteTests" in tests
    assert "testMarkCompleteIsDayScopedAndIdempotent" in tests
    assert "testGlancePolicyGates" in tests
    assert "testSnoozeOnceAndSkipSuppressFurtherNudge" in tests
    assert "testPauseSuppressesEveningDelivery" in tests
    assert "testAnalyticsEventNamesAndTrack" in tests
    assert "testDailyHomeWiresEveningCompleteGlance" in tests
