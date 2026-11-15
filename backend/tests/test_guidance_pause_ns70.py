"""NS-70 acceptance smoke — intentional Pause ritual (agency mute).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.api.push import reset_push_device_repo
from app.main import create_app
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from app.services.push_cadence import (
    PAUSE_DURATIONS,
    is_paused,
    may_send_slot,
    pause_until_iso,
)
from app.tasks import push_notifications as push_tasks

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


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


def _login(client: TestClient, sub: str = "ns70-user") -> str:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.push@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    return resp.json()["access_token"]


def _register_device(client: TestClient, token: str) -> None:
    resp = client.put(
        "/push/device",
        headers={"Authorization": f"Bearer {token}"},
        json={
            "apns_token": "aabbccddeeff00112233445566778899",
            "timezone": "Asia/Taipei",
            "environment": "sandbox",
            "daily_push_enabled": True,
        },
    )
    assert resp.status_code == 200, resp.text


# --- AC: Profile / notification settings — 暫停每日指引 finite durations ---


def test_pause_presets_and_profile_ui():
    model = _read("ios/NorthStar/Models/GuidancePause.swift")
    assert "enum GuidancePauseSettings" in model
    assert "presetDays: [Int] = [3, 7, 14]" in model
    assert "func startPause" in model
    assert "自訂" in model or "until endDate" in model
    assert "暫停每日指引" in model
    assert "提早恢復" in model
    assert "暫停至" in model

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "暫停每日指引" in profile or "GuidancePauseSettings" in profile
    assert "profile.guidancePause" in profile
    assert "GuidancePauseSheet" in profile
    assert "profile.pauseEarlyResume" in profile or "提早恢復" in profile

    sheet = _read("ios/NorthStar/Views/GuidancePauseSheet.swift")
    assert "struct GuidancePauseSheet" in sheet
    assert 'accessibilityIdentifier("pause.days.' in sheet or "pause.days.\\(days)" in sheet
    assert "pause.customDate" in sheet
    assert "pause.earlyResume" in sheet
    assert "GuidancePauseSettings.presetDays" in sheet


# --- AC: While paused — suppress morning + evening; no guilt pings ---


def test_local_scheduler_and_evening_suppress_while_paused():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "GuidancePauseSettings.isPaused" in scheduler

    evening = _read("ios/NorthStar/Models/EveningWindDown.swift")
    assert "isPaused" in evening
    assert "GuidancePauseSettings.isPaused" in evening

    model = _read("ios/NorthStar/Models/GuidancePause.swift")
    for fragment in ("錯過命運", "we miss you", "斷簽", "破功"):
        assert fragment in model  # ban list
    assert "containsBannedGuilt" in model


def test_backend_may_send_skips_paused():
    until = pause_until_iso(duration="3d", now=datetime(2026, 10, 17, 0, 0, tzinfo=timezone.utc))
    ok, reason = may_send_slot(
        slot="morning",
        day_key="2026-10-17",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=True,
        daily_push_enabled=True,
        mute_until=None,
        pause_until=until,
        timezone_name="Asia/Taipei",
        when=datetime(2026, 10, 17, 0, 5, tzinfo=timezone.utc),  # 08:05 Taipei
    )
    assert ok is False
    assert reason == "paused"

    # Evening also suppressed.
    ok_e, reason_e = may_send_slot(
        slot="evening",
        day_key="2026-10-17",
        morning_sent_on=None,
        evening_sent_on=None,
        evening_wind_down_enabled=True,
        daily_push_enabled=True,
        mute_until=None,
        pause_until=until,
        timezone_name="Asia/Taipei",
        when=datetime(2026, 10, 17, 12, 0, tzinfo=timezone.utc),  # 20:00 Taipei
    )
    assert ok_e is False
    assert reason_e == "paused"


def test_pause_api_and_resume_keeps_daily_push_enabled(client: TestClient):
    token = _login(client)
    _register_device(client, token)

    start = client.post(
        "/push/pause",
        headers={"Authorization": f"Bearer {token}"},
        json={"duration": "7d", "reason": "profile_pause"},
    )
    assert start.status_code == 200, start.text
    body = start.json()
    assert body["pause_until"]
    assert body["daily_push_enabled"] is True
    assert is_paused(body["pause_until"], datetime.now(timezone.utc))

    prefs = client.get(
        "/push/preferences",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert prefs.status_code == 200
    assert prefs.json()["pause_until"]
    assert prefs.json()["daily_push_enabled"] is True

    resume = client.post(
        "/push/pause/resume",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert resume.status_code == 200, resume.text
    assert resume.json()["pause_until"] is None
    assert resume.json()["daily_push_enabled"] is True


def test_pause_presets_backend():
    assert set(PAUSE_DURATIONS) == {"3d", "7d", "14d"}
    now = datetime(2026, 10, 17, 12, 0, tzinfo=timezone.utc)
    until = pause_until_iso(duration="3d", now=now)
    assert is_paused(until, now)
    assert not is_paused(until, now + timedelta(days=4))


# --- AC: Status UI + early resume + welcome path ---


def test_status_ui_and_welcome_after_resume():
    model = _read("ios/NorthStar/Models/GuidancePause.swift")
    assert "statusLabelZh" in model
    assert "resumeEarly" in model
    assert "pendingWelcomeAfterPause" in model
    assert "consumePendingWelcome" in model
    assert "consumeAutoExpiryIfNeeded" in model

    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "GuidancePauseSettings.consumePendingWelcome" in root
    assert "GuidancePauseSettings.consumeAutoExpiryIfNeeded" in root
    assert "WelcomeBackSheet" in root
    assert "evaluateReentry" in root


# --- AC: Widget paused state ---


def test_widget_paused_state():
    payload = _read("ios/NorthStar/Widgets/WidgetDailyPayload.swift")
    assert "isPaused" in payload
    assert "pausedOneLinerZh" in payload
    assert "暫停中" in payload

    publisher = _read("ios/NorthStar/Widgets/WidgetDailyPublisher.swift")
    assert "GuidancePauseSettings.isPaused" in publisher
    assert "pausedOneLinerZh" in publisher

    widget = _read("ios/NorthStarWidget/DailyGuidanceWidget.swift")
    # NS-110 — paused face via WidgetDailyBridge.FaceKind.paused (still calm badge).
    assert ".paused" in widget
    assert "pausedBadgeZh" in widget


# --- AC: Analytics + no subscription cancel ---


def test_analytics_and_no_subscription_side_effects():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case pauseStarted = "pause_started"' in events
    assert 'case pauseEnded = "pause_ended"' in events
    assert 'case pauseEarlyResume = "pause_early_resume"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "pauseStarted" not in core_block
    assert "pauseEnded" not in core_block
    assert "pauseEarlyResume" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackPauseStarted" in service
    assert "func trackPauseEnded" in service
    assert "func trackPauseEarlyResume" in service

    # Pause helpers must not touch entitlement / StoreKit / chart delete paths.
    model = _read("ios/NorthStar/Models/GuidancePause.swift")
    assert "Entitlement" not in model
    assert "delete" not in model.lower() or "does not" in model.lower()
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    # Early resume / start pause do not call entitlement cancel.
    pause_block = profile.split("func startPause")[1].split("func republishWidget")[0]
    assert "cancelSubscription" not in pause_block
    assert "deleteChart" not in pause_block
    assert "premium_until" not in pause_block


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/GuidancePauseTests.swift")
    assert "GuidancePauseTests" in tests
    assert "testPresetDurations" in tests
    assert "testStatusLabelAndEarlyResume" in tests
    assert "testSuppressesNotificationsWhilePaused" in tests
    assert "testWidgetPausedPayload" in tests
    assert "testAnalyticsEventsOutsideCoreFunnel" in tests
    assert "testPauseDoesNotTouchSubscriptionOrCharts" in tests
