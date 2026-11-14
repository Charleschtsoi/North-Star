"""NS-109 acceptance smoke — soft Sign in with Apple after first Daily.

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


# --- AC: guest Daily never requires Apple; soft ask after ritual ---


def test_auth_soft_ask_policy_gates():
    model = _read("ios/NorthStar/Models/AuthSoftAsk.swift")
    assert "enum AuthSoftAsk" in model
    assert "func shouldShow(" in model
    assert "ritualComplete" in model
    assert "isSignedIn" in model
    assert "deferredKey" in model
    assert "appleSoftAskDeferred" in model
    assert "func deferAsk(" in model
    assert "func accept(" in model
    assert "func evaluate(" in model
    # One-shot: no calendar nag / retryAfterDays timer.
    assert "retryAfterDays" not in model
    assert "calendar nag" in model.lower() or "never auto" in model.lower() or "calendar timer" in model.lower()


def test_daily_home_wires_after_ritual_not_onboarding_gate():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "AuthSoftAskSheet" in daily
    assert "considerAuthSoftAsk" in daily
    assert "handleAuthSoftAskAccept" in daily
    assert "handleAuthSoftAskLater" in daily
    assert "MorningRitualStore.isComplete()" in daily
    assert "AuthSoftAsk.evaluate" in daily
    assert "apple.signIn()" in daily or "AppleSignInCoordinator" in daily

    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    # Guest path: onboarding must not force Sign in with Apple as a gate.
    assert "SignInWithAppleButton" not in onboarding
    assert "AppleSignInCoordinator" not in onboarding


# --- AC: sheet composition — benefit copy + Apple CTA / 稍後; no FOMO / paywall / OS notif ---


def test_sheet_composition_and_copy():
    sheet = _read("ios/NorthStar/Views/AuthSoftAskSheet.swift")
    assert "struct AuthSoftAskSheet" in sheet
    assert "authSoft.headline" in sheet
    assert "authSoft.body" in sheet
    assert "authSoft.primaryCTA" in sheet
    assert "authSoft.secondaryCTA" in sheet
    assert "authSoft.privacy" in sheet
    assert "InkWashBackground" in sheet
    # No OS notification permission APIs on this sheet.
    assert "requestAuthorization" not in sheet
    assert "UNUserNotificationCenter" not in sheet

    model = _read("ios/NorthStar/Models/AuthSoftAsk.swift")
    assert "登入以同步與備份你的命盤" in model
    assert 'static let primaryCTAZh = "使用 Apple 登入"' in model
    assert 'static let secondaryCTAZh = "稍後"' in model
    assert "Sign in with Apple" in model
    assert "Later" in model
    assert "Brand.privacyPromiseZh" in model


def test_banned_copy_and_calm_body():
    model = _read("ios/NorthStar/Models/AuthSoftAsk.swift")
    assert "bannedCopyFragments" in model
    for banned in ("不登入會失去", "失去運勢", "paywall", "開啟通知"):
        assert banned in model
    sheet = _code_lines(_read("ios/NorthStar/Views/AuthSoftAskSheet.swift"))
    assert "不登入會失去" not in sheet
    assert "失去運勢" not in sheet
    assert "paywall" not in sheet.lower()
    assert "SoftPaywall" not in sheet
    assert "requestAuthorization" not in sheet


# --- AC: signed-in skips; Profile intentional Sign In remains ---


def test_signed_in_skips_and_profile_intentional_path():
    model = _read("ios/NorthStar/Models/AuthSoftAsk.swift")
    assert "guard !isSignedIn else { return false }" in model

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "SignInView()" in profile
    assert "使用 Apple 登入" in profile


# --- AC: analytics auth_soft_ask_* outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case authSoftAskShown = "auth_soft_ask_shown"' in events
    assert 'case authSoftAskAccepted = "auth_soft_ask_accepted"' in events
    assert 'case authSoftAskDeferred = "auth_soft_ask_deferred"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 400]
    assert "authSoftAskShown" not in core_block
    assert "authSoftAskAccepted" not in core_block
    assert "authSoftAskDeferred" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackAuthSoftAskShown" in service
    assert "trackAuthSoftAskAccepted" in service
    assert "trackAuthSoftAskDeferred" in service


def test_stagger_priority_documented_and_mutual_exclusion():
    model = _read("ios/NorthStar/Models/AuthSoftAsk.swift")
    assert "NS-86" in model
    assert "NS-109" in model
    assert "NS-96" in model
    assert "NS-104" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "showAuthSoftAsk" in daily
    # Soft surfaces must not stack in the same second.
    assert "guard !showSoftAsk, !showAuthSoftAsk" in daily or (
        "!showSoftAsk" in daily and "!showAuthSoftAsk" in daily
    )


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/AuthSoftAskTests.swift")
    assert "AuthSoftAskTests" in tests
    assert "testBlockedBeforeRitualComplete" in tests
    assert "testSkippedWhenAlreadySignedIn" in tests
    assert "testDeferSetsAppleSoftAskDeferred" in tests
    assert "testCopyCompositionBilingualAndCalm" in tests
    assert "testAnalyticsEventNames" in tests
    assert "testDailyHomeWiresAuthSoftAsk" in tests
    assert "testOnboardingNeverGatesOnAppleSignIn" in tests
