"""NS-86 acceptance smoke — Push soft-ask after first 每日 value.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: never requestAuthorization on cold launch / before first value ---


def test_coordinator_gates_on_first_value_and_not_determined():
    coord = _read("ios/NorthStar/Services/NotificationPermissionCoordinator.swift")
    assert "enum NotificationPermissionCoordinator" in coord
    assert "maxAutomaticShows = 2" in coord
    assert "minSpacingDays = 3" in coord
    assert "hasSeenFirstValue" in coord
    assert "func shouldShowSoftAsk" in coord
    # NS-129 — soft-ask also allowed while provisional (upgrade path).
    assert ".notDetermined" in coord
    assert ".provisional" in coord
    assert "autoShowCount < maxAutomaticShows" in coord
    assert "gap >= minSpacingDays" in coord


def test_onboarding_does_not_burn_os_dialog():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "markInterestedInReminders" in onboarding
    assert "soft-ask owns that" in onboarding
    # finishOnboarding (NS-92 climax exit) must not call the scheduler OS dialog API.
    start = onboarding.index("func finishOnboarding")
    end = onboarding.index("func makeDraftProfile", start)
    complete = onboarding[start:end]
    assert "DailyReminderScheduler.requestAuthorization" not in complete
    assert ".requestAuthorization" not in complete
    assert "requestAuthorization" not in complete


def test_north_star_app_does_not_request_auth_on_launch():
    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "requestAuthorization" not in app


# --- AC: soft-ask UI 繁中 + mock + CTAs ---


def test_soft_ask_sheet_copy_and_ctas():
    sheet = _read("ios/NorthStar/Views/NotificationSoftAskSheet.swift")
    assert "struct NotificationSoftAskSheet" in sheet
    # NS-115 — CTA / promise name morning category 「晨間指引」 (still morning-only Allow).
    assert "開啟晨間指引" in sheet or "開啟晨間提醒" in sheet
    assert "晨間指引" in sheet
    assert "稍後" in sheet
    assert "Later" in sheet
    assert "softAsk.mock" in sheet
    assert "accessibilityReduceMotion" in sheet or "reduceMotion" in sheet
    assert "拒絕" not in sheet.split("secondaryCTA")[1][:200] if "secondaryCTA" in sheet else True
    # Evening never bundled as required for Allow.
    assert "晚間必開" not in sheet
    assert "must enable evening" not in sheet.lower()


def test_banned_fomo_streak_paywall_fragments():
    coord = _read("ios/NorthStar/Services/NotificationPermissionCoordinator.swift")
    assert "bannedCopyFragments" in coord
    for fragment in ("錯過", "連續", "斷簽", "訂閱", "Premium", "限時"):
        assert fragment in coord


# --- AC: Later leaves notDetermined; Allow is only OS path from soft-ask ---


def test_daily_soft_ask_allow_is_only_os_path():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "NotificationSoftAskSheet" in daily
    assert "considerSoftAskAfterFirstValue" in daily
    assert "handleSoftAskAllow" in daily
    assert "handleSoftAskLater" in daily
    assert "requestOSAuthorizationFromSoftAsk" in daily
    assert "markFirstValueSeen" in daily
    # Later path must not call OS authorization.
    later_start = daily.index("func handleSoftAskLater")
    later_body = daily[later_start : later_start + 650]
    assert "DailyReminderScheduler.requestAuthorization" not in later_body
    assert "requestOSAuthorizationFromSoftAsk" not in later_body
    assert "requestAlertUpgradeFromSoftAsk" not in later_body
    assert "never invoke the OS dialog from Later" in later_body


# --- AC: denied → Settings recovery only on intentional Profile toggle ---


def test_profile_settings_recovery_on_denied():
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "UIApplication.openSettingsURLString" in profile
    assert "showSettingsRecovery" in profile
    assert "shouldOfferSettingsRecovery" in profile
    assert "trackSettingsRecoveryOpened" in profile


# --- AC: analytics events ---


def test_analytics_soft_ask_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    for name in (
        'soft_ask_shown',
        'soft_ask_accepted',
        'soft_ask_deferred',
        'os_permission_granted',
        'os_permission_denied',
        'settings_recovery_opened',
    ):
        assert name in events

    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    for case_name in (
        "softAskShown",
        "softAskAccepted",
        "softAskDeferred",
        "osPermissionGranted",
        "osPermissionDenied",
        "settingsRecoveryOpened",
    ):
        assert case_name not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackSoftAskShown" in service
    assert "func trackSoftAskAccepted" in service
    assert "func trackSoftAskDeferred" in service
    assert "func trackOSPermissionResult" in service
    assert "func trackSettingsRecoveryOpened" in service


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/NotificationSoftAskTests.swift")
    assert "NotificationSoftAskTests" in tests
    assert "testSoftAskBlockedBeforeFirstValue" in tests
    assert "testMaxTwoAutomaticShows" in tests
    assert "testMinimumThreeDaySpacing" in tests
    assert "testDeniedBlocksSoftAsk" in tests
    assert "testSoftAskCopyBilingualAndCalm" in tests
    assert "testAnalyticsEventNames" in tests
    assert "testOnboardingDoesNotRequestAuthorizationOnComplete" in tests
    assert "testProfileSettingsRecoveryUsesOpenSettingsURL" in tests
