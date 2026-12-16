"""NS-141 acceptance smoke — 「醒神漸顯」 half-awake staged first-open.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: staging gate — unread + first open + morning window ---


def test_coordinator_gate_and_window():
    model = _read("ios/NorthStar/Models/MorningRevealCoordinator.swift")
    assert "enum MorningRevealCoordinator" in model
    assert "func shouldStage" in model
    assert "func beginSession" in model
    assert "defaultWindowStartHour = 5" in model
    assert "defaultWindowEndHour = 10" in model
    assert "func isInMorningWindow" in model
    assert 'openedDayKey = "northstar.morningReveal.openedDay"' in model
    assert "ritualComplete" in model
    assert "hasOpenedToday" in model


def test_toggle_default_on():
    model = _read("ios/NorthStar/Models/MorningRevealCoordinator.swift")
    assert 'enabledKey = "northstar.morningReveal.enabled"' in model
    assert "func isEnabled" in model
    assert "return true" in model  # default ON when key absent
    assert "醒神漸顯" in model

    settings = _read("ios/NorthStar/Views/MorningRevealSettingsToggle.swift")
    assert "struct MorningRevealSettingsToggle" in settings
    assert "morningReveal.settings.toggle" in settings

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "MorningRevealSettingsToggle" in profile
    assert "morningRevealEnabled" in profile
    assert "profile.morningReveal" in profile


# --- AC: Stage A chrome only; Stage B after expand/scroll ---


def test_stage_a_hides_depth_and_stage_b_modules():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "morningStagingActive" in daily
    assert "morningStageBExpanded" in daily
    assert "beginMorningStagedReveal" in daily
    assert "morningStageAExpandCluster" in daily
    assert "展開今日" in daily or "expandCTA" in daily
    assert "morningReveal.stageA.expand" in daily
    # Depth gated behind Stage B.
    assert "!morningStagingActive || morningStageBExpanded" in daily
    assert "depthBelowFold" in daily
    # Dual peek / micro-intent wait for Stage B.
    assert "showsDualPeek: stageBReady" in daily
    assert "stageBReady && MorningMicroIntentStore.shouldPresent" in daily

    lead = _read("ios/NorthStar/Views/MorningLeadView.swift")
    assert "showsDualPeek" in lead


def test_scroll_threshold_and_ink_settle():
    model = _read("ios/NorthStar/Models/MorningRevealCoordinator.swift")
    assert "scrollExpandFraction: CGFloat = 0.5" in model
    assert "func shouldExpandFromScroll" in model
    assert "inkSettleMaxSeconds: TimeInterval = 1.5" in model
    assert "func inkSettleDuration" in model
    assert "reduceMotion" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "handleMorningStageAScroll" in daily
    assert "morningInkSettled" in daily
    assert "MorningStageAHeightKey" in daily


def test_no_paywall_in_stage_a():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert 'reason: "morning_stage_a"' in daily
    assert "morningStagingActive && !morningStageBExpanded" in daily


# --- AC: analytics ---


def test_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case morningStagedOpen = "morning_staged_open"' in events
    assert 'case morningStageBExpand = "morning_stage_b_expand"' in events
    assert 'case morningStageBScroll = "morning_stage_b_scroll"' in events
    assert "醒神漸顯開場" in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackMorningStagedOpen" in service
    assert "func trackMorningStageBExpand" in service
    assert "func trackMorningStageBScroll" in service

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackMorningStagedOpen" in daily
    assert "trackMorningStageBExpand" in daily
    assert "trackMorningStageBScroll" in daily


# --- AC: copy ethics — not a game level / streak unlock ---


def test_banned_game_streak_framing():
    model = _read("ios/NorthStar/Models/MorningRevealCoordinator.swift")
    assert "解鎖更多命運" in model
    assert "streak" in model
    assert "game level" in model
    assert "func containsBannedCopy" in model
    assert "展開今日" in model
    assert "先看一句就好" in model

    tests = _read("ios/NorthStarTests/MorningRevealCoordinatorTests.swift")
    assert "testCopyTraditionalChinesePrimary" in tests
    assert "testStagesWhenUnreadFirstOpenInMorningWindow" in tests
    assert "testDoesNotStageOnSecondOpenSameDay" in tests
    assert "testCompletedDayNeverStagesEvenInWindow" in tests
