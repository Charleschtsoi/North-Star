"""NS-142 acceptance smoke — Push interruption level Passive default.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import date, datetime
from pathlib import Path
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.api.push import reset_push_device_repo
from app.main import create_app
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from app.services.push_dispatch import (
    MemoryPushDeviceRepository,
    MemoryReadingLookup,
    dispatch_timezone_pushes,
)
from app.services.push_interruption import (
    ACTIVE,
    CRITICAL,
    PASSIVE,
    TIME_SENSITIVE,
    PushInterruptionLevel,
    PushInterruptionPolicy,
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


# --- AC: PushInterruptionPolicy — guidance → passive ---


def test_policy_defaults_guidance_to_passive():
    assert PushInterruptionPolicy.DEFAULT_GUIDANCE == PushInterruptionLevel.PASSIVE
    assert (
        PushInterruptionPolicy.level_for(slot="morning", push_type="daily_morning")
        == PushInterruptionLevel.PASSIVE
    )
    assert (
        PushInterruptionPolicy.level_for(slot="evening", push_type="daily_evening")
        == PushInterruptionLevel.PASSIVE
    )
    aps = PushInterruptionPolicy.build_aps_alert_fields(slot="morning")
    assert aps["interruption-level"] == PASSIVE


def test_policy_bans_time_sensitive_and_critical_for_guidance():
    assert PushInterruptionPolicy.is_banned_for_guidance(TIME_SENSITIVE)
    assert PushInterruptionPolicy.is_banned_for_guidance(CRITICAL)
    assert not PushInterruptionPolicy.is_banned_for_guidance(PASSIVE)
    assert not PushInterruptionPolicy.is_banned_for_guidance(ACTIVE)
    assert PushInterruptionPolicy.assert_guidance_safe(TIME_SENSITIVE) == PASSIVE
    assert PushInterruptionPolicy.assert_guidance_safe(CRITICAL) == PASSIVE
    assert PushInterruptionPolicy.assert_guidance_safe(PASSIVE) == PASSIVE


# --- AC: APNs payload always sets interruption-level explicitly ---


def test_dispatch_sets_interruption_level_on_apns(_isolate: MemoryAPNsClient):
    devices = MemoryPushDeviceRepository()
    readings = MemoryReadingLookup()
    user_id = uuid4()
    devices.upsert(
        user_id=user_id,
        apns_token="a" * 64,
        timezone="Asia/Taipei",
        environment="sandbox",
        daily_push_enabled=True,
    )
    when = datetime(2026, 12, 17, 0, 5, tzinfo=ZoneInfo("UTC"))  # 08:05 Taipei
    transit = {
        "day_master": "甲木",
        "one_liner": "今天先把力氣留給自己。",
    }
    readings.put(user_id, date(2026, 12, 17), transit, transit["one_liner"])

    result = dispatch_timezone_pushes(
        timezone="Asia/Taipei",
        when=when,
        devices=devices,
        readings=readings,
        slot="morning",
    )
    assert result.sent == 1
    assert _isolate.sent, "expected at least one APNs message"
    msg = _isolate.sent[-1]
    assert msg.interruption_level == PASSIVE
    assert msg.payload.get("interruption_level") == PASSIVE
    aps = msg.payload.get("aps") or {}
    assert aps.get("interruption-level") == PASSIVE


# --- AC: local UNMutableNotificationContent matches remote policy ---


def test_ios_scheduler_applies_passive_interruption():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    policy = _read("ios/NorthStar/Services/PushInterruptionPolicy.swift")
    assert "enum PushInterruptionPolicy" in policy
    assert "interruptionLevel" in policy
    assert "PushInterruptionPolicy.apply" in scheduler
    assert 'slot: "morning"' in scheduler
    assert 'slot: "evening"' in scheduler


def test_ios_settings_copy_zh():
    policy = _read("ios/NorthStar/Services/PushInterruptionPolicy.swift")
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "北辰不會用緊急通知打斷你" in policy
    assert "PushInterruptionPolicy.settingsNoteZh" in profile
    assert "profile.pushInterruptionNote" in profile


# --- AC: Xcode entitlements — no Time Sensitive / Critical ---


def test_entitlements_omit_time_sensitive_and_critical():
    for rel in (
        "ios/NorthStar/NorthStar.entitlements",
        "ios/NorthStar/NorthStarRelease.entitlements",
    ):
        text = _read(rel)
        assert "com.apple.developer.usernotifications.time-sensitive" not in text
        assert "com.apple.developer.usernotifications.critical-alerts" not in text
        assert "NS-142" in text  # documented ban in entitlements comment


# --- AC: analytics dimension + alert ---


def test_analytics_interruption_dimension_and_alert():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert 'case pushInterruptionLevelAlert = "push_interruption_level_alert"' in events
    assert "push_interruption_level" in service
    assert "trackPushInterruptionLevelAlert" in service
    assert "trackPushMorningSent" in service

    policy = _read("backend/app/services/push_interruption.py")
    dispatch = _read("backend/app/services/push_dispatch.py")
    assert "push_interruption_level_alert" in policy
    assert "push_interruption_level" in dispatch


# --- AC: regression — NS-101 payload + NS-61 caps + NS-128 quiet defer ---


def test_regression_ns101_payload_still_wired():
    dispatch = _read("backend/app/services/push_dispatch.py")
    assert 'payload_source' in dispatch
    assert "build_morning_push_copy" in dispatch
    builder = _read("ios/NorthStar/Services/PushPayloadBuilder.swift")
    assert 'payloadSource = "jin_yi_ju"' in builder


def test_regression_ns61_caps_and_ns128_quiet_defer_still_present():
    dispatch = _read("backend/app/services/push_dispatch.py")
    assert "evaluate_send_path" in dispatch
    assert 'action == "defer"' in dispatch
    cadence = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert "quietHours" in cadence or "quietHoursStartHour" in cadence
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "UserLocalTime" in scheduler
    assert "PushInterruptionPolicy" in scheduler


def test_xctest_exists():
    tests = _read("ios/NorthStarTests/PushInterruptionPolicyTests.swift")
    assert "PushInterruptionPolicyTests" in tests
    assert "testGuidanceDefaultsToPassive" in tests
    assert "testLocalContentInterruptionMatchesPolicy" in tests
    assert "testAnalyticsAlertsOnTimeSensitiveGuidance" in tests
