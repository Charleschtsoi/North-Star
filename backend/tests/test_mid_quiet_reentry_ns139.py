"""NS-139 acceptance smoke — mid-quiet 「今天就好」 re-entry (~7–13 quiet days).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Extend ReentryPolicy with mid-quiet band [7, 13] configurable ---


def test_reentry_policy_mid_quiet_defaults():
    policy = _read("ios/NorthStar/Models/ReentryPolicy.swift")
    assert "case midQuiet" in policy
    assert "midQuietMinDays = 7" in policy
    assert "midQuietMaxDays = 13" in policy
    assert "longGapDays = 14" in policy
    assert "shortGapDays = WelcomeBackPolicy.defaultQuietDays" in policy
    assert "gapDays >= midQuietMinDays" in policy or "gap >= midQuietMinDays" in policy
    assert "return .midQuiet" in policy
    assert "pendingPauseWelcome" in policy
    assert "return .pauseResume" in policy


def test_mid_quiet_band_between_short_and_long():
    policy = _read("ios/NorthStar/Models/ReentryPolicy.swift")
    # Order: long → mid → short (Pause wins first).
    long_idx = policy.find("return .longGap")
    mid_idx = policy.find("return .midQuiet")
    short_idx = policy.find("return .shortGap")
    assert long_idx != -1 and mid_idx != -1 and short_idx != -1
    assert long_idx < mid_idx < short_idx


# --- AC: Mid-quiet UI — kind welcome; never left-N-days; no catch-up / long-chapter ---


def test_mid_quiet_content_and_sheet():
    model = _read("ios/NorthStar/Models/MidQuietReentry.swift")
    assert "struct MidQuietReentryContent" in model
    assert "enum MidQuietReentryCopy" in model
    assert "歡迎回來。今天的指引在這裡。" in model
    assert "今天就好" in model
    assert "今日指引" in model
    assert "稍後" in model
    assert "bannedFragments" in model
    assert "你已離開" in model
    assert "maxHighlights" not in model
    assert "lastAvailableDayKey" not in model
    # Must not reuse NS-71 long-chapter framing.
    assert "離開多久都沒關係" not in model
    assert "新篇章" in model  # ban list
    assert "new season" in model  # ban list

    sheet = _read("ios/NorthStar/Views/MidQuietReentrySheet.swift")
    assert "struct MidQuietReentrySheet" in sheet
    assert "midQuietReentry.identity" in sheet
    assert "midQuietReentry.welcome" in sheet
    assert "midQuietReentry.todaySummary" in sheet
    assert "midQuietReentry.primaryCTA" in sheet
    assert "midQuietReentry.secondaryCTA" in sheet
    assert "NorthStarPrimaryButtonStyle()" in sheet
    assert "highlights" not in sheet
    assert "lastCard" not in sheet
    assert "northStarCinnabar" not in sheet
    assert "SoftPaywall" not in sheet


def test_wired_on_root_mid_quiet_path():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "MidQuietReentrySheet" in root
    assert "case .midQuiet:" in root
    assert "presentMidQuiet" in root
    assert "trackMidQuietReentryShown" in root
    assert "trackMidQuietReentryContinue" in root
    assert "trackMidQuietReentryDismiss" in root
    assert "showMidQuiet" in root
    assert "navigation.selectedTab = .daily" in root
    assert "SoftPaywall" not in root
    # Pause-resume still wins when pending.
    assert "case .pauseResume:" in root
    assert "pendingPauseWelcome" in root or "showPauseResume" in root


# --- AC: Analytics mid_quiet_reentry_shown / continue / dismiss ---


def test_analytics_events_and_helpers():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case midQuietReentryShown = "mid_quiet_reentry_shown"' in events
    assert 'case midQuietReentryContinue = "mid_quiet_reentry_continue"' in events
    assert 'case midQuietReentryDismiss = "mid_quiet_reentry_dismiss"' in events
    assert 'case .midQuietReentryShown: return "顯示中安靜回歸"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "midQuietReentryShown" not in core_block
    assert "midQuietReentryContinue" not in core_block
    assert "midQuietReentryDismiss" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackMidQuietReentryShown" in service
    assert "func trackMidQuietReentryContinue" in service
    assert "func trackMidQuietReentryDismiss" in service
    assert "band_min" in service
    assert "band_max" in service


# --- AC: Finite once-per-return via WelcomeBackPolicy.markShown ---


def test_finite_once_per_return_uses_mark_shown():
    root = _read("ios/NorthStar/Views/RootView.swift")
    # Mid-quiet path marks shown before present (same finite gate as short/long).
    mid_block = root.split("case .midQuiet:")[1].split("case .shortGap:")[0]
    assert "WelcomeBackPolicy.markShown" in mid_block
    assert "MorningConsecutiveBridge.markReentryClaimed" in mid_block


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/MidQuietReentryTests.swift")
    assert "MidQuietReentryTests" in tests
    assert "testMidQuietDefaultBandSevenToThirteen" in tests
    assert "testConfigurableMidQuietThreshold" in tests
    assert "testOncePerReturnEpisode" in tests
    assert "testPauseEndedPrefersPauseResumeOverMidQuiet" in tests
    assert "testMidQuietContentOmitsCatchUpAndBannedAbsenceCopy" in tests
    assert "testAnalyticsMidQuietShownContinueDismiss" in tests
    assert "testRootViewWiresMidQuietSheetAndOmitsPaywallCatchUp" in tests
    assert "mid_quiet_reentry_shown" in tests
    assert "mid_quiet_reentry_continue" in tests
    assert "mid_quiet_reentry_dismiss" in tests

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "mid_quiet_reentry_shown" in analytics_tests
    assert "testMidQuietReentryAnalyticsHelpers" in analytics_tests

    # Neighbor NS-71 tests acknowledge mid-quiet band.
    long_tests = _read("ios/NorthStarTests/LongGapReentryTests.swift")
    assert ".midQuiet" in long_tests
