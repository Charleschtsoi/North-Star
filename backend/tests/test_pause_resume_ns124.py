"""NS-124 acceptance smoke — post-Pause 「暫停結束」 agency-affirming resume.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: pause_until clear → one-shot show_pause_resume ---


def test_show_pause_resume_flag_and_alias():
    model = _read("ios/NorthStar/Models/GuidancePause.swift")
    assert "showPauseResume" in model
    assert "pendingWelcomeAfterPause" in model
    assert "show_pause_resume" in model
    assert "resumeEarly()" in model
    assert "consumeAutoExpiryIfNeeded" in model
    assert "consumePendingWelcome" in model


# --- AC: Pause resume supersedes NS-65 / NS-71 ---


def test_reentry_policy_pause_resume_band_supersedes_gaps():
    policy = _read("ios/NorthStar/Models/ReentryPolicy.swift")
    assert "case pauseResume" in policy
    assert "pendingPauseWelcome" in policy
    assert "return .pauseResume" in policy
    # Pause flag checked before gap thresholds.
    pause_idx = policy.index("if pendingPauseWelcome")
    long_idx = policy.index("gapDays >= longGapDays")
    assert pause_idx < long_idx


# --- AC: sheet copy + CTA + dismiss; 繁中 primary ---


def test_pause_resume_content_and_sheet():
    model = _read("ios/NorthStar/Models/PauseResume.swift")
    assert "struct PauseResumeContent" in model
    assert "enum PauseResumeCopy" in model
    assert "暫停結束了。今天的指引在這裡" in model
    assert "暫停結束 · 歡迎回來" in model
    assert "今日指引" in model
    assert "稍後" in model
    assert "bannedFragments" in model
    assert "maxHighlights" not in model

    sheet = _read("ios/NorthStar/Views/PauseResumeSheet.swift")
    assert "struct PauseResumeSheet" in sheet
    assert "pauseResume.identity" in sheet
    assert "pauseResume.welcome" in sheet
    assert "pauseResume.todaySummary" in sheet
    assert "pauseResume.primaryCTA" in sheet
    assert "pauseResume.secondaryCTA" in sheet
    assert sheet.count("NorthStarPrimaryButtonStyle()") >= 1
    assert "highlights" not in sheet
    assert "northStarCinnabar" not in sheet
    assert "SoftPaywall" not in sheet


def test_wired_on_root_pause_resume_path():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "PauseResumeSheet" in root
    assert "presentPauseResume" in root
    assert "case .pauseResume:" in root
    assert "trackPauseResumeShown" in root
    assert "trackPauseResumeContinue" in root
    assert "trackPauseResumeDismiss" in root
    assert "navigation.selectedTab = .daily" in root
    assert "!GuidancePauseSettings.isPaused" in root
    assert "republishWidgetAfterPause" in root
    assert "isPaused: false" in root
    assert "SoftPaywall" not in root
    assert "showPauseResume" in root


# --- AC: no shame / FOMO / missed-fate ---


def test_no_shame_or_fomo_copy_on_pause_resume_surfaces():
    model = _read("ios/NorthStar/Models/PauseResume.swift")
    sheet = _read("ios/NorthStar/Views/PauseResumeSheet.swift")
    for fragment in ("斷簽", "破功", "錯過命運", "broken streak", "you missed", "趕緊回來"):
        assert fragment not in sheet
        if fragment in ("broken streak", "you missed"):
            assert fragment in model  # ban list only
        else:
            # Ban list may include the fragment; sheet UI must not.
            assert fragment not in sheet
    assert "暫停結束了" in model
    assert "containsBanned" in model
    for fragment in ("斷簽", "破功", "錯過命運", "再不回來"):
        assert fragment in model


# --- AC: analytics pause_resume_shown / continue / dismiss ---


def test_analytics_events_and_helpers():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case pauseResumeShown = "pause_resume_shown"' in events
    assert 'case pauseResumeContinue = "pause_resume_continue"' in events
    assert 'case pauseResumeDismiss = "pause_resume_dismiss"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "pauseResumeShown" not in core_block
    assert "pauseResumeContinue" not in core_block
    assert "pauseResumeDismiss" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackPauseResumeShown" in service
    assert "func trackPauseResumeContinue" in service
    assert "func trackPauseResumeDismiss" in service

    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "trackPauseResumeShown" in root
    assert "trackPauseResumeContinue" in root
    assert "trackPauseResumeDismiss" in root


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/PauseResumeTests.swift")
    assert "PauseResumeTests" in tests
    assert "testEarlyResumeSetsShowPauseResumeFlag" in tests
    assert "testAutoExpirySetsShowPauseResumeFlag" in tests
    assert "testPauseResumeBandSupersedesGapPolicies" in tests
    assert "testResumeCopyAffirmsAgencyWithoutGuilt" in tests
    assert "testWidgetPublishAfterResumeUsesNormalFace" in tests
    assert "testPauseResumeAnalyticsHelpers" in tests
    assert "testRootViewWiresPauseResumeSheetAndOmitsPaywall" in tests
    assert "pause_resume_shown" in tests
    assert "pause_resume_continue" in tests
    assert "pause_resume_dismiss" in tests

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "testPauseResumeAnalyticsHelpers" in analytics_tests

    # NS-71 companion updated for Pause → pauseResume routing.
    long_gap = _read("ios/NorthStarTests/LongGapReentryTests.swift")
    assert "testPauseEndedPrefersPauseResumeOverLongGap" in long_gap
    assert ".pauseResume" in long_gap
