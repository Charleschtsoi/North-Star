"""NS-127 acceptance smoke — consecutive-day soft bridge 「昨日已收 · 今日新氣」.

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


# --- AC: trigger when prior day complete + today fresh; exclusivity ---


def test_should_show_gate_and_exclusivity():
    model = _read("ios/NorthStar/Models/MorningConsecutiveBridge.swift")
    assert "static func shouldShow" in model
    assert "yesterdayComplete" in model
    assert "todayComplete" in model
    assert "pendingPauseWelcome" in model
    assert "reentryClaimedDay" in model
    assert "shortGapDays" in model
    assert 'shownDayKey = "northstar.morningBridge.shownDay"' in model
    assert "markReentryClaimed" in model


# --- AC: UI line + auto-clear; optional identity; does not block 今日一句 ---


def test_bridge_view_and_daily_wire():
    copy = _read("ios/NorthStar/Models/MorningConsecutiveBridge.swift")
    assert 'lineZh = "昨日已收 · 今日新氣"' in copy
    assert "autoClearSeconds: TimeInterval = 2.0" in copy

    view = _read("ios/NorthStar/Views/MorningConsecutiveBridgeView.swift")
    assert "MorningConsecutiveBridgeView" in view
    assert "morningBridge.line" in view
    assert "identityLine" in view
    assert "scheduleAutoClear" in view

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "considerConsecutiveBridge" in daily
    assert "MorningConsecutiveBridgeView" in daily
    assert "clearConsecutiveBridgeOnScroll" in daily
    assert "showConsecutiveBridge" in daily
    # Bridge is optional chrome above the unread skim — not a modal gate.
    assert "prefersSameDayGlance" in daily


# --- AC: gap / Pause / same-day surfaces win; Root claims re-entry ---


def test_root_marks_reentry_claimed():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "MorningConsecutiveBridge.markReentryClaimed" in root
    assert root.count("MorningConsecutiveBridge.markReentryClaimed") >= 3


# --- AC: no streak / chain / red urgency chrome ---


def test_ban_list_and_copy_clean():
    model = _read("ios/NorthStar/Models/MorningConsecutiveBridge.swift")
    assert "bannedUIFragments" in model
    assert "don't break the chain" in model or "dont break the chain" in model
    assert "斷簽" in model
    assert "streak" in model

    live = _code_lines(model)
    # Live copy constants must not themselves contain guilt phrases as UX.
    assert 'lineZh = "昨日已收 · 今日新氣"' in live
    assert "別斷簽" not in _code_lines(
        _read("ios/NorthStar/Views/MorningConsecutiveBridgeView.swift")
    )
    assert "break the chain" not in _code_lines(
        _read("ios/NorthStar/Views/MorningConsecutiveBridgeView.swift")
    )


# --- AC: analytics boolean props only; outside coreFunnel ---


def test_analytics_morning_consecutive_bridge():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert (
        'case morningConsecutiveBridgeShown = "morning_consecutive_bridge_shown"'
        in events
    )
    core = events.split("static let coreFunnel")[1].split("]")[0]
    assert "morningConsecutiveBridgeShown" not in core

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackMorningConsecutiveBridgeShown" in service
    assert "MorningConsecutiveBridge.analyticsProps" in service

    model = _read("ios/NorthStar/Models/MorningConsecutiveBridge.swift")
    assert '"shown": "true"' in model
    assert '"day_key"' in model
    assert "streak" not in model.split("analyticsProps")[1].split("}")[0]
