"""NS-113 acceptance smoke — in-app day-bound Daily freshness.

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


# --- AC: day key strategy aligns with NS-110 ---


def test_local_calendar_day_key_aligns_with_widget():
    model = _read("ios/NorthStar/Models/LocalCalendarDay.swift")
    assert "final class LocalCalendarDayStore" in model
    assert "WidgetDailyStore.calendarDay" in model
    assert 'analyticsEventName = "daily_day_rollover"' in model
    assert "case foreground" in model
    assert 'case calendarDayChanged = "calendar_day_changed"' in model
    assert 'case coldOpen = "cold_open"' in model
    assert "func ensureBound(" in model
    assert "func markTodayPayloadReady(" in model
    assert "isAwaitingTodayPayload" in model
    assert "resolveDisplayDayKey" in model


# --- AC: scenePhase + calendar day notifications ---


def test_root_view_binds_on_active_and_calendar_notifications():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "LocalCalendarDayStore" in root
    assert "ensureLocalCalendarDayBound" in root
    assert "scenePhase" in root
    assert ".foreground" in root
    assert ".coldOpen" in root
    assert "NSCalendarDayChanged" in root
    assert "significantTimeChangeNotification" in root

    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "LocalCalendarDayStore" in app
    assert "environmentObject(localCalendarDay)" in app
    assert "trackColdOpenIfNeeded: true" in app


# --- AC: new day resets unread morning path ---


def test_daily_home_rollover_resets_ritual_ui():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "applyDayRolloverRefresh" in daily
    assert "onChange(of: localCalendarDay.boundDay)" in daily
    assert "MorningRitualStore.isComplete()" in daily
    assert "MorningMicroIntentStore.outcome()" in daily
    assert "dailyExpandedFromGlance = false" in daily
    assert "publishBoundDayPayload" in daily
    assert "isAwaitingTodayPayload" in daily
    assert "dailyGuidance(for:" in daily
    # Bound-day guidance — not a once-captured Date() at view init.
    assert "LocalCalendarDayStore.date(fromDayKey:" in daily


# --- AC: deep-link dated vs undated ---


def test_deep_link_day_resolution_contract():
    model = _read("ios/NorthStar/Models/LocalCalendarDay.swift")
    assert "explicitDeepLinkDay" in model
    assert "boundDay" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "consumePendingDailyDay" in daily
    assert "resolveDisplayDayKey" in daily


# --- AC: analytics ---


def test_analytics_daily_day_rollover_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyDayRollover = "daily_day_rollover"' in events
    core = events.split("static let coreFunnel")[1].split("]")[0]
    assert ".dailyDayRollover" not in core

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackDailyDayRollover(trigger: String, dayKey: String)" in service
    assert 'track(.dailyDayRollover' in service


# --- AC: no fear missed-yesterday / no Live Activities ---


def test_no_missed_yesterday_fear_or_live_activities():
    model = _code_lines(_read("ios/NorthStar/Models/LocalCalendarDay.swift"))
    daily = _code_lines(_read("ios/NorthStar/Views/DailyHomeView.swift"))
    root = _code_lines(_read("ios/NorthStar/Views/RootView.swift"))
    for banned in (
        "錯過昨天",
        "you missed yesterday",
        "補簽",
        "ActivityKit",
        "LiveActivity",
    ):
        assert banned not in daily
        assert banned not in root
    # Ban list documents the forbidden chrome; UI must not render those strings.
    assert "錯過昨天" in model
    assert "bannedUIFragments" in model


def test_xctest_covers_ns113_acceptance():
    tests = _read("ios/NorthStarTests/LocalCalendarDayTests.swift")
    assert "LocalCalendarDayTests" in tests
    assert "testDayKeyMatchesWidgetCalendarDay" in tests
    assert "testForegroundRolloverRebindsAndTracks" in tests
    assert "testCalendarDayChangedTrigger" in tests
    assert "testColdOpenTrigger" in tests
    assert "testNewDayDoesNotCarryYesterdayRitualComplete" in tests
    assert "testUndatedOpenMeansBoundToday" in tests
    assert "testExplicitDatedDeepLinkWinsForDestination" in tests
    assert "testAnalyticsOutsideCoreFunnel" in tests
    assert "testNoMissedYesterdayFearCopy" in tests


def test_ns113_files_exist():
    paths = [
        ROOT / "ios" / "NorthStar" / "Models" / "LocalCalendarDay.swift",
        ROOT / "ios" / "NorthStar" / "Views" / "RootView.swift",
        ROOT / "ios" / "NorthStar" / "Views" / "DailyHomeView.swift",
        ROOT / "ios" / "NorthStar" / "NorthStarApp.swift",
        ROOT / "ios" / "NorthStarTests" / "LocalCalendarDayTests.swift",
        ROOT / "backend" / "tests" / "test_daily_day_freshness_ns113.py",
    ]
    for path in paths:
        assert path.is_file(), f"missing {path}"
