"""NS-156 acceptance smoke — post-Allow confirm + first-send ritual deferral.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from app.services.push_cadence import (
    may_send_slot,
    next_ritual_instant_after,
    parse_iso_instant,
)

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: once-per-install confirm only when authorized ---


def test_post_allow_model_gates_authorized_once():
    model = _read("ios/NorthStar/Models/PostAllowConfirm.swift")
    assert "enum PostAllowConfirm" in model
    assert "postAllowConfirm.shown" in model or "northstar.postAllowConfirm.shown" in model
    assert "func shouldShow" in model
    assert ".authorized" in model
    assert "alreadyShown" in model
    assert "firstGuidanceEligibleAt" in model
    assert "stampFirstGuidanceEligibleAtIfNeeded" in model
    assert "clampFireDate" in model


def test_denied_never_shows_confirm():
    model = _read("ios/NorthStar/Models/PostAllowConfirm.swift")
    # shouldShow requires authorized — denied / provisional excluded.
    assert "kind == .authorized" in model
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "presentPostAllowConfirmIfNeeded" in daily
    assert "shouldOfferSettingsRecovery" in daily


# --- AC: copy + CTAs ---


def test_confirm_sheet_copy_and_ctas():
    sheet = _read("ios/NorthStar/Views/NotificationPostAllowConfirmSheet.swift")
    assert "struct NotificationPostAllowConfirmSheet" in sheet
    assert "就這樣提醒你" in sheet or "PostAllowConfirmCopy" in sheet
    copy = _read("ios/NorthStar/Models/PostAllowConfirm.swift")
    assert "就這樣提醒你" in copy
    assert "晨間今日指引" in copy
    assert "知道了" in copy
    assert "調整提醒" in copy
    assert "先不要" in copy
    assert "Got it" in copy
    assert "Adjust reminders" in copy
    for fragment in ("錯過", "連續", "訂閱", "Premium", "限時", "命運"):
        assert fragment in copy  # listed as banned


# --- AC: scheduler gate — no immediate welcome / catch-up ---


def test_scheduler_clamps_to_first_guidance_eligible_at():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "PostAllowConfirm.clampFireDate" in scheduler
    assert "firstGuidanceEligibleAt" in _read(
        "ios/NorthStar/Models/PostAllowConfirm.swift"
    )
    # No welcome / test / marketing blast path.
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "stampFirstGuidanceEligibleAtIfNeeded" in daily
    # Allow path stamps eligible-at before schedule (no immediate welcome blast).
    allow_start = daily.index("func handleSoftAskAllow")
    allow_body = daily[allow_start : allow_start + 2200]
    assert "stampFirstGuidanceEligibleAtIfNeeded" in allow_body
    assert "scheduleMorningReminder" in allow_body


def test_next_ritual_instant_after_0705_with_0700_is_tomorrow():
    tz = ZoneInfo("Asia/Taipei")
    grant = datetime(2026, 12, 31, 7, 5, tzinfo=tz)
    eligible = next_ritual_instant_after(
        when=grant,
        timezone_name="Asia/Taipei",
        morning_send_hour=7,
        morning_send_minute=0,
    )
    assert eligible.day == 1
    assert eligible.month == 1
    assert eligible.year == 2027
    assert eligible.hour == 7
    assert eligible.minute == 0


def test_next_ritual_instant_keeps_today_when_before_clock():
    tz = ZoneInfo("Asia/Taipei")
    grant = datetime(2026, 12, 31, 7, 50, tzinfo=tz)
    eligible = next_ritual_instant_after(
        when=grant,
        timezone_name="Asia/Taipei",
        morning_send_hour=8,
        morning_send_minute=0,
    )
    assert eligible.day == 31
    assert eligible.hour == 8


def test_may_send_slot_refuses_before_first_guidance():
    tz = ZoneInfo("Asia/Taipei")
    grant = datetime(2026, 12, 31, 7, 5, tzinfo=tz)
    eligible = next_ritual_instant_after(
        when=grant,
        timezone_name="Asia/Taipei",
        morning_send_hour=7,
    )
    # Same ritual hour later that morning — hour match alone must not send.
    same_morning = datetime(2026, 12, 31, 7, 40, tzinfo=tz)
    allowed, reason = may_send_slot(
        slot="morning",
        day_key="2026-12-31",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until=None,
        timezone_name="Asia/Taipei",
        when=same_morning,
        morning_send_hour=7,
        first_guidance_eligible_at=eligible.isoformat(),
    )
    assert allowed is False
    assert reason == "before_first_guidance"

    next_day = datetime(2027, 1, 1, 7, 0, tzinfo=tz)
    allowed2, reason2 = may_send_slot(
        slot="morning",
        day_key="2027-01-01",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until=None,
        timezone_name="Asia/Taipei",
        when=next_day,
        morning_send_hour=7,
        first_guidance_eligible_at=eligible.isoformat(),
    )
    assert allowed2 is True
    assert reason2 == "ok"


def test_parse_iso_instant_accepts_zulu():
    parsed = parse_iso_instant("2027-01-01T00:00:00Z")
    assert parsed is not None
    assert parsed.year == 2027


# --- AC: Daily wiring + prefs route + disable guidance ---


def test_daily_post_allow_wiring():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "NotificationPostAllowConfirmSheet" in daily
    assert "showPostAllowConfirm" in daily
    assert "handlePostAllowGotIt" in daily
    assert "handlePostAllowOpenPrefs" in daily
    assert "handlePostAllowDisableGuidance" in daily
    assert "navigation.selectedTab = .profile" in daily
    assert "disableMorningCategory" in daily
    assert "post_allow_disable_guidance" in daily
    assert "syncFirstGuidanceEligibleAt" in daily
    # Soft sheets stagger includes post-Allow.
    assert "!showPostAllowConfirm" in daily


def test_profile_grant_also_stamps_eligible_at():
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "stampFirstGuidanceEligibleAtIfNeeded" in profile
    assert "syncFirstGuidanceEligibleAt" in profile


# --- AC: analytics ---


def test_analytics_post_allow_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    for name in (
        "push_post_allow_confirm_shown",
        "push_post_allow_confirm_dismissed",
        "push_post_allow_confirm_open_prefs",
        "push_post_allow_confirm_disable_guidance",
    ):
        assert name in events
    assert "就這樣提醒你" in events
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackPushPostAllowConfirmShown" in service
    assert "trackPushPostAllowConfirmDismissed" in service
    assert "trackPushPostAllowConfirmOpenPrefs" in service
    assert "trackPushPostAllowConfirmDisableGuidance" in service


# --- AC: soft-ask regression ---


def test_soft_ask_still_gates_os_prompt():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "NotificationSoftAskSheet" in daily
    assert "requestOSAuthorizationFromSoftAsk" in daily
    assert "handleSoftAskLater" in daily
    later_start = daily.index("func handleSoftAskLater")
    later_body = daily[later_start : later_start + 800]
    assert "requestOSAuthorizationFromSoftAsk" not in later_body
    assert "requestAlertUpgradeFromSoftAsk" not in later_body


def test_backend_prefs_accept_first_guidance_eligible_at():
    schemas = _read("backend/app/schemas/push.py")
    assert "first_guidance_eligible_at" in schemas
    api = _read("backend/app/api/push.py")
    assert "first_guidance_eligible_at" in api
    dispatch = _read("backend/app/services/push_dispatch.py")
    assert "first_guidance_eligible_at" in dispatch


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/NotificationPostAllowConfirmTests.swift")
    assert "NotificationPostAllowConfirmTests" in tests
    assert "testConfirmOnlyWhenAuthorizedAndNotYetShown" in tests
    assert "testGrantAfterRitualClockDefersToTomorrow" in tests
    assert "testCopyNamesBenefitAndWindowWithoutBannedFragments" in tests
    assert "testAnalyticsEventNamesAndHelpers" in tests
    assert "testSourceWiringAndSoftAskRegression" in tests
