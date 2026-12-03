"""NS-87 acceptance smoke — user-chosen morning ritual send time.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import datetime
from pathlib import Path
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.api.push import get_push_device_repo, reset_push_device_repo
from app.main import create_app
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from app.services.push_cadence import (
    MORNING_HOUR,
    clamp_morning_send_hour,
    format_hhmm,
    may_send_slot,
    parse_hhmm,
)
from app.services.push_dispatch import (
    MemoryPushDeviceRepository,
    MemoryReadingLookup,
    dispatch_timezone_pushes,
)
from app.tasks import push_notifications as push_tasks

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"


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


def _login(client: TestClient, sub: str = "ns87-user") -> str:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.push@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    return resp.json()["access_token"]


def _register(client: TestClient, token: str) -> None:
    headers = {"Authorization": f"Bearer {token}"}
    reg = client.put(
        "/push/device",
        headers=headers,
        json={
            "apns_token": "cafebabe" * 8,
            "timezone": "Asia/Taipei",
            "environment": "sandbox",
            "daily_push_enabled": True,
        },
    )
    assert reg.status_code == 200, reg.text


# --- AC: Profile time picker 「晨間提醒時間」 default 08:00 ---


def test_profile_morning_time_picker_default_0800():
    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "defaultMorningHour = 8" in settings
    assert 'morningTimeLabelZh = "晨間提醒時間"' in settings
    assert "morningReminderMinutes" in settings
    assert "profile.morningSendTime" in profile
    assert "PushCadenceSettings.morningTimeLabelZh" in profile
    assert "DatePicker" in profile


# --- AC: preference drives DailyReminderScheduler + APNs job ---


def test_scheduler_reads_cadence_morning_clock():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "PushCadenceSettings.morningSendHour" in scheduler
    assert "PushCadenceSettings.morningSendMinute" in scheduler
    service = _read("ios/NorthStar/Services/PushNotificationService.swift")
    assert "morningSendTimeAPI" in service
    assert "morning_send_time" in service


def test_api_morning_send_time_round_trip(client: TestClient):
    token = _login(client)
    _register(client, token)
    headers = {"Authorization": f"Bearer {token}"}
    patch = client.patch(
        "/push/preferences",
        headers=headers,
        json={"morning_send_time": "09:00"},
    )
    assert patch.status_code == 200, patch.text
    body = patch.json()
    assert body["morning_send_time"] == "09:00"

    got = client.get("/push/preferences", headers=headers)
    assert got.status_code == 200
    assert got.json()["morning_send_time"] == "09:00"


def test_dispatch_honors_per_user_morning_hour(_isolate: MemoryAPNsClient):
    devices = MemoryPushDeviceRepository()
    readings = MemoryReadingLookup()
    user_id = uuid4()
    target = devices.upsert(
        user_id=user_id,
        apns_token="aa" * 32,
        timezone="Asia/Taipei",
        environment="sandbox",
        daily_push_enabled=True,
    )
    devices.set_preferences(user_id=user_id, morning_send_hour=9)
    when = datetime(2026, 10, 23, 1, 0, tzinfo=ZoneInfo("UTC"))  # 09:00 Taipei
    readings.put(
        user_id,
        when.astimezone(ZoneInfo("Asia/Taipei")).date(),
        {"day_master": "甲木"},
        "今日一句。",
    )
    result = dispatch_timezone_pushes(
        timezone="Asia/Taipei",
        when=when,
        devices=devices,
        readings=readings,
        slot="morning",
    )
    assert result.sent == 1
    assert target.device_id  # sanity
    # Wrong hour (08:00 Taipei = 00:00 UTC) must skip.
    early = datetime(2026, 10, 23, 0, 0, tzinfo=ZoneInfo("UTC"))
    skip = dispatch_timezone_pushes(
        timezone="Asia/Taipei",
        when=early,
        devices=devices,
        readings=readings,
        slot="morning",
    )
    assert skip.sent == 0


# --- AC: clamp / hint outside quiet hours ---


def test_clamp_morning_outside_quiet_hours():
    hour, clamped = clamp_morning_send_hour(6)
    assert clamped is True
    assert hour == 7
    hour2, clamped2 = clamp_morning_send_hour(23)
    assert clamped2 is True
    assert hour2 == 21
    hour3, clamped3 = clamp_morning_send_hour(8)
    assert clamped3 is False
    assert hour3 == 8


def test_api_clamps_quiet_hour_send_time(client: TestClient):
    token = _login(client)
    _register(client, token)
    headers = {"Authorization": f"Bearer {token}"}
    patch = client.patch(
        "/push/preferences",
        headers=headers,
        json={"morning_send_time": "06:30"},
    )
    assert patch.status_code == 200, patch.text
    assert patch.json()["morning_send_time"] == "07:00"

    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "clampMorningMinutes" in settings
    assert "morningQuietHint" in profile
    assert "此時段落在安靜時段內" in settings


# --- AC: changing time reschedules same session ---


def test_reschedule_on_time_change_same_session():
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "updateMorningSendTime" in profile
    assert "scheduleMorningReminder(profile: profile)" in profile
    assert "refreshIfNeeded" in scheduler
    # Timezone change path: refresh re-reads Calendar.current + prefs.
    assert "TimeZone.current" in scheduler or "Calendar.current" in scheduler


# --- AC: master toggle OFF disables; ON requires OS permission (NS-86) ---


def test_master_toggle_and_ns86_recovery():
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "updateReminders" in profile
    assert "shouldOfferSettingsRecovery" in profile
    # NS-115 renamed master-off to disableMorningCategory (disable() remains alias).
    assert (
        "DailyReminderScheduler.disableMorningCategory()" in profile
        or "DailyReminderScheduler.disable()" in profile
    )
    assert "requestAuthorization" in profile
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "guard isEnabled else { return }" in scheduler or "guard morningOn || eveningOn else { return }" in scheduler


# --- AC: analytics ---


def test_analytics_push_send_time_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert 'case pushSendTimeSet = "push_send_time_set"' in events
    assert 'case pushScheduledAt = "push_scheduled_at"' in events
    assert "trackPushSendTimeSet" in service
    assert "trackPushScheduledAt" in service
    assert "hour_bucket" in service
    core = events.split("static let coreFunnel")[1].split("]")[0]
    assert "pushSendTimeSet" not in core
    assert "pushScheduledAt" not in core


# --- AC: invitation tone, no streak/guilt ---


def test_invitation_copy_no_guilt():
    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert "選一個你真正有空的早晨片刻" in settings
    assert "bannedMorningClockFragments" in settings
    for fragment in ("連續", "斷簽", "錯過", "streak"):
        assert fragment in settings


def test_parse_and_format_hhmm():
    assert parse_hhmm("09:15") == (9, 15)
    assert parse_hhmm(None) == (MORNING_HOUR, 0)
    assert format_hhmm(8) == "08:00"


def test_may_send_slot_uses_morning_send_hour():
    when = datetime(2026, 10, 23, 1, 0, tzinfo=ZoneInfo("UTC"))  # 09:00 Taipei
    ok, reason = may_send_slot(
        slot="morning",
        day_key="2026-10-23",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        morning_send_hour=9,
    )
    assert ok is True
    assert reason == "ok"
    bad, why = may_send_slot(
        slot="morning",
        day_key="2026-10-23",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        morning_send_hour=8,
    )
    assert bad is False
    assert why == "wrong_hour"
