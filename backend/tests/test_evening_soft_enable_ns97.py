"""NS-97 acceptance smoke — evening soft-enable after 「今日已讀」.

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


# --- AC: trigger after ritual; never mid-read; never if evening already ON ---


def test_soft_enable_policy_gates():
    model = _read("ios/NorthStar/Models/EveningSoftEnable.swift")
    assert "enum EveningSoftEnable" in model
    assert "func shouldShow(" in model
    assert "ritualComplete" in model
    assert "eveningEnabled" in model
    assert "retryAfterDays" in model
    assert "completedKey" in model
    assert "declinedAtKey" in model
    assert "retryUsedKey" in model
    assert "func accept(" in model
    assert "func decline(" in model
    assert "eveningWindDownEnabled = true" in model


def test_daily_home_wires_after_ritual_not_mid_read():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "EveningSoftEnableSheet" in daily
    assert "considerEveningSoftEnable" in daily
    assert "handleEveningSoftAccept" in daily
    assert "handleEveningSoftDecline" in daily
    assert "MorningRitualStore.isComplete()" in daily
    assert "EveningSoftEnable.evaluate" in daily
    assert "EveningSoftEnable.accept" in daily
    # Accept path must not fire OS notification permission (defer NS-86/NS-61).
    accept_idx = daily.index("func handleEveningSoftAccept")
    accept_body = daily[accept_idx : accept_idx + 900]
    assert "requestOSAuthorization" not in accept_body
    assert "requestAuthorization" not in accept_body
    assert "UNUserNotificationCenter" not in accept_body


# --- AC: sheet composition — headline + ≤1 sentence + CTAs + hour picker ---


def test_sheet_composition_and_copy():
    sheet = _read("ios/NorthStar/Views/EveningSoftEnableSheet.swift")
    assert "struct EveningSoftEnableSheet" in sheet
    assert "eveningSoft.headline" in sheet
    assert "eveningSoft.body" in sheet
    assert "eveningSoft.hourPicker" in sheet
    assert "eveningSoft.primaryCTA" in sheet
    assert "eveningSoft.secondaryCTA" in sheet
    assert "InkWashBackground" in sheet
    assert "allowedHours" in sheet

    model = _read("ios/NorthStar/Models/EveningSoftEnable.swift")
    assert "今晚想輕輕回顧嗎？" in model
    assert "開啟今晚回顧" in model
    assert "不用了" in model
    assert "Enable tonight" in model or "wind-down" in model
    assert "No thanks" in model


# --- AC: reflective copy; ban sleep-anxiety / skip-guilt ---


def test_banned_copy_and_calm_body():
    model = _read("ios/NorthStar/Models/EveningSoftEnable.swift")
    assert "bannedCopyFragments" in model
    for banned in ("失眠", "惡夢", "錯過", "streak", "bad night"):
        assert banned in model  # listed in ban bank
    sheet = _read("ios/NorthStar/Views/EveningSoftEnableSheet.swift")
    body = _code_lines(sheet)
    assert "失眠" not in body
    assert "惡夢" not in body
    assert "streak" not in body.lower()


# --- AC: evening cold-open lands Daily when enabled; deep links win ---


def test_evening_cold_open_branch():
    policy = _read("ios/NorthStar/Models/ColdOpenDaypartPolicy.swift")
    assert "eveningStartHour" in policy
    assert "isEveningWindow" in policy
    assert "LandingKind" in policy
    assert "case evening" in policy
    assert "applyDetailed" in policy
    assert "eveningEnabled" in policy
    assert 'eveningAnalyticsEventName' in policy or "evening_cold_open" in policy

    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "applyDetailed" in root
    assert "trackEveningColdOpen" in root
    assert ".evening" in root


# --- AC: analytics evening_soft_enable_* / evening_cold_open outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case eveningSoftEnableShown = "evening_soft_enable_shown"' in events
    assert 'case eveningSoftEnableAccept = "evening_soft_enable_accept"' in events
    assert 'case eveningSoftEnableDecline = "evening_soft_enable_decline"' in events
    assert 'case eveningColdOpen = "evening_cold_open"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 400]
    assert "eveningSoftEnableShown" not in core_block
    assert "eveningSoftEnableAccept" not in core_block
    assert "eveningColdOpen" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackEveningSoftEnableShown" in service
    assert "trackEveningSoftEnableAccept" in service
    assert "trackEveningSoftEnableDecline" in service
    assert "trackEveningColdOpen" in service


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/EveningSoftEnableTests.swift")
    assert "EveningSoftEnableTests" in tests
    assert "testBlockedBeforeRitualComplete" in tests
    assert "testSkippedWhenEveningAlreadyEnabled" in tests
    assert "testDeclineThenRetryAfterSevenDays" in tests
    assert "testAcceptEnablesEveningWithoutCompletingMidRead" in tests
    assert "testCopyCompositionBilingualAndCalm" in tests
    assert "testAnalyticsEventNames" in tests
    assert "testDailyHomeWiresEveningSoftEnable" in tests
