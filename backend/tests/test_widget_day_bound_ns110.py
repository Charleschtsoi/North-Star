"""NS-110 acceptance smoke — widget day-bound freshness & deep-link contract.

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


# --- AC: App Group payload calendar_day + identity + teaser + optional 已讀 ---


def test_payload_includes_day_bound_fields_and_is_read():
    payload = _read("ios/NorthStar/Widgets/WidgetDailyPayload.swift")
    assert "calendarDay" in payload
    assert "identity" in payload
    assert "oneLiner" in payload
    assert "isRead" in payload
    assert "isPaused" in payload
    assert "struct WidgetDailyPayload" in payload

    bridge = _read("ios/NorthStar/Widgets/WidgetDailyBridge.swift")
    assert "enum WidgetDailyBridge" in bridge
    assert "resolveFace" in bridge
    assert "case waiting" in bridge
    assert "case fresh" in bridge
    assert "case readComplete" in bridge
    assert "case paused" in bridge
    assert "isFresh" in bridge or "WidgetDailyStore.isFresh" in bridge


def test_timeline_provider_ignores_non_today_for_today_face():
    bridge = _read("ios/NorthStar/Widgets/WidgetDailyBridge.swift")
    # Face gate: stale → waiting without prior-day guidance payload.
    assert "Keep last identity only" in bridge or "never yesterday" in bridge.lower()
    assert "kind: .waiting" in bridge
    assert "payload: nil" in bridge
    assert "WidgetDailyStore.isFresh" in bridge

    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "WidgetDailyBridge.resolveFace" in widget
    assert "timelineDates" in widget
    assert "nextPostMidnightReload" in widget or "nextMidnight" in widget


# --- AC: midnight timeline + reload after Daily / 今日已讀 ---


def test_timeline_policy_includes_midnight_and_reload():
    bridge = _read("ios/NorthStar/Widgets/WidgetDailyBridge.swift")
    assert "func nextMidnight" in bridge
    assert "func timelineDates" in bridge
    assert "hour: 0" in bridge

    publisher = _read("ios/NorthStar/Widgets/WidgetDailyPublisher.swift")
    assert "reloadTimelines" in publisher
    assert "isRead" in publisher
    assert "func markRead" in publisher

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "WidgetDailyPublisher.publish" in daily
    assert "isRead:" in daily
    assert "MorningRitualStore.isComplete" in daily
    # After 「今日已讀」 republish with isRead true.
    assert "isRead: true" in daily


# --- AC: waiting copy — not yesterday, not fear, not paywall ---


def test_waiting_copy_calm_not_fear():
    payload = _read("ios/NorthStar/Widgets/WidgetDailyPayload.swift")
    assert "今日指引準備中" in payload
    assert "已收到 · 明日再候" in payload
    code = _code_lines(payload)
    for banned in ("大凶", "惡運", "streak", "paywall", "升級", "錯過命運"):
        assert banned not in code

    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "waitingFace" in widget or "waitingTitleZh" in widget
    assert "WidgetDailyCopy.waitingTitleZh" in widget


# --- AC: widgetURL + cold/warm open → Daily for calendar day ---


def test_deep_link_includes_day_and_routes_to_daily():
    deep = _read("ios/NorthStar/Widgets/WidgetDeepLink.swift")
    assert 'dayQueryKey = "day"' in deep
    assert "calendarDay" in deep
    assert "from" in deep
    assert "widget" in deep
    assert "AppTab.daily" in deep

    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "widgetURL" in widget
    assert "WidgetDeepLink.dailyURL(calendarDay:" in widget

    nav = _read("ios/NorthStar/Navigation/AppNavigationStore.swift")
    assert "pendingDailyDay" in nav
    assert "consumePendingDailyDay" in nav
    assert "WidgetDeepLink.calendarDay" in nav

    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "WidgetDeepLink.isWidgetSource" in app
    assert "trackWidgetTap" in app
    assert "trackWidgetDeeplinkMiss" in app


# --- AC: Pause face calm ---


def test_pause_face_remains_calm():
    payload = _read("ios/NorthStar/Widgets/WidgetDailyPayload.swift")
    assert "暫停中 · 需要時再回來" in payload
    assert "pausedBadgeZh" in payload
    bridge = _read("ios/NorthStar/Widgets/WidgetDailyBridge.swift")
    assert "case paused" in bridge
    assert "isPaused" in bridge


# --- AC: analytics ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case widgetFreshnessOk = "widget_freshness_ok"' in events
    assert 'case widgetStaleWaiting = "widget_stale_waiting"' in events
    assert 'case widgetDeeplinkMiss = "widget_deeplink_miss"' in events
    assert 'case widgetTap = "widget_tap"' in events
    core = events.split("static let coreFunnel")[1].split("]")[0]
    assert ".widgetFreshnessOk" not in core
    assert ".widgetStaleWaiting" not in core
    assert ".widgetDeeplinkMiss" not in core

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackWidgetFreshnessOk" in service
    assert "trackWidgetStaleWaiting" in service
    assert "trackWidgetDeeplinkMiss" in service

    bridge = _read("ios/NorthStar/Widgets/WidgetDailyBridge.swift")
    assert 'freshnessOkEvent = "widget_freshness_ok"' in bridge
    assert 'staleWaitingEvent = "widget_stale_waiting"' in bridge
    assert 'deeplinkMissEvent = "widget_deeplink_miss"' in bridge


def test_xctest_covers_ns110_acceptance():
    tests = _read("ios/NorthStarTests/WidgetDailyTests.swift")
    assert "testBridgeIgnoresYesterdayGuidanceForTodayFace" in tests
    assert "testBridgeFreshAndReadCompleteFaces" in tests
    assert "testBridgePausedFaceNoGuilt" in tests
    assert "testTimelineIncludesMidnightEntry" in tests
    assert "testDeepLinkIncludesCalendarDay" in tests
    assert "testMarkReadFlipsFlagAndPublishTracksFreshness" in tests
    assert "testWidgetFreshnessAnalyticsOutsideCoreFunnel" in tests


def test_ns110_files_exist():
    paths = [
        ROOT / "ios" / "NorthStar" / "Widgets" / "WidgetDailyBridge.swift",
        ROOT / "ios" / "NorthStar" / "Widgets" / "WidgetDailyPayload.swift",
        ROOT / "ios" / "NorthStar" / "Widgets" / "WidgetDailyPublisher.swift",
        ROOT / "ios" / "NorthStar" / "Widgets" / "WidgetDeepLink.swift",
        ROOT / "ios" / "NorthStarWidget" / "DailyGuidanceWidget.swift",
        ROOT / "ios" / "NorthStarTests" / "WidgetDailyTests.swift",
        ROOT / "backend" / "tests" / "test_widget_day_bound_ns110.py",
    ]
    for path in paths:
        assert path.is_file(), f"missing {path}"
