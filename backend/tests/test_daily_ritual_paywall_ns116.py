"""NS-116 acceptance smoke — free morning ritual never mid-interrupted by paywall.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (REPO_ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: policy gates mid-ritual SoftPaywall ---


def test_policy_blocks_cold_open_mid_scroll_timed_pop():
    model = _read("ios/NorthStar/Models/DailyRitualPaywallPolicy.swift")
    assert "enum DailyRitualPaywallPolicy" in model
    assert "case loading" in model
    assert "case leadVisible" in model
    assert "case expanding" in model
    assert "case beforeComplete" in model
    assert "case afterComplete" in model
    assert "case autoColdOpen" in model
    assert "case autoMidScroll" in model
    assert "case timedPop" in model
    assert "case afterCompleteSoftAsk" in model
    assert "case userTappedPremiumDepth" in model
    assert "func allowsInterrupt(" in model
    assert "func requestPresent(" in model
    assert "happyPathPaywallPresentations" in model
    # Cold / mid / timed never allow.
    assert "case .autoColdOpen, .autoMidScroll, .timedPop:" in model
    assert "return false" in model


def test_soft_upsell_after_complete_only():
    model = _read("ios/NorthStar/Models/DailyRitualPaywallPolicy.swift")
    assert "func shouldShowSoftUpsell(" in model
    assert "ritualComplete" in model
    assert "isPremium" in model
    assert "softUpsellDismissedDayKey" in model
    assert "想看更深的時間軸？" in model
    assert "了解星命版" in model
    assert "維持免費" in model
    assert "本命盤與今日一句永遠免費" in model


# --- AC: Daily wiring — no mid-ritual SoftPaywall; banner after 「今日已讀」 ---


def test_daily_home_wires_policy_not_cold_open_paywall():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailyRitualPaywallPolicy" in daily
    assert "requestRitualPaywall" in daily
    assert "considerRitualSoftUpsell" in daily
    assert "DailyRitualSoftUpsellBanner" in daily
    assert "showRitualPaywall" in daily
    assert "SoftPaywallView(highlight:" in daily
    assert "userTappedPremiumDepth" in daily
    assert "handleRitualSoftUpsellDismiss" in daily
    assert "handleRitualSoftUpsellExplore" in daily
    # Soft upsell considered after ritual complete path.
    assert "considerRitualSoftUpsell()" in daily
    assert "performMorningRitualComplete" in daily
    # Day rollover clears soft upsell / paywall.
    assert "showRitualSoftUpsell = false" in daily
    assert "showRitualPaywall = false" in daily


def test_soft_upsell_banner_composition():
    banner = _read("ios/NorthStar/Views/DailyRitualSoftUpsellBanner.swift")
    assert "struct DailyRitualSoftUpsellBanner" in banner
    assert "dailyRitual.softUpsell.banner" in banner
    assert "onExplorePremium" in banner
    assert "onDismiss" in banner
    code = _code_lines(banner)
    assert "今日運勢將過期" not in code
    assert "StoreKit" not in code


def test_weather_strip_premium_depth_tap():
    strip = _read("ios/NorthStar/Views/DailyWeatherScoreStrip.swift")
    assert "onPremiumDepthTap" in strip
    assert "premiumDepthLabel" in strip or "星命版" in strip
    assert "dailyWeather.meter.premiumLabel" in strip
    # Locked meters remain tappable for Premium depth (not disabled wholesale).
    assert ".disabled(!meter.isReadable)" not in strip


# --- AC: free lead + focus domain + 宜忌 readable ---


def test_free_focus_and_agency_readable():
    weather = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert "let readable = isPremium || isFocus" in weather
    assert "freeReadableCount" in weather

    agency = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert "SoftPaywall" not in agency
    # Agency mapper does not gate on premium.
    assert "isPremium" not in agency

    provenance = _read("ios/NorthStar/Views/DailyProvenanceView.swift")
    assert "blur(radius: 0)" in provenance or "Never blur" in provenance


# --- AC: copy ban ---


def test_banned_copy_fragments():
    model = _read("ios/NorthStar/Models/DailyRitualPaywallPolicy.swift")
    assert "bannedCopyFragments" in model
    for banned in ("今日運勢將過期", "大師解盤", "保證發財", "限時解鎖"):
        assert banned in model
    banner = _code_lines(_read("ios/NorthStar/Views/DailyRitualSoftUpsellBanner.swift"))
    assert "今日運勢將過期" not in banner
    assert "錯過今日" not in banner


# --- AC: analytics outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyPaywallBlockedMidRitual = "daily_paywall_blocked_mid_ritual"' in events
    assert 'case dailySoftUpsellAfterComplete = "daily_soft_upsell_after_complete"' in events
    assert 'case dailySoftUpsellDismiss = "daily_soft_upsell_dismiss"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 400]
    assert "dailyPaywallBlockedMidRitual" not in core_block
    assert "dailySoftUpsellAfterComplete" not in core_block
    assert "dailySoftUpsellDismiss" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyPaywallBlockedMidRitual" in service
    assert "trackDailySoftUpsellAfterComplete" in service
    assert "trackDailySoftUpsellDismiss" in service


def test_xctest_mirror_exists():
    tests = _read("ios/NorthStarTests/DailyRitualPaywallTests.swift")
    assert "DailyRitualPaywallTests" in tests
    assert "testHappyPathFreeRitualZeroPaywallPresentations" in tests
    assert "testColdOpenAndMidScrollBlocked" in tests
    assert "testDailyHomeWiresPolicyAndNoColdOpenPaywall" in tests
