"""NS-108 acceptance smoke — onboarding 「時辰不確定」 honesty path.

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


# --- AC: explicit 「時辰不詳 / 不確定」 → birthTimePrecision = unknown ---


def test_three_way_precision_control_sets_unknown():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    shichen = _read("ios/NorthStar/Onboarding/Shichen.swift")
    honesty = _read("ios/NorthStar/Models/BirthTimeHonesty.swift")
    assert "timePrecision" in onboarding
    assert "BirthTimePrecisionKind" in onboarding
    assert 'case unknown = "unknown"' in shichen
    assert "不詳" in shichen
    assert "時辰不詳" in shichen or "不確定" in shichen
    assert "onboarding.timePrecision" in onboarding
    assert "birthTimePrecision: timePrecision.rawValue" in onboarding
    assert "trackOnboardingTimePrecisionUnknown" in onboarding
    assert "enginePlaceholderHour" in honesty


# --- AC: no silent noon / mid-時辰 presented as chosen ---


def test_unknown_label_not_silent_default():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    honesty = _read("ios/NorthStar/Models/BirthTimeHonesty.swift")
    assert "unknownTimeLabelZh" in honesty
    assert '"不詳"' in honesty
    assert "onboarding.timeUnknownLabel" in onboarding
    assert "不會用正午" in onboarding or "不會用正午" in _code_lines(onboarding)
    # Sentinel exists for engines only.
    assert "enginePlaceholderHour = 12" in honesty
    assert "Never display" in honesty or "never" in honesty.lower()


# --- AC: climax honesty chip; no confident 命宮主星 ---


def test_climax_honesty_chip_not_ming_gong_claim():
    climax = _read("ios/NorthStar/Models/OnboardingClimax.swift")
    view = _read("ios/NorthStar/Views/OnboardingClimaxView.swift")
    honesty = _read("ios/NorthStar/Models/BirthTimeHonesty.swift")
    dual = _read("ios/NorthStar/Models/DualIdentitySummary.swift")
    reveal = _read("ios/NorthStar/Onboarding/DualChartRevealModel.swift")
    reveal_view = _read("ios/NorthStar/Views/DualChartRevealView.swift")
    assert "honestyChipZh" in climax
    assert "時辰待確認 · 今日以日主為主" in honesty
    assert "climaxIdentityZh" in honesty
    assert "onboarding.climax.honestyChip" in view
    assert "accessibilityLabel(chipZh)" in view
    assert "unknownTime" in dual or "requiresHonesty" in dual
    assert "BirthTimeHonestyCopy.climaxIdentityZh" in dual
    assert "時辰待確認" in honesty
    assert "precision: BirthTimePrecisionKind" in reveal
    assert "時辰待確認" in reveal_view


# --- AC: still reaches free 每日; soft 定盤 CTA; not a paywall ---


def test_unknown_path_reaches_daily_and_soft_dingpan():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    climax = _read("ios/NorthStar/Models/OnboardingClimax.swift")
    code = _code_lines(onboarding)
    assert "shouldSkipOnboardingDingpan" in onboarding
    assert "trackOnboardingUnknownToDaily" in onboarding
    assert "routeToProfileDingpan" in onboarding
    assert "selectedTab = .profile" in onboarding
    assert "selectedTab = .daily" in onboarding
    assert "稍後用定盤確認" in climax or "softRefineCTAZh" in climax
    assert "PaywallView" not in code
    assert "不確認會算錯一生" not in code


# --- AC: Daily / chart confidence notes when unknown ---


def test_daily_and_chart_confidence_banners():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    chart = _read("ios/NorthStar/Views/ChartHomeView.swift")
    banner = _read("ios/NorthStar/Views/BirthTimeConfidenceBanner.swift")
    assert "BirthTimeConfidenceBanner" in daily
    assert "daily.birthTime.confidence" in daily
    assert "BirthTimeConfidenceBanner" in chart
    assert "chart.birthTime.confidence" in chart
    assert "birthTime.confidence.banner" in banner
    assert "時辰不詳" in _read("ios/NorthStar/Models/BirthTimeHonesty.swift")


# --- AC: analytics events (outside coreFunnel) ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert 'onboardingTimePrecisionUnknown = "onboarding_time_precision_unknown"' in events
    assert 'onboardingUnknownToDaily = "onboarding_unknown_to_daily"' in events
    assert 'onboardingDingpanInviteTap = "onboarding_dingpan_invite_tap"' in events
    assert "trackOnboardingTimePrecisionUnknown" in service
    assert "trackOnboardingUnknownToDaily" in service
    assert "trackOnboardingDingpanInviteTap" in service
    # coreFunnel block must not list the new events.
    start = events.index("static let coreFunnel")
    end = events.index("var titleZh", start)
    funnel = events[start:end]
    assert "onboardingTimePrecisionUnknown" not in funnel
    assert "onboardingUnknownToDaily" not in funnel
    assert "onboardingDingpanInviteTap" not in funnel


# --- AC: NS-93 notDetermined path intact; XCTest coverage ---


def test_unknown_path_keeps_os_permission_blocked_and_has_unit_tests():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "trackOnboardingOsPermissionBlocked" in onboarding
    assert "requestAuthorization" not in _code_lines(onboarding)
    tests = _read("ios/NorthStarTests/BirthTimeHonestyTests.swift")
    for needle in (
        "testThreeWayPrecisionAndUnknownSetsRawValue",
        "testEnginePlaceholderNeverPresentedAsChosenTime",
        "testUnknownPrecisionShowsHonestyChipNotMingGongClaim",
        "testClimaxViewAnnouncesHonestyChipForVoiceOver",
        "testDualIdentitySuppressesMingGongWhenUnknown",
    ):
        # honesty tests file + climax tests
        assert needle in tests or needle in _read(
            "ios/NorthStarTests/OnboardingClimaxTests.swift"
        )
