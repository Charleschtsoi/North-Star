"""NS-62 acceptance smoke — WidgetKit glanceable daily guidance.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
WIDGET = ROOT / "ios" / "NorthStarWidget"
TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: WidgetKit small + medium: identity + one-liner ---


def test_widget_extension_supports_small_and_medium():
    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "systemSmall" in widget
    assert "systemMedium" in widget
    assert "DailyGuidanceWidget" in widget
    # NS-110 — face.identity / face.oneLiner (day-bound) supersedes raw displayOneLiner.
    assert "face.identity" in widget or "payload.identity" in widget
    assert "face.oneLiner" in widget or "displayOneLiner" in widget
    assert "壬水 · 紫微天府" in widget or "face.identity" in widget


def test_payload_and_publisher_exist():
    payload = _read("ios/NorthStar/Widgets/WidgetDailyPayload.swift")
    assert "struct WidgetDailyPayload" in payload
    assert "identity" in payload
    assert "oneLiner" in payload
    assert "yiJiHeadline" in payload
    assert "displayOneLiner" in payload

    publisher = _read("ios/NorthStar/Widgets/WidgetDailyPublisher.swift")
    assert "WidgetDailyPublisher" in publisher
    assert "publish(" in publisher
    assert "guidance.headline" in publisher


# --- AC: deep link to daily fortune ---


def test_widget_deep_link_to_daily():
    deep = _read("ios/NorthStar/Widgets/WidgetDeepLink.swift")
    assert "from" in deep
    assert "widget" in deep
    assert "AppTab.daily" in deep
    assert "isWidgetSource" in deep

    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "widgetURL" in widget
    assert "WidgetDeepLink.dailyURL" in widget

    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "WidgetDeepLink.isWidgetSource" in app
    assert "trackWidgetTap" in app


# --- AC: once/day update + graceful stale ---


def test_app_group_store_and_stale_copy():
    store = _read("ios/NorthStar/Widgets/WidgetDailyStore.swift")
    assert "group.app.beichen.ios" in store
    assert "calendarDay" in store
    assert "isFresh" in store

    payload = _read("ios/NorthStar/Widgets/WidgetDailyPayload.swift")
    # NS-110 — waiting copy supersedes NS-62 「資料稍歇」 aliases.
    assert "今日指引準備中" in payload
    assert "waitingTitleZh" in payload or "staleTitleZh" in payload
    # Ethical: no alarming misfortune chrome on the waiting face.
    assert "大凶" not in payload
    assert "惡運" not in payload

    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "WidgetDailyBridge.resolveFace" in widget
    assert "waitingFace" in widget or "waitingTitleZh" in widget
    assert "timelineDates" in widget or "nextMidnight" in widget

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "WidgetDailyPublisher.publish" in daily


def test_app_group_entitlements():
    for rel in (
        "ios/NorthStar/NorthStar.entitlements",
        "ios/NorthStar/NorthStarRelease.entitlements",
        "ios/NorthStarWidget/NorthStarWidget.entitlements",
    ):
        text = _read(rel)
        assert "group.app.beichen.ios" in text
        assert "com.apple.security.application-groups" in text


# --- AC: free/premium score categories ---


def test_score_policy_free_vs_premium():
    policy = _read("ios/NorthStar/Widgets/WidgetScorePolicy.swift")
    assert 'freeVisibleIDs' in policy
    assert '"career"' in policy
    assert "premiumVisibleIDs" in policy
    assert '"love"' in policy
    assert '"energy"' in policy
    assert '"mood"' in policy
    assert "visibleCategories" in policy

    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "WidgetScorePolicy.visibleCategories" in widget
    assert "showsScoreStrip" in widget


# --- AC: analytics widget_tap ---


def test_widget_tap_analytics():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case widgetTap = "widget_tap"' in events
    core = events.split("static let coreFunnel")[1].split("]")[0]
    assert ".widgetTap" not in core

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackWidgetTap" in service
    assert ".widgetTap" in service

    publisher = _read("ios/NorthStar/Widgets/WidgetDailyPublisher.swift")
    assert 'analyticsEventName = "widget_tap"' in publisher


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/WidgetDailyTests.swift")
    assert "testPayloadCarriesIdentityAndOneLiner" in tests
    assert "testWidgetDeepLinkTargetsDailyTab" in tests
    assert "testFreshnessUsesLocalCalendarDay" in tests
    assert "testFreeTierShowsOnlyCareerScore" in tests
    assert "testPremiumTierShowsAllFourScores" in tests
    assert "testWidgetTapAnalyticsEvent" in tests
    assert "widget_tap" in tests


def test_project_yml_wires_widget_extension():
    yml = _read("ios/project.yml")
    assert "NorthStarWidget:" in yml
    assert "app-extension" in yml
    assert "app.beichen.ios.widget" in yml
    assert "WidgetKit.framework" in yml
    assert "- target: NorthStarWidget" in yml


@pytest.mark.parametrize(
    "path",
    [
        IOS / "Widgets" / "WidgetDailyPayload.swift",
        IOS / "Widgets" / "WidgetDailyStore.swift",
        IOS / "Widgets" / "WidgetScorePolicy.swift",
        IOS / "Widgets" / "WidgetDeepLink.swift",
        IOS / "Widgets" / "WidgetDailyPublisher.swift",
        WIDGET / "NorthStarWidgetBundle.swift",
        WIDGET / "DailyGuidanceWidget.swift",
        WIDGET / "Info.plist",
        WIDGET / "NorthStarWidget.entitlements",
        TESTS / "WidgetDailyTests.swift",
        ROOT / "backend" / "tests" / "test_widgets_ns62.py",
    ],
)
def test_ns62_files_exist(path: Path):
    assert path.is_file(), f"missing {path}"
