"""NS-125 acceptance smoke — widget glance-mode preference (face picker).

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


# --- AC: Settings control with exactly three modes; default 「今日一句」 ---


def test_three_modes_default_today_line():
    mode = _read("ios/NorthStar/Widgets/WidgetGlanceMode.swift")
    assert "enum WidgetGlanceMode" in mode
    assert 'case todayLine = "today_line"' in mode
    assert 'case identity = "identity"' in mode
    assert 'case readPrefer = "read_prefer"' in mode
    assert "static let `default`: WidgetGlanceMode = .todayLine" in mode
    assert "今日一句" in mode
    assert "日主·命宮" in mode
    assert "已收到優先" in mode
    assert "Today's line" in mode
    assert "Day Master · Life Palace" in mode

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "widgetGlanceMode" in profile
    assert "WidgetGlanceMode.allCases" in profile
    assert "小工具" in profile
    assert "WidgetDailyPublisher.setGlanceMode" in profile
    assert "SoftPaywall" not in profile.split("小工具")[1].split('section("訂閱")')[0]


# --- AC: App Group payload includes glance_mode + NS-110 fields ---


def test_payload_includes_glance_mode_snake_key():
    payload = _read("ios/NorthStar/Widgets/WidgetDailyPayload.swift")
    assert 'case glanceMode = "glance_mode"' in payload
    assert "var glanceMode: WidgetGlanceMode" in payload
    assert "calendarDay" in payload
    assert "isRead" in payload
    assert "isPaused" in payload

    store = _read("ios/NorthStar/Widgets/WidgetDailyStore.swift")
    assert "northstar.widget.dailyPayload" in store
    mode = _read("ios/NorthStar/Widgets/WidgetGlanceMode.swift")
    assert 'storageKey = "northstar.widget.glanceMode"' in mode


# --- AC: readPrefer + identity + Pause wins ---


def test_bridge_mode_matrix_and_pause_wins():
    bridge = _read("ios/NorthStar/Widgets/WidgetDailyBridge.swift")
    assert "case identityOnly" in bridge
    assert "faceForMode" in bridge
    assert "case .todayLine:" in bridge
    assert "case .identity:" in bridge
    assert "case .readPrefer:" in bridge
    assert "Pause face still wins" in bridge or "isPaused" in bridge
    # Pause checked before glance mode.
    pause_idx = bridge.index("if payload.isPaused")
    mode_idx = bridge.index("faceForMode")
    assert pause_idx < mode_idx

    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "identityFace" in widget
    assert "case .identityOnly:" in widget
    assert "WidgetDeepLink.dailyURL(calendarDay:" in widget


def test_publisher_stamps_mode_and_reloads():
    publisher = _read("ios/NorthStar/Widgets/WidgetDailyPublisher.swift")
    assert "func setGlanceMode" in publisher
    assert "glanceMode: mode" in publisher
    assert "reloadTimelines" in publisher
    assert "trackWidgetGlanceModeSet" in publisher
    assert "trackWidgetFaceRendered" in publisher


# --- AC: analytics outside coreFunnel ---


def test_analytics_glance_mode_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case widgetGlanceModeSet = "widget_glance_mode_set"' in events
    assert 'case widgetFaceRendered = "widget_face_rendered"' in events
    core = events.split("static let coreFunnel")[1].split("]")[0]
    assert ".widgetGlanceModeSet" not in core
    assert ".widgetFaceRendered" not in core

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackWidgetGlanceModeSet" in service
    assert "func trackWidgetFaceRendered" in service


# --- AC: 水墨; no streak / unread FOMO / casino ---


def test_no_streak_or_fear_chrome_on_glance_surfaces():
    mode = _code_lines(_read("ios/NorthStar/Widgets/WidgetGlanceMode.swift"))
    widget = _code_lines(_read("ios/NorthStarWidget/DailyGuidanceWidget.swift"))
    profile_widget = _code_lines(_read("ios/NorthStar/Views/ProfileView.swift")).split("小工具")[1].split(
        'section("訂閱")'
    )[0]
    for fragment in ("大凶", "惡運", "錯過命運", "破功", "升級", "SoftPaywall"):
        assert fragment not in mode
        assert fragment not in widget
        assert fragment not in profile_widget


def test_xctest_covers_mode_matrix():
    tests = _read("ios/NorthStarTests/WidgetGlanceModeTests.swift")
    assert "testTodayLineShowsTeaserEvenWhenRead" in tests
    assert "testIdentityOnlyOmitsGuidanceParagraph" in tests
    assert "testReadPreferShowsCompleteWhenReadElseTeaser" in tests
    assert "testPauseWinsOverGlanceMode" in tests
    assert "testProfileWiresGlancePicker" in tests
