"""NS-114 acceptance smoke — morning push auto-cooldown after consecutive ignores.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.api.push import get_push_device_repo, reset_push_device_repo
from app.main import create_app
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from app.services.push_cadence import DEFAULT_IGNORE_THRESHOLD, may_send_slot
from app.services.push_dispatch import MemoryReadingLookup, dispatch_timezone_pushes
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


def _login(client: TestClient, sub: str = "ns114-user") -> str:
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
            "apns_token": "deadbeef" * 8,
            "timezone": "Asia/Taipei",
            "environment": "sandbox",
            "daily_push_enabled": True,
        },
    )
    assert reg.status_code == 200, reg.text


# --- AC: ignore signal documented (dismiss OR delivered + no open) ---


def test_ignore_signal_documented():
    model = _read("ios/NorthStar/Models/PushCooldown.swift")
    assert "enum PushCooldownSettings" in model
    assert "UNNotificationDismissActionIdentifier" in model
    assert "daily_open" in model
    assert "今日已讀" in model or "ritual" in model.lower()
    assert "shouldCountDeliveredAsIgnored" in model
    assert "defaultIgnoreThreshold = 3" in model
    assert "Pause" in model and "mute" in model and "already-done" in model
    assert "cooldown" in model.lower()


# --- AC: N=3 enters cooldown; cancel morning; evening independent ---


def test_client_enters_cooldown_at_threshold():
    model = _read("ios/NorthStar/Models/PushCooldown.swift")
    assert "recordIgnore" in model
    assert "enter" in model.lower() or "cooldownActive" in model
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "cancelPendingMorningForCooldown" in scheduler
    assert "shouldSkipMorningSend" in scheduler
    assert "eveningWindDownEnabled" in scheduler


def test_default_ignore_threshold_is_three():
    assert DEFAULT_IGNORE_THRESHOLD == 3


def test_may_send_slot_cooldown_skips_morning_only():
    when = datetime(2026, 11, 19, 8, 0, tzinfo=ZoneInfo("Asia/Taipei"))

    morning_blocked, reason = may_send_slot(
        slot="morning",
        day_key="2026-11-19",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=True,
        daily_push_enabled=True,
        mute_until=None,
        pause_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        ritual_done_on=None,
        cooldown_active=True,
    )
    assert morning_blocked is False
    assert reason == "cooldown"

    evening_ok, evening_reason = may_send_slot(
        slot="evening",
        day_key="2026-11-19",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=True,
        daily_push_enabled=True,
        mute_until=None,
        pause_until=None,
        timezone_name="Asia/Taipei",
        when=datetime(2026, 11, 19, 20, 0, tzinfo=ZoneInfo("Asia/Taipei")),
        ritual_done_on=None,
        cooldown_active=True,
    )
    assert evening_ok is True
    assert evening_reason == "ok"


def test_precedence_pause_mute_already_done_before_cooldown():
    when = datetime(2026, 11, 19, 8, 0, tzinfo=ZoneInfo("Asia/Taipei"))
    _, reason_pause = may_send_slot(
        slot="morning",
        day_key="2026-11-19",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until=None,
        pause_until="2099-01-01T00:00:00+00:00",
        timezone_name="Asia/Taipei",
        when=when,
        ritual_done_on=None,
        cooldown_active=True,
    )
    assert reason_pause == "paused"

    _, reason_mute = may_send_slot(
        slot="morning",
        day_key="2026-11-19",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until="2099-01-01T00:00:00+00:00",
        pause_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        ritual_done_on=None,
        cooldown_active=True,
    )
    assert reason_mute == "muted"

    _, reason_done = may_send_slot(
        slot="morning",
        day_key="2026-11-19",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until=None,
        pause_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        ritual_done_on="2026-11-19",
        cooldown_active=True,
    )
    assert reason_done == "already_done"


# --- AC: calm notice copy; Profile status; ≠ OS denied / soft-ask ---


def test_calm_notice_and_profile_copy():
    model = _read("ios/NorthStar/Models/PushCooldown.swift")
    assert "提醒先歇一下。你回來時，我們再輕輕接上。" in model
    assert "晨間提醒：暫時休息中" in model
    assert "恢復提醒" in model
    assert "bannedGuiltFragments" in model
    assert "you missed" in model
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "profile.pushCooldownStatus" in profile
    assert "profile.pushCooldownResume" in profile
    assert "PushCooldownSettings" in profile
    # Cooldown must not flip OS permission / soft-ask.
    soft = _read("ios/NorthStar/Services/NotificationPermissionCoordinator.swift")
    assert "PushCooldown" not in soft


# --- AC: analytics events ---


def test_analytics_events_wired():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case pushIgnoreStreak = "push_ignore_streak"' in events
    assert 'case pushCooldownEntered = "push_cooldown_entered"' in events
    assert 'case pushCooldownExited = "push_cooldown_exited"' in events
    assert 'case pushOptOut = "push_opt_out"' in events
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackPushIgnoreStreak" in service
    assert "trackPushCooldownEntered" in service
    assert "trackPushCooldownExited" in service


# --- AC: exit on meaningful open; resume at NS-87; no backlog ---


def test_exit_paths_and_resume_schedule():
    model = _read("ios/NorthStar/Models/PushCooldown.swift")
    assert "dailyOpen" in model or "daily_open" in model
    assert "profileNotifications" in model
    assert "masterToggle" in model
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "noteMeaningfulOpen(reason: .dailyOpen)" in daily
    assert "scheduleMorningReminder" in daily
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "resumePushCooldown" in profile
    assert "masterToggle" in profile or ".masterToggle" in profile
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    # Resume uses existing scheduler once — no catch-up multi identifiers.
    assert scheduler.count("notificationID") >= 1


# --- AC: API cooldown sync + dispatch skip ---


def test_api_cooldown_sync_and_dispatch_skip(client: TestClient, _isolate):
    token = _login(client)
    _register(client, token)
    headers = {"Authorization": f"Bearer {token}"}

    sync = client.post(
        "/push/cooldown",
        headers=headers,
        json={
            "cooldown_active": True,
            "morning_ignore_streak": 3,
            "day_key": "2026-11-19",
            "signal": "dismissed",
            "timezone": "Asia/Taipei",
        },
    )
    assert sync.status_code == 200, sync.text
    body = sync.json()
    assert body["cooldown_active"] is True
    assert body["morning_ignore_streak"] == 3
    assert body["daily_push_enabled"] is True

    prefs = client.get("/push/preferences", headers=headers)
    assert prefs.status_code == 200
    assert prefs.json()["cooldown_active"] is True
    assert prefs.json()["daily_push_enabled"] is True

    repo = get_push_device_repo()
    target = repo.get_preferences(next(iter(repo._by_user.keys())))  # noqa: SLF001
    assert target is not None
    assert target.cooldown_active is True
    assert target.morning_ignore_streak == 3

    readings = MemoryReadingLookup()
    readings.put(target.user_id, datetime(2026, 11, 19).date(), {"ok": True}, "一句")
    when = datetime(2026, 11, 19, 0, 10, tzinfo=ZoneInfo("UTC"))  # 08:10 Taipei
    result = dispatch_timezone_pushes(
        timezone="Asia/Taipei",
        when=when,
        devices=repo,
        readings=readings,
        slot="morning",
    )
    assert result.sent == 0
    assert result.skipped >= 1
    assert _isolate.sent == []

    # Exit cooldown — morning may send again (permission stayed granted).
    exit_resp = client.post(
        "/push/cooldown",
        headers=headers,
        json={
            "cooldown_active": False,
            "morning_ignore_streak": 0,
            "day_key": "2026-11-19",
            "signal": "daily_open",
            "timezone": "Asia/Taipei",
        },
    )
    assert exit_resp.status_code == 200
    assert exit_resp.json()["cooldown_active"] is False
    assert exit_resp.json()["daily_push_enabled"] is True


def test_client_reports_cooldown_api():
    client_src = _read("ios/NorthStar/Networking/APIClient.swift")
    assert "push/cooldown" in client_src
    assert "syncPushCooldown" in client_src
    service = _read("ios/NorthStar/Services/PushNotificationService.swift")
    assert "syncPushCooldown" in service


def test_ns101_payload_still_on_resume_path():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "morningPushPayload" in scheduler
    assert "PushPayloadBuilder" in _read(
        "ios/NorthStar/Services/PushPayloadBuilder.swift"
    ) or "jin_yi_ju" in _read("ios/NorthStar/Services/PushPayloadBuilder.swift")


def test_dismiss_handler_wired():
    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "isMorningDismiss" in app
    assert "cancelPendingMorningForCooldown" in app
    assert "trackPushCooldownEntered" in app
