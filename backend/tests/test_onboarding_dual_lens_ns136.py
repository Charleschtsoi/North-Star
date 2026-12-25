"""NS-136 acceptance smoke — onboarding 「兩種視角」 dual-lens beat.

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


# --- AC: finite post-reveal beat before NS-92 Daily handoff ---


def test_beat_inserted_after_reveal_before_climax():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "OnboardingDualLensView" in onboarding
    assert "dualLensStep" in onboarding
    assert "advanceToDualLens" in onboarding
    assert "onContinue: { advanceToDualLens() }" in onboarding
    assert "totalSteps = 11" in onboarding
    assert "climaxStep = 10" in onboarding
    assert "trackOnboardingDualLensContinued" in onboarding
    assert "advanceToClimax()" in onboarding


# --- AC: copy — 八字 = 時間節奏 / 紫微 = 人生領域; no 大吉大利 ---


def test_dual_lens_copy_jobs_and_tone():
    model = _read("ios/NorthStar/Models/OnboardingDualLens.swift")
    assert "struct OnboardingDualLensContent" in model
    assert "enum OnboardingDualLensBuilder" in model
    assert 'baziJobZhDefault = "八字 · 時間節奏"' in model
    assert 'ziweiJobZhDefault = "紫微 · 人生領域"' in model
    assert 'primaryCTAZhDefault = "看看今日指引"' in model
    assert 'peekBaziZhDefault = "先看八字"' in model
    assert 'peekZiweiZhDefault = "先看紫微"' in model
    assert "bannedFragments" in model
    for fragment in ("大吉大利", "大吉", "必須學會", "才算完整", "治病", "死亡"):
        assert fragment in model


# --- AC: optional peeks return; primary continues; no quiz/XP/streak ---


def test_optional_peeks_and_skippable_primary():
    view = _read("ios/NorthStar/Views/OnboardingDualLensView.swift")
    assert "onboarding.dualLens.peek.bazi" in view
    assert "onboarding.dualLens.peek.ziwei" in view
    assert "onboarding.dualLens.primary" in view
    assert "OnboardingDualLensPeekSheet" in view
    assert "pillars.prefix(4)" in view
    assert "radialPalaceOrder.first" in view
    assert "回到雙視角" in view
    code = _code_lines(view)
    assert "quiz" not in code.lower()
    assert "XP" not in code
    assert "streak" not in code.lower()


# --- AC: no OS notification / Apple / friends / paywall on beat ---


def test_beat_has_no_os_apple_friends_or_paywall():
    view = _read("ios/NorthStar/Views/OnboardingDualLensView.swift")
    code = _code_lines(view)
    assert "requestAuthorization" not in code
    assert "SoftPaywall" not in code
    assert "UNUserNotificationCenter" not in code
    assert "StoreKit" not in code
    assert "SignInWithApple" not in code
    assert "ASAuthorization" not in code
    assert "AddFriends" not in code


# --- AC: Reduce Motion + VoiceOver surface ---


def test_reduce_motion_and_voiceover_labels():
    view = _read("ios/NorthStar/Views/OnboardingDualLensView.swift")
    assert "reduceMotion" in view
    assert "accessibilityLabel" in view
    assert "onboarding.dualLens.bazi" in view
    assert "onboarding.dualLens.ziwei" in view
    assert "onboarding.dualLens.primary" in view


# --- Analytics + XCTest companion ---


def test_analytics_and_xctest_companion():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case onboardingDualLensShown = "onboarding_dual_lens_shown"' in events
    assert 'case onboardingDualLensPeekBazi = "onboarding_dual_lens_peek_bazi"' in events
    assert 'case onboardingDualLensPeekZwds = "onboarding_dual_lens_peek_zwds"' in events
    assert 'case onboardingDualLensContinued = "onboarding_dual_lens_continued"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "onboardingDualLensShown" not in core_block
    assert "onboardingDualLensPeekBazi" not in core_block
    assert "onboardingDualLensPeekZwds" not in core_block
    assert "onboardingDualLensContinued" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackOnboardingDualLensShown" in service
    assert "func trackOnboardingDualLensPeekBazi" in service
    assert "func trackOnboardingDualLensPeekZwds" in service
    assert "func trackOnboardingDualLensContinued" in service

    tests = _read("ios/NorthStarTests/OnboardingDualLensTests.swift")
    assert "OnboardingDualLensTests" in tests
    assert "testDualLensCopyJobsAndPrimaryCTA" in tests
    assert "testCopyBansFearMarketplaceAndMustLearnPressure" in tests
    assert "testOnboardingViewInsertsBeatBeforeClimax" in tests
    assert "testDualLensViewAccessibilityAndReduceMotion" in tests
    assert "testAnalyticsEventsExistOutsideCoreFunnel" in tests
