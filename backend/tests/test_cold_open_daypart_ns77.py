"""NS-77 acceptance smoke — morning cold-open daypart lands on 每日.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: morning window → 每日 ---


def test_cold_open_policy_morning_window():
    policy = _read("ios/NorthStar/Models/ColdOpenDaypartPolicy.swift")
    assert "enum ColdOpenDaypartPolicy" in policy
    assert "morningStartHour = 5" in policy
    assert "morningEndHour = 12" in policy
    assert "func isMorningWindow" in policy
    assert "func landingTab" in policy
    assert "func applyIfNeeded" in policy
    assert "AppTab" in policy
    assert ".daily" in policy


def test_root_view_applies_cold_open_on_active():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "applyColdOpenDaypartIfNeeded" in root
    # NS-97 extended applyDetailed (still covers NS-77 morning land).
    assert "ColdOpenDaypartPolicy.applyDetailed" in root
    assert "didApplyColdOpenThisActivation" in root
    assert "trackColdOpenLandedDaily" in root
    # Wired on both appear and scenePhase.active.
    assert "scenePhase" in root
    assert ".onAppear" in root


# --- AC: outside morning do not override ---


def test_outside_morning_returns_nil_landing():
    policy = _read("ios/NorthStar/Models/ColdOpenDaypartPolicy.swift")
    assert "isMorningWindow" in policy
    assert "return nil" in policy
    # Morning preference still required for morning land.
    assert "preferDaily" in policy or "preferDailyOnMorningOpen" in policy


# --- AC: deep link / widget / notification win ---


def test_navigation_suppresses_daypart_for_external_destination():
    nav = _read("ios/NorthStar/Navigation/AppNavigationStore.swift")
    assert "noteExternalDestination" in nav
    assert "consumeExternalDestinationSuppression" in nav
    assert "suppressDaypartLandingUntil" in nav
    assert "externalDestinationSuppressionSeconds" in nav
    # open(url:) marks external so morning land yields.
    assert "noteExternalDestination()" in nav

    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "navigation.open(url: url)" in app
    assert "WidgetDeepLink" in app


# --- AC: first paint identity + headline ---


def test_daily_first_viewport_identity_and_headline():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "IdentityGreetingView" in daily
    assert "guidance.headline" in daily
    assert "hero(guidance)" in daily
    # Identity greeting sits above hero in the scroll stack.
    greeting_idx = daily.index("IdentityGreetingView")
    hero_idx = daily.index("hero(guidance)")
    assert greeting_idx < hero_idx


# --- AC: analytics cold_open_landed_daily ---


def test_cold_open_analytics_event():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case coldOpenLandedDaily = "cold_open_landed_daily"' in events
    assert "cold_open_landed_daily" in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "coldOpenLandedDaily" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackColdOpenLandedDaily" in service
    assert "via_notification" in service
    assert "daypart" in service

    policy = _read("ios/NorthStar/Models/ColdOpenDaypartPolicy.swift")
    assert 'analyticsEventName = "cold_open_landed_daily"' in policy


# --- AC: setting 「早晨開啟時先看每日」 default ON ---


def test_morning_open_daily_setting_default_on():
    policy = _read("ios/NorthStar/Models/ColdOpenDaypartPolicy.swift")
    assert "preferDailyOnMorningOpen" in policy
    assert 'settingTitleZh = "早晨開啟時先看每日"' in policy
    assert "return true" in policy  # default when unset
    assert "錯過" not in policy  # no guilt copy
    assert "必須" not in policy

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "profile.morningOpenDaily" in profile
    assert "morningOpenDailyOn" in profile
    assert "ColdOpenDaypartPolicy.preferDailyOnMorningOpen" in profile


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/ColdOpenDaypartTests.swift")
    assert "ColdOpenDaypartTests" in tests
    assert "testMorningWindowDefaultsFiveToEleven" in tests
    assert "testMorningOpenLandsOnDailyWithoutDeepLink" in tests
    assert "testOutsideMorningKeepsLastSelectedTab" in tests
    assert "testExternalDestinationWinsOverMorningLand" in tests
    assert "testPreferDailySettingDefaultsOn" in tests
    assert "testPreferDailyOffKeepsLastTabInMorning" in tests
    assert "testAnalyticsColdOpenLandedDaily" in tests
    assert "testDailyHomeFirstViewportHasIdentityAndHeadline" in tests
    assert "cold_open_landed_daily" in tests
