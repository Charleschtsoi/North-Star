"""NS-65 acceptance smoke — kind welcome-back after quiet daily_open gap.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Detect quiet period (no daily_open for N days, default 2) ---


def test_welcome_back_policy_quiet_period_default_two():
    model = _read("ios/NorthStar/Models/WelcomeBackModel.swift")
    assert "enum WelcomeBackPolicy" in model
    assert "defaultQuietDays = 2" in model
    assert "func isQuietPeriod" in model
    assert "func daysBetween" in model
    assert "lastDailyOpenDayKey" in model
    assert "recordDailyOpen" in model
    assert "yyyy-MM-dd" in model or "%04d-%02d-%02d" in model
    # DST-safe calendar day diff — not raw millisecond day math.
    assert "raw millisecond" in model or "dateComponents([.day]" in model
    assert "dateComponents([.day]" in model or "dateComponents([.day]," in model


def test_daily_open_persisted_from_daily_surface():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "WelcomeBackPolicy.recordDailyOpen" in daily
    assert "trackDailyOpen" in daily


# --- AC: Welcome-back card — today's summary + ≤3 highlights ---


def test_welcome_back_content_and_sheet():
    model = _read("ios/NorthStar/Models/WelcomeBackModel.swift")
    assert "struct WelcomeBackContent" in model
    assert "maxHighlights = 3" in model
    assert "enum WelcomeBackCopy" in model
    assert "func build" in model
    assert "歡迎回來" in model
    assert "看看今天" in model
    assert "沒有進度要追" in model

    sheet = _read("ios/NorthStar/Views/WelcomeBackSheet.swift")
    assert "struct WelcomeBackSheet" in sheet
    assert "todaySummary" in sheet
    assert "highlights" in sheet
    assert "WelcomeBackContent.maxHighlights" in sheet
    assert "welcomeBack.primaryCTA" in sheet
    assert sheet.count("NorthStarPrimaryButtonStyle()") == 1


def test_wired_on_root_once_per_return():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "WelcomeBackSheet" in root
    assert "evaluateReentry" in root
    assert "ReentryPolicy.evaluate" in root
    assert "WelcomeBackPolicy.markShown" in root
    assert "navigation.selectedTab = .daily" in root
    assert "showWelcomeBack" in root


# --- AC: No red broken-streak UI / soft or omitted loss ---


def test_no_shame_streak_copy_on_welcome_back_surfaces():
    model = _read("ios/NorthStar/Models/WelcomeBackModel.swift")
    sheet = _read("ios/NorthStar/Views/WelcomeBackSheet.swift")
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    # UI + user-facing copy tables (exclude concatenated ban fragments in helper).
    ui_blob = sheet + daily
    for fragment in ("斷簽", "破功", "錯過運勢", "broken streak", "streak broken"):
        assert fragment not in ui_blob
        assert fragment not in ui_blob.lower()
    # Build() highlight strings stay kind.
    assert "沒有進度要追" in model
    assert "Nothing owed" in model or "nothing to catch up" in model.lower()
    assert "containsBannedShame" in model
    # NS-78 — Daily drops streak chrome entirely (stronger than quiet-return omit).
    assert "softStreak" not in daily
    assert "連續回來" not in daily
    assert "northStarCinnabar" not in sheet


# --- AC: Analytics welcome_back_shown / welcome_back_continue ---


def test_analytics_events_and_helpers():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case welcomeBackShown = "welcome_back_shown"' in events
    assert 'case welcomeBackContinue = "welcome_back_continue"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "welcomeBackShown" not in core_block
    assert "welcomeBackContinue" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackWelcomeBackShown" in service
    assert "func trackWelcomeBackContinue" in service

    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "trackWelcomeBackShown" in root
    assert "trackWelcomeBackContinue" in root
    assert "case .shortGap" in root or "shortGap" in root


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/WelcomeBackTests.swift")
    assert "WelcomeBackTests" in tests
    assert "testQuietPeriodDefaultThresholdTwoDays" in tests
    assert "testConfigurableQuietDays" in tests
    assert "testWelcomeBackContentMaxThreeHighlightsNoShame" in tests
    assert "testAnalyticsWelcomeBackShownAndContinue" in tests
    assert "testRootViewWiresWelcomeBackSheet" in tests
    assert "welcome_back_shown" in tests
    assert "welcome_back_continue" in tests
    assert "evaluateReentry" in tests

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "welcome_back_shown" in analytics_tests
    assert "testWelcomeBackAnalyticsHelpers" in analytics_tests
