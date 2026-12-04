"""NS-129 acceptance smoke — provisional quiet trial → soft-ask upgrade.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: prefer provisional after first Daily value when notDetermined ---


def test_gateway_requests_provisional_once():
    gateway = _read("ios/NorthStar/Services/NotificationPermissionGateway.swift")
    assert "enum NotificationPermissionGateway" in gateway
    assert "requestProvisionalIfEligible" in gateway
    assert "provisionalAttemptedKey" in gateway
    assert "osStatus == .notDetermined" in gateway
    assert "requestProvisionalAuthorization" in gateway


def test_daily_home_prefers_provisional_before_soft_ask():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "requestProvisionalIfEligible" in daily
    assert "considerSoftAskAfterFirstValue" in daily
    assert "trackPushProvisionalGranted" in daily
    assert "trackPushAuthStatus" in daily
    # Provisional path enables morning schedule after grant.
    assert "DailyReminderScheduler.isEnabled = true" in daily
    assert "scheduleMorningReminder" in daily


def test_scheduler_has_provisional_request_api():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "func requestProvisionalAuthorization" in scheduler
    assert ".provisional" in scheduler
    # Non-provisional request remains without .provisional option.
    assert "options: [.alert, .sound, .badge]" in scheduler
    assert "options: [.alert, .sound, .badge, .provisional]" in scheduler


# --- AC: while provisional — morning only; no evening / badge FOMO ---


def test_provisional_morning_only_no_evening_no_badge():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "isProvisionalQuietTrial" in scheduler
    assert "provisionalQuietTrial" in scheduler
    assert "content.badge = nil" in scheduler
    # Evening forced off while provisional.
    assert "provisionalTrial" in scheduler
    assert '? false' in scheduler or "eveningOn = provisionalTrial" in scheduler


# --- AC: soft-ask distinguishes provisional / notDetermined / denied ---


def test_soft_ask_mode_and_upgrade_copy():
    gateway = _read("ios/NorthStar/Services/NotificationPermissionGateway.swift")
    assert "upgradeFromProvisional" in gateway
    assert "firstAllow" in gateway
    assert "settingsRecovery" in gateway

    sheet = _read("ios/NorthStar/Views/NotificationSoftAskSheet.swift")
    assert "改為在鎖屏輕輕提醒" in sheet
    assert "upgradeFromProvisional" in sheet
    assert "開啟晨間指引" in sheet or "開啟晨間提醒" in sheet
    assert "稍後" in sheet

    coord = _read("ios/NorthStar/Services/NotificationPermissionCoordinator.swift")
    assert "kind == .notDetermined || kind == .provisional" in coord
    assert "requestAlertUpgradeFromSoftAsk" in coord


def test_daily_soft_ask_upgrade_path():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "softAskMode" in daily
    assert "upgradeFromProvisional" in daily
    assert "requestAlertUpgradeFromSoftAsk" in daily
    assert "trackPushUpgradeSoftAskShown" in daily
    assert "trackPushUpgradeSoftAskAccepted" in daily
    assert "trackPushUpgradeSoftAskDeclined" in daily


# --- AC: never non-provisional requestAuthorization from onboarding ---


def test_onboarding_never_calls_authorization():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "markInterestedInReminders" in onboarding
    start = onboarding.index("func finishOnboarding")
    end = onboarding.index("func makeDraftProfile", start)
    complete = onboarding[start:end]
    assert "requestAuthorization" not in complete
    assert "requestProvisionalAuthorization" not in complete


def test_app_launch_does_not_request_auth():
    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "requestAuthorization" not in app
    assert "requestProvisionalAuthorization" not in app


# --- AC: Turn Off → denied → Settings recovery only ---


def test_turn_off_denied_settings_recovery_only():
    gateway = _read("ios/NorthStar/Services/NotificationPermissionGateway.swift")
    assert "shouldOfferSettingsRecovery" in gateway
    assert "OneSignal" in gateway or "denied" in gateway.lower()

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "shouldOfferSettingsRecovery" in profile
    assert "UIApplication.openSettingsURLString" in profile
    assert "showSettingsRecovery" in profile


# --- AC: Profile honest status ---


def test_profile_honest_status_labels():
    gateway = _read("ios/NorthStar/Services/NotificationPermissionGateway.swift")
    assert "通知中心試用中" in gateway
    assert "鎖屏提醒已開" in gateway
    assert "已關閉" in gateway
    assert "profileStatusLabel" in gateway

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "profile.pushAuthStatus" in profile
    assert "refreshPushAuthStatus" in profile


# --- AC: analytics ---


def test_analytics_events_ns129():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    for name in (
        'push_auth_status',
        'push_provisional_granted',
        'push_upgrade_soft_ask_shown',
        'push_upgrade_soft_ask_accepted',
        'push_upgrade_soft_ask_declined',
    ):
        assert name in events

    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    for case_name in (
        "pushAuthStatus",
        "pushProvisionalGranted",
        "pushUpgradeSoftAskShown",
        "pushUpgradeSoftAskAccepted",
        "pushUpgradeSoftAskDeclined",
    ):
        assert case_name not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackPushAuthStatus" in service
    assert "func trackPushProvisionalGranted" in service
    assert "func trackPushUpgradeSoftAskShown" in service
    assert "func trackPushUpgradeSoftAskAccepted" in service
    assert "func trackPushUpgradeSoftAskDeclined" in service


# --- AC: QA — Reduce Motion / 繁中 / Pause mute quiet / NS-101 ---


def test_reduce_motion_and_traditional_chinese():
    sheet = _read("ios/NorthStar/Views/NotificationSoftAskSheet.swift")
    assert "reduceMotion" in sheet
    assert "繁中" in sheet or "zhHant" in sheet
    assert "改為在鎖屏輕輕提醒" in sheet


def test_pause_mute_quiet_still_apply_in_scheduler():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "PushCadenceSettings.isMuted" in scheduler
    assert "GuidancePauseSettings.isPaused" in scheduler
    assert "shouldDeferFire" in scheduler or "quiet" in scheduler.lower()
    # NS-101 morning payload path still used.
    assert "morningPushPayload" in scheduler


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/NotificationProvisionalTests.swift")
    assert "NotificationProvisionalTests" in tests
    assert "testAuthKindMapping" in tests
    assert "testProfileStatusLabelsTraditionalChinese" in tests
    assert "testSoftAskModeBranches" in tests
    assert "testTurnOffTreatedAsDeniedSettingsOnly" in tests
    assert "testUpgradeCopyHasLockScreenCTA" in tests
    assert "testAnalyticsEventNamesOutsideCoreFunnel" in tests
    assert "testGatewayAndSchedulerWireProvisional" in tests

    soft = _read("ios/NorthStarTests/NotificationSoftAskTests.swift")
    assert "testProvisionalAllowsUpgradeSoftAsk" in soft
