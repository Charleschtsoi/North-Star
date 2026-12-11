"""NS-92 acceptance smoke — onboarding first wow → 今日指引 climax.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Climax shows only identity + agency sentence + primary CTA ---


def test_climax_model_and_view_surface_identity_agency_cta():
    model = _read("ios/NorthStar/Models/OnboardingClimax.swift")
    assert "struct OnboardingClimaxContent" in model
    assert "enum OnboardingClimaxBuilder" in model
    assert 'primaryCTAZhDefault = "看今日指引"' in model
    assert 'primaryCTAEnDefault = "See today\'s guidance"' in model
    assert 'secondaryCTAZhDefault = "稍後再說"' in model
    assert 'dailySource = "onboarding_wow"' in model

    view = _read("ios/NorthStar/Views/OnboardingClimaxView.swift")
    assert "struct OnboardingClimaxView" in view
    assert "onboarding.climax.identity" in view
    assert "onboarding.climax.primary" in view
    assert "onboarding.climax.secondary" in view
    assert "content.agencySentenceZh" in view
    assert "content.agencySentenceEn" in view
    assert "reduceMotion" in view


# --- AC: Primary CTA opens free 每日; never paywall / empty Home / forced friends ---


def test_primary_cta_routes_to_daily_without_paywall_or_friends():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "OnboardingClimaxView" in onboarding
    assert "climaxStep" in onboarding
    assert "advanceToClimax" in onboarding
    assert "routeToDaily: true" in onboarding
    assert "routeToDaily: false" in onboarding
    assert "friendsOutcome" in onboarding
    assert "navigation.selectedTab = .daily" in onboarding
    assert "OnboardingClimaxContent.dailySource" in onboarding

    finish = onboarding.split("func finishOnboarding")[1].split("private func makeDraftProfile")[0]
    assert "SoftPaywall" not in finish
    assert "AddFriends" not in finish
    assert "requestAuthorization" not in finish
    # Avoid broad `paywall` substring (may match comments); hard gate surfaces:
    assert "PaywallView" not in finish
    assert "presentPaywall" not in finish


# --- AC: Secondary quieter; no OS notification / hard paywall on climax ---


def test_climax_screen_has_no_os_dialog_or_hard_paywall():
    view = _read("ios/NorthStar/Views/OnboardingClimaxView.swift")
    assert "requestAuthorization" not in view
    assert "SoftPaywall" not in view
    assert "UNUserNotificationCenter" not in view
    assert "StoreKit" not in view
    assert "onboarding.climax.secondary" in view


# --- AC: Agency / wellness copy; ban 大凶 and marketplace upsells ---


def test_agency_copy_bank_bans_fear_and_upsells():
    model = _read("ios/NorthStar/Models/OnboardingClimax.swift")
    assert "bannedFragments" in model
    for fragment in ("大凶", "大吉", "治病", "死亡", "發財", "開運", "升級解鎖", "朋友都在等你"):
        assert fragment in model
    assert "isCopySafe" in model
    assert "agencyBank" in model


# --- AC: Dual grids optional; reveal hands off to climax ---


def test_reveal_continue_hands_off_to_climax_not_home_dump():
    reveal = _read("ios/NorthStar/Views/DualChartRevealView.swift")
    assert 'return "繼續"' in reveal
    assert "進入北辰" not in reveal

    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    # NS-136 — reveal → dual-lens beat → climax (NS-92); never dump to Home.
    assert "onContinue: { advanceToDualLens() }" in onboarding
    assert "advanceToClimax()" in onboarding
    assert "completeAfterReveal" not in onboarding


# --- Analytics + XCTest companion ---


def test_analytics_and_xctest_companion():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case onboardingWowShown = "onboarding_wow_shown"' in events
    assert 'case onboardingToDailyTap = "onboarding_to_daily_tap"' in events
    assert 'case onboardingWowSkippedSecondary = "onboarding_wow_skipped_secondary"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "onboardingWowShown" not in core_block
    assert "onboardingToDailyTap" not in core_block
    assert "onboardingWowSkippedSecondary" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackOnboardingWowShown" in service
    assert "func trackOnboardingToDailyTap" in service
    assert "func trackOnboardingWowSkippedSecondary" in service

    tests = _read("ios/NorthStarTests/OnboardingClimaxTests.swift")
    assert "OnboardingClimaxTests" in tests
    assert "testClimaxShowsIdentityAgencyAndPrimaryCTALabels" in tests
    assert "testAgencyCopyBansFearAndMarketplaceUpsells" in tests
    assert "testOnboardingViewWiresClimaxStepToDailyWithoutPaywallOrFriends" in tests
    assert "testClimaxViewAccessibilityAndReduceMotionSurface" in tests
    assert "testRevealContinueHandsOffToClimaxNotHome" in tests
    assert "testAnalyticsEventsExistOutsideCoreFunnel" in tests
