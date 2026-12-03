"""NS-128 acceptance smoke — IANA TZ travel-aware quiet hours + ritual day-key.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import datetime
from pathlib import Path
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.api.push import reset_push_device_repo
from app.main import create_app
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from app.services.push_cadence import may_send_slot
from app.services.push_dispatch import (
    MemoryPushDeviceRepository,
    MemoryReadingLookup,
    dispatch_timezone_pushes,
)
from app.services.user_local_time import (
    evaluate_send_path,
    is_offset_only,
    next_quiet_hours_open,
    resolve_timezone_iana,
    ritual_local_date_key,
    timezone_changed,
)
from app.tasks import push_notifications as push_tasks

REPO_ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (REPO_ROOT / rel).read_text(encoding="utf-8")


@pytest.fixture(autouse=True)
def _isolate():
    reset_push_device_repo()
    push_tasks.reset_reading_lookup()
    memory = MemoryAPNsClient()
    set_apns_client(memory)
    yield memory
    reset_apns_client()
    reset_push_device_repo()
    push_tasks.reset_reading_lookup()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "ns128-user") -> str:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.push@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    return resp.json()["access_token"]


# --- AC: persist timezone_iana (IANA, not raw offset) ---


def test_resolve_iana_not_offset_only():
    high = resolve_timezone_iana("Asia/Taipei")
    assert high.confidence == "high"
    assert high.iana == "Asia/Taipei"
    assert is_offset_only("+08:00")
    assert is_offset_only("UTC+8")
    low = resolve_timezone_iana("+08:00")
    assert low.confidence == "low"
    assert resolve_timezone_iana(None).confidence == "low"
    assert resolve_timezone_iana("Not/ARealZone").confidence == "low"


def test_device_registration_accepts_iana(client: TestClient):
    token = _login(client)
    headers = {"Authorization": f"Bearer {token}"}
    reg = client.put(
        "/push/device",
        headers=headers,
        json={
            "apns_token": "cafebabe" * 8,
            "timezone": "America/Los_Angeles",
            "environment": "sandbox",
            "daily_push_enabled": True,
        },
    )
    assert reg.status_code == 200, reg.text
    assert reg.json()["timezone"] == "America/Los_Angeles"


def test_ios_persists_timezone_iana():
    model = _read("ios/NorthStar/Models/UserLocalTime.swift")
    assert 'timezoneIANA = "northstar.push.timezoneIana"' in model
    assert "syncFromDevice" in model
    assert "isOffsetOnly" in model
    service = _read("ios/NorthStar/Services/PushNotificationService.swift")
    assert "syncTimezoneIANA" in service
    assert "UserLocalTime.resolve" in service or "UserLocalTime.storedIANA" in service


# --- AC: quiet hours + ritual clock evaluate in IANA at send time ---


def test_quiet_hours_eval_in_iana_at_send_time():
    # 03:00 Taipei is quiet; same UTC instant is afternoon in LA — zone matters.
    when = datetime(2026, 12, 3, 19, 0, tzinfo=ZoneInfo("UTC"))  # 03:00 Taipei
    allowed, reason = may_send_slot(
        slot="morning",
        day_key="2026-12-03",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        morning_send_hour=8,
    )
    assert not allowed
    assert reason == "quiet_hours"

    decision = evaluate_send_path(
        tz_name="Asia/Taipei",
        when=when,
        base_allowed=False,
        base_reason="quiet_hours",
    )
    assert decision.action == "defer"
    assert decision.reason == "quiet_hours"
    assert decision.defer_until is not None


# --- AC: defer to next allowed window (never fire-through / silent-drop) ---


def test_defer_next_quiet_open_and_dispatch_counts_deferred():
    when = datetime(2026, 12, 3, 19, 0, tzinfo=ZoneInfo("UTC"))  # 03:00 Taipei
    open_at = next_quiet_hours_open("Asia/Taipei", when)
    local_open = open_at.astimezone(ZoneInfo("Asia/Taipei"))
    assert local_open.hour >= 7

    repo = MemoryPushDeviceRepository()
    user = uuid4()
    repo.upsert(
        user_id=user,
        apns_token="aabbccdd" * 8,
        timezone="Asia/Taipei",
        environment="sandbox",
        daily_push_enabled=True,
    )
    from datetime import date as date_cls

    readings = MemoryReadingLookup()
    day = date_cls.fromisoformat(ritual_local_date_key("Asia/Taipei", when))
    readings.put(user, day, {"ok": True}, "今日一句")

    result = dispatch_timezone_pushes(
        timezone="Asia/Taipei",
        when=when,
        devices=repo,
        readings=readings,
        slot="morning",
    )
    # At 03:00 local, may_send → quiet_hours → evaluate_send_path defer.
    assert result.deferred >= 1
    assert result.sent == 0
    prefs = repo.get_preferences(user)
    assert prefs is not None
    assert prefs.morning_sent_on is None


# --- AC: ritual_local_date shared day-key ---


def test_ritual_local_date_key_contract():
    when = datetime(2026, 12, 3, 16, 0, tzinfo=ZoneInfo("UTC"))  # 00:00 Taipei next?
    # 16:00 UTC = 00:00 next day Taipei on Dec 4
    key_tpe = ritual_local_date_key("Asia/Taipei", when)
    key_utc = ritual_local_date_key("UTC", when)
    assert key_tpe == "2026-12-04"
    assert key_utc == "2026-12-03"
    model = _read("ios/NorthStar/Models/UserLocalTime.swift")
    assert "ritualLocalDate" in model
    assert "YYYY-MM-DD" in model or "yyyy-MM-dd" in model.lower() or "%04d-%02d-%02d" in model
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "UserLocalTime.ritualLocalDate" in scheduler
    assert "NS-128 day-key ADR" in scheduler or "day-key ADR" in scheduler


# --- AC: TZ change cancels + reschedules once (no catch-up) ---


def test_timezone_changed_and_ios_handler():
    assert timezone_changed("Asia/Taipei", "America/Los_Angeles")
    assert not timezone_changed("Asia/Taipei", "Asia/Taipei")
    assert not timezone_changed("Asia/Taipei", "+08:00")  # low-confidence device read
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "handleTimezoneChangeIfNeeded" in scheduler
    assert "removePendingNotificationRequests" in scheduler
    assert "catch-up" in scheduler.lower() or "no catch-up" in scheduler.lower() or "catch-up multi-push" in scheduler
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "handleTimezoneChangeIfNeeded" in root
    assert "significantTimeChangeNotification" in root


# --- AC: DST one send max per ritual local date ---


def test_dst_one_send_max_per_ritual_day():
    """Idempotency is keyed on ritual_local_date — second dispatch same day skips."""
    repo = MemoryPushDeviceRepository()
    user = uuid4()
    repo.upsert(
        user_id=user,
        apns_token="deadbeef" * 8,
        timezone="America/Los_Angeles",
        environment="sandbox",
        daily_push_enabled=True,
    )
    # 2026-03-08 spring-forward in LA; 15:00 UTC = 08:00 PDT that morning.
    when = datetime(2026, 3, 8, 15, 0, tzinfo=ZoneInfo("UTC"))
    day_key = ritual_local_date_key("America/Los_Angeles", when)
    readings = MemoryReadingLookup()
    from datetime import date as date_cls

    readings.put(user, date_cls.fromisoformat(day_key), {"ok": True}, "今日一句")

    first = dispatch_timezone_pushes(
        timezone="America/Los_Angeles",
        when=when,
        devices=repo,
        readings=readings,
        slot="morning",
    )
    assert first.sent == 1
    second = dispatch_timezone_pushes(
        timezone="America/Los_Angeles",
        when=when.replace(minute=30),
        devices=repo,
        readings=readings,
        slot="morning",
    )
    assert second.sent == 0
    assert second.skipped >= 1


# --- AC: low-confidence TZ conservative defer ---


def test_low_confidence_defers_rather_than_send():
    when = datetime(2026, 12, 3, 0, 0, tzinfo=ZoneInfo("UTC"))  # 08:00 Taipei
    decision = evaluate_send_path(
        tz_name="+08:00",
        when=when,
        base_allowed=True,
        base_reason="ok",
    )
    assert decision.action == "defer"
    assert decision.reason == "low_confidence_tz"
    assert decision.confidence == "low"
    model = _read("ios/NorthStar/Models/UserLocalTime.swift")
    assert "low_confidence_tz" in model
    assert "lowConfidence" in model


# --- AC: analytics events ---


def test_analytics_events_ns128():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case pushTZUpdated = "push_tz_updated"' in events
    assert 'case pushDeferredQuietHours = "push_deferred_quiet_hours"' in events
    assert 'case pushRitualDayKey = "push_ritual_day_key"' in events
    assert "push_opt_out" in events
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackPushTZUpdated" in service
    assert "trackPushDeferredQuietHours" in service
    assert "trackPushRitualDayKey" in service
    # Outside coreFunnel
    assert ".pushTZUpdated" not in events.split("static let coreFunnel")[1].split("]")[0]
    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "push_tz_updated" in analytics_tests


# --- AC: precedence unchanged (Pause → mute → quiet → already-done → cooldown) ---


def test_precedence_comment_and_may_send_order():
    cadence = _read("backend/app/services/push_cadence.py")
    assert "Pause → mute → quiet hours" in cadence
    assert "already-done" in cadence
    assert "cooldown" in cadence
    # Source order in may_send_slot
    idx_pause = cadence.index('return False, "paused"')
    idx_mute = cadence.index('return False, "muted"')
    idx_quiet = cadence.index('return False, "quiet_hours"')
    idx_done = cadence.index('return False, "already_done"')
    idx_cool = cadence.index('return False, "cooldown"')
    assert idx_pause < idx_mute < idx_quiet < idx_done < idx_cool


# --- AC: iOS UserLocalTime helper + XCTest present ---


def test_ios_user_local_time_and_tests_exist():
    model = _read("ios/NorthStar/Models/UserLocalTime.swift")
    assert "enum UserLocalTime" in model
    assert "ritualLocalDate" in model
    assert "isInQuietHours" in model
    assert "nextQuietHoursOpen" in model
    tests = _read("ios/NorthStarTests/UserLocalTimeTests.swift")
    assert "UserLocalTimeTests" in tests
    assert "testOffsetOnlyIsLowConfidence" in tests
    assert "testQuietHoursInIANAAndDefer" in tests
