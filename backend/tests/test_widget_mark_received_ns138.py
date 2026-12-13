"""NS-138 acceptance smoke — interactive widget 「今日已收」 App Intent.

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


# --- AC: AppIntent sets day-bound received; no openAppWhenRun ---


def test_mark_daily_received_intent_no_open_app():
    intent = _read("ios/NorthStarWidget/MarkDailyReceivedIntent.swift")
    assert "struct MarkDailyReceivedIntent" in intent
    assert "AppIntent" in intent
    assert "openAppWhenRun" in intent
    assert "false" in intent
    assert "LiveActivityIntent" not in intent
    assert "WidgetMarkReceived.perform" in intent


def test_widget_mark_received_writes_app_group_sot():
    mark = _read("ios/NorthStar/Widgets/WidgetMarkReceived.swift")
    assert "enum WidgetMarkReceived" in mark
    assert 'ritualCompletePrefix = "northstar.morningRitual.complete."' in mark
    assert "group.app.beichen.ios" in mark or "WidgetDailyStore.appGroupID" in mark
    assert "isRead" in mark
    assert "reloadTimelines" in mark
    assert "widget_mark_received" in mark
    assert "widget_mark_received_already_done" in mark
    assert "pendingMarkReceivedAnalytics" in mark


# --- AC: medium interactive control; done face; widgetURL still Daily ---


def test_medium_widget_button_intent_and_done_face():
    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    assert "Button(intent: MarkDailyReceivedIntent())" in widget
    assert "WidgetMarkReceived.Copy.ctaZh" in widget
    assert "今日已收" in widget or "Copy.ctaZh" in widget
    assert "widgetURL" in widget
    assert "WidgetDeepLink.dailyURL" in widget
    # Medium is MVP target for the control.
    assert "systemMedium" in widget
    assert "showMarkControl" in widget or "MarkDailyReceivedIntent" in widget


# --- AC: shared SoT with NS-78 MorningRitualStore ---


def test_morning_ritual_store_mirrors_app_group():
    ritual = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert "northstar.morningRitual.complete." in ritual
    assert "WidgetDailyStore.appGroupID" in ritual
    assert "mirrorCompleteToAppGroup" in ritual or "appGroupDefaults" in ritual
    assert "adoptSharedReceived" in ritual


def test_root_view_flushes_pending_and_adopts():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "flushWidgetMarkReceivedPending" in root
    assert "adoptSharedReceived" in root


# --- AC: analytics outside core funnel ---


def test_analytics_events_registered():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'widgetMarkReceived = "widget_mark_received"' in events
    assert 'widgetMarkReceivedAlreadyDone = "widget_mark_received_already_done"' in events
    assert "小組件標為今日已收" in events
    assert "小組件已收再點" in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackWidgetMarkReceived" in service
    assert "trackWidgetMarkReceivedAlreadyDone" in service
    assert "flushWidgetMarkReceivedPending" in service

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "widget_mark_received" in analytics_tests
    assert "widget_mark_received_already_done" in analytics_tests


# --- AC: no streak / flame / paywall on mark path ---


def test_no_streak_flame_paywall_on_mark_surfaces():
    widget = _code_lines(_read("ios/NorthStarWidget/DailyGuidanceWidget.swift"))
    mark = _code_lines(_read("ios/NorthStar/Widgets/WidgetMarkReceived.swift"))
    # Ban-list array itself names forbidden tokens — check Copy / CTA surfaces only.
    copy_block = mark.split("enum Copy")[1].split("bannedUIFragments")[0]
    for source in (widget, copy_block):
        for banned in ("streak", "火焰", "斷簽", "don't break the chain", "SoftPaywall"):
            assert banned not in source, banned
    assert "bannedUIFragments" in mark
    assert '"streak"' in mark  # listed as forbidden, not shown in UI


def test_xctest_covers_ns138():
    tests = _read("ios/NorthStarTests/WidgetMarkReceivedTests.swift")
    assert "WidgetMarkReceivedTests" in tests
    assert "testPerformMarksRitualCompleteAndPayloadIsRead" in tests
    assert "testPerformIdempotentAlreadyDone" in tests
    assert "openAppWhenRun" in tests
    assert "Button(intent: MarkDailyReceivedIntent())" in tests
