"""NS-150 acceptance smoke — 「排盤中」 dual-engine anticipation wait.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(text: str) -> str:
    """Drop // line comments so ban greps ignore documentation."""
    out: list[str] = []
    for line in text.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("//"):
            continue
        out.append(line)
    return "\n".join(out)


# --- AC: dedicated OnboardingChartBuildingView between confirm and NS-24 ---


def test_dedicated_building_view_between_confirm_and_reveal():
    model = _read("ios/NorthStar/Models/OnboardingChartBuilding.swift")
    view = _read("ios/NorthStar/Views/OnboardingChartBuildingView.swift")
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")

    assert "enum OnboardingChartBuilding" in model
    assert "OnboardingChartBuildingController" in model
    assert "struct OnboardingChartBuildingView" in view
    assert "OnboardingChartBuildingView" in onboarding
    assert "buildingChartsStep" in onboarding
    assert "buildingChartsStep = 7" in onboarding
    assert "revealStep = 8" in onboarding
    assert "totalSteps = 11" in onboarding
    assert "dingpanStepIndex" in onboarding
    # Confirm → building → reveal order.
    assert onboarding.index("buildingChartsStep") < onboarding.index("revealStep = 8")
    assert "beginReveal" in onboarding
    assert "chartBuildingController.start" in onboarding or "chartBuildingController" in onboarding


# --- AC: staged copy max 4 beats; modern/philosophical; no 大凶/FOMO ---


def test_staged_copy_max_four_beats_and_tone():
    model = _read("ios/NorthStar/Models/OnboardingChartBuilding.swift")
    assert "maxBeats = 4" in model
    assert "對齊節氣與四柱" in model
    assert "安頓命宮與主星" in model
    assert "收斂成今日可讀的一句" in model
    assert "還在為你排盤" in model
    assert "排盤中" in model
    code = _code_lines(model)
    for banned in ("大凶", "FOMO", "命運正在載入", "升級解鎖", "streak"):
        # Banned list may mention fragments; surface beats must not use them as copy.
        assert f'zh: "{banned}"' not in code
        assert f'"{banned}"' not in code.split("bannedFragments")[0]


def test_banned_fragments_catalog():
    model = _read("ios/NorthStar/Models/OnboardingChartBuilding.swift")
    assert "bannedFragments" in model
    assert "大凶" in model
    assert "isCopySafe" in model
    assert "cityLineZh" in model
    # Never invent 日主 before compute in wait personalization.
    assert "日主" not in _code_lines(model).split("bannedFragments")[0]


# --- AC: exit driven by engine/API ready — never fixed timer ---


def test_exit_driven_by_ready_signal_not_timer():
    model = _read("ios/NorthStar/Models/OnboardingChartBuilding.swift")
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "timerMayMarkReady" in model
    assert "func timerMayMarkReady() -> Bool { false }" in model or "timerMayMarkReady() -> Bool { false }" in model
    assert "func markReady" in model
    assert "slowThresholdSeconds" in model
    assert "12.0" in model
    assert "finalHoldSeconds" in model
    assert "markReady(reduceMotion:" in onboarding
    assert "markFailed" in onboarding
    # Ready path presents reveal content then advances step.
    assert "revealController.present" in onboarding
    assert "step = revealStep" in onboarding


def test_slow_path_ambient_and_soft_retry():
    model = _read("ios/NorthStar/Models/OnboardingChartBuilding.swift")
    view = _read("ios/NorthStar/Views/OnboardingChartBuildingView.swift")
    assert "shouldEnterAmbient" in model
    assert "case ambient" in model
    assert "ambientZh" in model
    assert "還在為你排盤" in model
    assert "retryZh" in model or "再試一次" in model
    assert "onRetry" in view
    assert "onboarding.chartBuilding.retry" in view


# --- AC: no OS permission / paywall / friends on wait ---


def test_no_os_permission_paywall_friends_on_wait():
    view = _read("ios/NorthStar/Views/OnboardingChartBuildingView.swift")
    code = _code_lines(view)
    for banned in (
        "requestAuthorization",
        "SoftPaywall",
        "SignInWithApple",
        "UNUserNotificationCenter",
        "StoreKit",
        "AddFriends",
    ):
        assert banned not in code


# --- AC: Reduce Motion + VoiceOver ---


def test_reduce_motion_and_voiceover():
    view = _read("ios/NorthStar/Views/OnboardingChartBuildingView.swift")
    model = _read("ios/NorthStar/Models/OnboardingChartBuilding.swift")
    assert "reduceMotion" in view
    assert "TaijiDisk" in view or "staticTaiji" in view
    assert "accessibilityIdentifier" in view
    assert "onboarding.chartBuilding.root" in view
    assert "announcement" in view or "UIAccessibility" in view
    assert "reduceMotionHoldSeconds" in model


# --- AC: analytics ---


def test_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert 'case onboardingChartBuildingShown = "onboarding_chart_building_shown"' in events
    assert 'case onboardingChartBuildingReadyMs = "onboarding_chart_building_ready_ms"' in events
    assert 'case onboardingChartBuildingFailed = "onboarding_chart_building_failed"' in events
    assert "顯示排盤中" in events
    assert "func trackOnboardingChartBuildingShown" in service
    assert "func trackOnboardingChartBuildingReadyMs" in service
    assert "func trackOnboardingChartBuildingFailed" in service
    assert "ready_ms" in service


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/OnboardingChartBuildingTests.swift")
    assert "testMaxFourBeatsModernPhilosophicalCopy" in tests
    assert "testStageTimerNeverMarksReady" in tests
    assert "testControllerExitOnlyAfterMarkReady" in tests
    assert "testOnboardingViewWiresBuildingBeforeReveal" in tests
    assert "testAnalyticsEventsExistOutsideCoreFunnel" in tests
    assert "testBuildingViewReduceMotionAndAccessibility" in tests


def test_ns150_files_exist():
    assert (ROOT / "ios/NorthStar/Models/OnboardingChartBuilding.swift").is_file()
    assert (ROOT / "ios/NorthStar/Views/OnboardingChartBuildingView.swift").is_file()
    assert (ROOT / "ios/NorthStarTests/OnboardingChartBuildingTests.swift").is_file()
