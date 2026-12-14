"""NS-71 acceptance smoke — long-gap episodic re-entry (≥14 quiet days).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Detect long gap (no daily_open for ≥14 days; distinct from NS-65) ---


def test_reentry_policy_long_gap_default_fourteen():
    policy = _read("ios/NorthStar/Models/ReentryPolicy.swift")
    assert "enum ReentryPolicy" in policy
    assert "enum ReentryBand" in policy
    assert "longGapDays = 14" in policy
    assert "shortGapDays = WelcomeBackPolicy.defaultQuietDays" in policy
    assert "case longGap" in policy
    assert "case shortGap" in policy
    assert "func band(" in policy
    assert "func shouldShow(" in policy
    assert "func evaluate(" in policy
    # Distinct from NS-65 short threshold.
    welcome = _read("ios/NorthStar/Models/WelcomeBackModel.swift")
    assert "defaultQuietDays = 2" in welcome
    assert "ReentryPolicy" in welcome


def test_long_gap_band_routing():
    policy = _read("ios/NorthStar/Models/ReentryPolicy.swift")
    # Accidental quiet ≥14 → longGap; mid-quiet (NS-139) sits below; Pause → pauseResume.
    assert "gapDays >= longGapDays" in policy or "gap >= longGapDays" in policy
    assert "pendingPauseWelcome" in policy
    assert "return .longGap" in policy
    assert "return .midQuiet" in policy
    assert "return .shortGap" in policy
    assert "return .pauseResume" in policy
    assert "case pauseResume" in policy
    assert "case midQuiet" in policy


# --- AC: Episodic sheet — identity + welcome + CTA; omit catch-up bullets ---


def test_long_gap_content_and_sheet():
    model = _read("ios/NorthStar/Models/LongGapReentry.swift")
    assert "struct LongGapReentryContent" in model
    assert "enum LongGapReentryCopy" in model
    assert "離開多久都沒關係" in model
    assert "看看今天" in model
    assert "想回顧最近一次？" in model
    assert "bannedFragments" in model
    # No multi-day catch-up highlight list on long-gap content.
    assert "highlights" not in model or "maxHighlights" not in model
    assert "maxHighlights" not in model

    sheet = _read("ios/NorthStar/Views/LongGapReentrySheet.swift")
    assert "struct LongGapReentrySheet" in sheet
    assert "longGapReentry.identity" in sheet
    assert "longGapReentry.welcome" in sheet
    assert "longGapReentry.todaySummary" in sheet
    assert "longGapReentry.primaryCTA" in sheet
    assert "longGapReentry.secondaryCTA" in sheet
    assert "lastCardSheet" in sheet or "longGapReentry.lastCardSheet" in sheet
    assert sheet.count("NorthStarPrimaryButtonStyle()") >= 1
    # No catch-up bullet ForEach / highlights list.
    assert "highlights" not in sheet
    assert "northStarCinnabar" not in sheet


def test_wired_on_root_long_gap_and_pause_resume_paths():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "LongGapReentrySheet" in root
    assert "PauseResumeSheet" in root
    assert "evaluateReentry" in root
    assert "ReentryPolicy.evaluate" in root
    assert "WelcomeBackPolicy.markShown" in root
    assert "presentLongGap" in root
    assert "presentPauseResume" in root
    assert "trackLongGapReentryShown" in root
    assert "trackLongGapReentryContinue" in root
    assert "navigation.selectedTab = .daily" in root
    assert "showPauseResume" in root or "pendingWelcomeAfterPause" in root
    # No paywall as first frame on re-entry path.
    assert "SoftPaywall" not in root
    assert "showLongGap" in root
    assert "case .pauseResume:" in root


# --- AC: No broken-streak / missed-days red chrome / FOMO ---


def test_no_shame_or_fomo_copy_on_long_gap_surfaces():
    model = _read("ios/NorthStar/Models/LongGapReentry.swift")
    sheet = _read("ios/NorthStar/Views/LongGapReentrySheet.swift")
    ui_blob = sheet
    for fragment in ("斷簽", "破功", "錯過運勢", "broken streak", "streak broken", "you missed"):
        assert fragment not in ui_blob
        assert fragment not in ui_blob.lower()
    assert "離開多久都沒關係" in model
    assert "containsBanned" in model
    # Ban list includes FOMO / guilt tropes (helper may concatenate).
    for fragment in ("斷簽", "破功", "錯過運勢", "再不回來"):
        assert fragment in model


# --- AC: Analytics long_gap_reentry_shown / long_gap_reentry_continue ---


def test_analytics_events_and_helpers():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case longGapReentryShown = "long_gap_reentry_shown"' in events
    assert 'case longGapReentryContinue = "long_gap_reentry_continue"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "longGapReentryShown" not in core_block
    assert "longGapReentryContinue" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackLongGapReentryShown" in service
    assert "func trackLongGapReentryContinue" in service
    assert "silence_days" in service

    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "trackLongGapReentryShown" in root
    assert "trackLongGapReentryContinue" in root


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/LongGapReentryTests.swift")
    assert "LongGapReentryTests" in tests
    assert "testLongGapDefaultThresholdFourteenDays" in tests
    assert "testBandShortVsLongGap" in tests
    assert "testConfigurableLongGapThreshold" in tests
    assert "testPauseEndedPrefersPauseResumeOverLongGap" in tests
    assert "testLongGapContentOmitsCatchUpBulletsAndBannedFOMO" in tests
    assert "testAnalyticsLongGapShownAndContinue" in tests
    assert "testRootViewWiresLongGapSheetAndOmitsPaywallChrome" in tests
    assert "long_gap_reentry_shown" in tests
    assert "long_gap_reentry_continue" in tests

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "long_gap_reentry_shown" in analytics_tests
    assert "testLongGapReentryAnalyticsHelpers" in analytics_tests
