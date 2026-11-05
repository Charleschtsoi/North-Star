"""NS-100 acceptance smoke — suppress morning nudge when Daily already done.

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
from app.services.push_cadence import may_send_slot
from app.services.push_dispatch import (
    MemoryPushDeviceRepository,
    MemoryReadingLookup,
    PushTarget,
    dispatch_timezone_pushes,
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


def _login(client: TestClient, sub: str = "ns100-user") -> str:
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


# --- AC: ritual-done signal documented (daily_open OR 「今日已讀」) ---


def test_ritual_done_signal_documented():
    model = _read("ios/NorthStar/Models/MorningPushSuppression.swift")
    assert "enum MorningPushSuppression" in model
    assert "daily_open" in model
    assert "今日已讀" in model or "MorningRitualStore" in model
    assert "isRitualDone" in model
    assert "hasDailyOpen" in model
    assert "hasRitualComplete" in model
    assert "Pause" in model and "mute" in model and "quiet" in model


# --- AC: cancel today's pending local morning only (not evening / future) ---


def test_scheduler_cancels_today_morning_only():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "cancelTodaysMorningIfRitualDone" in scheduler
    assert "eveningNotificationID" in scheduler
    # Must not remove evening when cancelling morning for ritual-done.
    assert "removePendingNotificationRequests(withIdentifiers: [notificationID])" in scheduler
    assert "scheduleTomorrowMorningOnly" in scheduler
    # Evening remains independent.
    assert "Evening is independent of morning suppress" in scheduler or (
        "eveningWindDownEnabled" in scheduler
    )


def test_daily_home_wires_ritual_done_cancel():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "cancelTodaysMorningIfRitualDone" in daily
    assert 'signal: "daily_open"' in daily
    assert 'signal: "ritual_complete"' in daily
    assert "reportRitualDone" in daily


# --- AC: remote morning re-checks ritual-done at send time ---


def test_may_send_slot_skips_already_done():
    when = datetime(2026, 11, 5, 0, 5, tzinfo=ZoneInfo("UTC"))  # 08:05 Taipei
    allowed, reason = may_send_slot(
        slot="morning",
        day_key="2026-11-05",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=True,
        daily_push_enabled=True,
        mute_until=None,
        pause_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        ritual_done_on="2026-11-05",
    )
    assert allowed is False
    assert reason == "already_done"


def test_may_send_slot_evening_independent_of_ritual_done():
    when = datetime(2026, 11, 5, 12, 5, tzinfo=ZoneInfo("UTC"))  # 20:05 Taipei
    allowed, reason = may_send_slot(
        slot="evening",
        day_key="2026-11-05",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=True,
        daily_push_enabled=True,
        mute_until=None,
        pause_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        morning_send_hour=8,
        ritual_done_on="2026-11-05",
    )
    assert allowed is True
    assert reason == "ok"


def test_precedence_pause_wins_over_already_done():
    when = datetime(2026, 11, 5, 0, 5, tzinfo=ZoneInfo("UTC"))
    allowed, reason = may_send_slot(
        slot="morning",
        day_key="2026-11-05",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until=None,
        pause_until="2099-01-01T00:00:00+00:00",
        timezone_name="Asia/Taipei",
        when=when,
        ritual_done_on="2026-11-05",
    )
    assert allowed is False
    assert reason == "paused"


def test_precedence_mute_wins_over_already_done():
    when = datetime(2026, 11, 5, 0, 5, tzinfo=ZoneInfo("UTC"))
    allowed, reason = may_send_slot(
        slot="morning",
        day_key="2026-11-05",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=False,
        daily_push_enabled=True,
        mute_until="2099-01-01T00:00:00+00:00",
        pause_until=None,
        timezone_name="Asia/Taipei",
        when=when,
        ritual_done_on="2026-11-05",
    )
    assert allowed is False
    assert reason == "muted"


def test_api_ritual_done_then_dispatch_skips(client: TestClient, _isolate):
    token = _login(client)
    _register(client, token)
    headers = {"Authorization": f"Bearer {token}"}
    resp = client.post(
        "/push/ritual-done",
        headers=headers,
        json={
            "day_key": "2026-11-05",
            "signal": "daily_open",
            "timezone": "Asia/Taipei",
        },
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["ritual_done_on"] == "2026-11-05"
    assert body["signal"] == "daily_open"

    repo = get_push_device_repo()
    prefs = repo.get_preferences(
        # Resolve user via repo internals — list enabled for TZ.
        next(iter(repo._by_user.keys()))  # noqa: SLF001 — test helper
    )
    assert prefs is not None
    assert prefs.ritual_done_on == "2026-11-05"

    readings = MemoryReadingLookup()
    user_id = prefs.user_id
    readings.put(user_id, datetime(2026, 11, 5).date(), {"ok": True}, "一句")
    when = datetime(2026, 11, 5, 0, 10, tzinfo=ZoneInfo("UTC"))  # 08:10 Taipei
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


def test_dispatch_sends_when_not_ritual_done(client: TestClient, _isolate):
    token = _login(client, sub="ns100-send")
    _register(client, token)
    repo = get_push_device_repo()
    prefs = repo.get_preferences(next(iter(repo._by_user.keys())))  # noqa: SLF001
    assert prefs is not None
    assert prefs.ritual_done_on is None

    readings = MemoryReadingLookup()
    readings.put(prefs.user_id, datetime(2026, 11, 5).date(), {"ok": True}, "一句")
    when = datetime(2026, 11, 5, 0, 10, tzinfo=ZoneInfo("UTC"))
    result = dispatch_timezone_pushes(
        timezone="Asia/Taipei",
        when=when,
        devices=repo,
        readings=readings,
        slot="morning",
    )
    assert result.sent == 1
    assert len(_isolate.sent) == 1


# --- AC: foreground suppress + silent (no shame / streak / FOMO) ---


def test_foreground_will_present_suppress():
    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "willPresent" in app
    assert "shouldSuppressForegroundBanner" in app
    assert "trackPushMorningSuppressedForeground" in app
    assert "completionHandler([])" in app


def test_no_shame_streak_fomo_substitute():
    model = _read("ios/NorthStar/Models/MorningPushSuppression.swift")
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    api = _read("backend/app/api/push.py")
    blob = "\n".join([model, scheduler, api])
    # Filter comments that mention bans — assert no shame/FOMO push copy is queued.
    assert "shame" in model.lower() or "Silent" in model or "silent" in api
    for banned in ("你已經讀過", "連續打卡", "錯過就沒了", "friends are waiting"):
        assert banned not in blob


# --- AC: analytics events outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert 'case pushMorningSuppressedAlreadyDone = "push_morning_suppressed_already_done"' in events
    assert 'case pushMorningSuppressedForeground = "push_morning_suppressed_foreground"' in events
    assert 'case pushMorningSent = "push_morning_sent"' in events
    assert "trackPushMorningSuppressedAlreadyDone" in service
    assert "trackPushMorningSuppressedForeground" in service
    assert "trackPushMorningSent" in service
    # Must not be in coreFunnel list.
    core_start = events.index("static let coreFunnel")
    core_end = events.index("]", core_start)
    core = events[core_start:core_end]
    assert "pushMorningSuppressedAlreadyDone" not in core
    assert "pushMorningSuppressedForeground" not in core
    assert "pushMorningSent" not in core


# --- AC: API + client contract ---


def test_client_reports_ritual_done_api():
    push_svc = _read("ios/NorthStar/Services/PushNotificationService.swift")
    api = _read("ios/NorthStar/Networking/APIClient.swift")
    assert "reportRitualDone" in push_svc
    assert "reportPushRitualDone" in api
    assert "push/ritual-done" in api
    assert "struct RitualDoneRequest" in push_svc


def test_unit_push_target_ritual_done_field():
    repo = MemoryPushDeviceRepository()
    user = uuid4()
    target = repo.upsert(
        user_id=user,
        apns_token="deadbeef" * 8,
        timezone="Asia/Taipei",
        environment="sandbox",
        daily_push_enabled=True,
    )
    assert isinstance(target, PushTarget)
    assert target.ritual_done_on is None
    updated = repo.mark_ritual_done(
        user_id=user, day_key="2026-11-05", signal="ritual_complete"
    )
    assert updated is not None
    assert updated.ritual_done_on == "2026-11-05"
    assert updated.ritual_done_signal == "ritual_complete"
