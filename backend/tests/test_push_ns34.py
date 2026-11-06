"""NS-34 — Daily personalized APNs push.

Acceptance criteria:
  AC1: APNs integrated (device registration + send client)
  AC2: Default send ~08:00am local
  AC3: Copy merges 八字 + 紫微; Co-Star tone; no fear language
  AC4: Opt-in preference recorded during onboarding (interest flag only).
       Timing of the OS dialog is superseded by NS-86 / NS-93 —
       never call requestAuthorization mid-onboarding; soft-ask after first 每日.
  AC5: Preference toggle in Profile (PATCH /push/preferences)
  AC6: Backend dispatch job after daily reading batch (Celery Beat ~08:00)
"""

from __future__ import annotations

from datetime import date, datetime
from pathlib import Path
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.api.push import get_push_device_repo, reset_push_device_repo
from app.celery_app import celery_app
from app.main import create_app
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from app.services.push_copy import (
    FEAR_TERMS,
    build_morning_push_copy,
    contains_fear_language,
)
from app.services.push_dispatch import (
    PUSH_LOCAL_HOUR,
    MemoryPushDeviceRepository,
    MemoryReadingLookup,
    dispatch_timezone_pushes,
    is_push_hour,
    timezones_due_for_push,
)
from app.tasks import push_notifications as push_tasks

REPO_ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(autouse=True)
def _isolate_push_state():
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


def _login(client: TestClient, sub: str = "push-user-1") -> str:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.push@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    return resp.json()["access_token"]


def _sample_transit() -> dict:
    return {
        "day_master": "甲木",
        "day_ganzhi": {"label": "甲子"},
        "bazi_transit": {"ten_god": "食神", "ten_god_group": "食傷"},
        "ziwei_transit": {"liuri_palace": "遷移", "liuri_palace_branch_index": 2},
        "one_liner": "今日甲木遇流日甲子，食神入遷移。順著這股氣走，不必用力。",
    }


class TestPushCopy:
    def test_merges_bazi_and_ziwei(self):
        """AC3 (NS-101): dual-system context in fragments; body is 「今日一句」."""
        transit = _sample_transit()
        copy = build_morning_push_copy(
            transit_data=transit,
            reading_text=transit["one_liner"],
        )
        # Lock-screen body = canonical reading one-liner (今日一句), not bait composite.
        assert copy.body == transit["one_liner"] or copy.body.startswith("今日甲木")
        assert copy.payload_source == "jin_yi_ju"
        assert copy.bazi_fragment
        assert "紫微" in copy.ziwei_fragment
        assert any(token in copy.bazi_fragment for token in ("流日", "甲木", "食神", "八字"))

    def test_rejects_fear_language(self):
        """AC3: no fear-based language."""
        copy = build_morning_push_copy(
            transit_data=_sample_transit(),
            reading_text="今天大凶，小心血光之災，否則家破人亡。",
        )
        assert not contains_fear_language(copy.body)
        for term in ("大凶", "血光", "家破人亡"):
            assert term not in copy.body

    def test_fear_lexicon_covers_core_terms(self):
        assert "大凶" in FEAR_TERMS
        assert "血光" in FEAR_TERMS
        assert contains_fear_language("慎防血光之災")


class TestPushSchedule:
    def test_default_hour_is_8am(self):
        """AC2: default send ~08:00am local."""
        assert PUSH_LOCAL_HOUR == 8

    def test_timezone_due_at_8am_taipei(self):
        """AC2: Asia/Taipei is due when UTC is 00:00 (local 08:00)."""
        when = datetime(2026, 9, 5, 0, 0, tzinfo=ZoneInfo("UTC"))
        assert is_push_hour("Asia/Taipei", when)
        due = timezones_due_for_push(["Asia/Taipei", "America/Los_Angeles"], when)
        assert due == ["Asia/Taipei"]

    def test_not_due_outside_push_hour(self):
        when = datetime(2026, 9, 5, 4, 0, tzinfo=ZoneInfo("UTC"))  # 12:00 Taipei
        assert not is_push_hour("Asia/Taipei", when)
        assert timezones_due_for_push(["Asia/Taipei"], when) == []


class TestPushDispatch:
    def test_sends_after_reading_exists(self, _isolate_push_state: MemoryAPNsClient):
        """AC1+AC6: dispatch sends APNs using reading produced by batch."""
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
        when = datetime(2026, 9, 5, 0, 5, tzinfo=ZoneInfo("UTC"))
        transit = _sample_transit()
        readings.put(user_id, date(2026, 9, 5), transit, transit["one_liner"])

        result = dispatch_timezone_pushes(
            timezone="Asia/Taipei",
            when=when,
            devices=devices,
            readings=readings,
        )
        assert result.sent == 1
        assert result.failed == 0
        assert len(_isolate_push_state.sent) == 1
        msg = _isolate_push_state.sent[0]
        # NS-101 — body is 「今日一句」; dual system retained in payload fragments.
        assert msg.body == transit["one_liner"] or "甲木" in msg.body
        assert msg.payload.get("payload_source") == "jin_yi_ju"
        assert "紫微" in (msg.payload.get("ziwei") or "")
        assert not contains_fear_language(msg.body)

    def test_idempotent_same_day(self, _isolate_push_state: MemoryAPNsClient):
        devices = MemoryPushDeviceRepository()
        readings = MemoryReadingLookup()
        user_id = uuid4()
        devices.upsert(
            user_id=user_id,
            apns_token="b" * 64,
            timezone="Asia/Taipei",
            environment="sandbox",
            daily_push_enabled=True,
        )
        when = datetime(2026, 9, 5, 0, 5, tzinfo=ZoneInfo("UTC"))
        readings.put(user_id, date(2026, 9, 5), _sample_transit(), "溫柔的一句。食神入遷移。")
        first = dispatch_timezone_pushes(
            timezone="Asia/Taipei", when=when, devices=devices, readings=readings
        )
        second = dispatch_timezone_pushes(
            timezone="Asia/Taipei", when=when, devices=devices, readings=readings
        )
        assert first.sent == 1
        assert second.sent == 0
        assert second.skipped >= 1
        assert len(_isolate_push_state.sent) == 1

    def test_skips_opted_out(self, _isolate_push_state: MemoryAPNsClient):
        devices = MemoryPushDeviceRepository()
        readings = MemoryReadingLookup()
        user_id = uuid4()
        devices.upsert(
            user_id=user_id,
            apns_token="c" * 64,
            timezone="Asia/Taipei",
            environment="sandbox",
            daily_push_enabled=False,
        )
        when = datetime(2026, 9, 5, 0, 5, tzinfo=ZoneInfo("UTC"))
        readings.put(user_id, date(2026, 9, 5), _sample_transit(), "hello")
        result = dispatch_timezone_pushes(
            timezone="Asia/Taipei", when=when, devices=devices, readings=readings
        )
        assert result.sent == 0
        assert _isolate_push_state.sent == []


class TestPushAPI:
    def test_register_device_and_preferences(self, client: TestClient):
        """AC1+AC4+AC5: register token (opt-in) and toggle preference."""
        token = _login(client)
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
        body = reg.json()
        assert body["ok"] is True
        assert body["daily_push_enabled"] is True
        assert body["timezone"] == "Asia/Taipei"

        prefs = client.get("/push/preferences", headers=headers)
        assert prefs.status_code == 200
        assert prefs.json()["daily_push_enabled"] is True
        assert prefs.json()["has_device_token"] is True

        off = client.patch(
            "/push/preferences",
            headers=headers,
            json={"daily_push_enabled": False},
        )
        assert off.status_code == 200
        assert off.json()["daily_push_enabled"] is False

    def test_preferences_require_auth(self, client: TestClient):
        assert client.get("/push/preferences").status_code == 401


class TestPushCeleryAndIOS:
    def test_beat_schedule_includes_morning_push(self):
        """AC6: Celery Beat dispatches morning pushes hourly (filters to 08:00)."""
        schedule = celery_app.conf.beat_schedule
        assert "dispatch-morning-pushes" in schedule
        entry = schedule["dispatch-morning-pushes"]
        assert (
            entry["task"]
            == "app.tasks.push_notifications.dispatch_due_timezone_pushes"
        )

    def test_dispatch_task_enqueues_due_timezone(self, monkeypatch):
        repo = get_push_device_repo()
        repo.upsert(
            user_id=uuid4(),
            apns_token="e" * 64,
            timezone="Asia/Taipei",
            environment="sandbox",
            daily_push_enabled=True,
        )
        enqueued: list[tuple[str, str]] = []

        class _Eager:
            def delay(self, tz: str, now_iso: str | None = None, slot: str = "morning"):
                enqueued.append((tz, now_iso, slot))

        monkeypatch.setattr(push_tasks, "send_timezone_morning_pushes", _Eager())
        when = datetime(2026, 9, 5, 0, 0, tzinfo=ZoneInfo("UTC"))
        result = push_tasks.dispatch_due_timezone_pushes(now_iso=when.isoformat())
        assert "Asia/Taipei" in result["due_timezones"]
        assert enqueued and enqueued[0][0] == "Asia/Taipei"
        assert enqueued[0][2] == "morning"

    def test_ios_apns_entitlement_present(self):
        """AC1: iOS entitlements request APNs.

        Debug stays sandbox (development). Release/Staging archives use
        production so App Store signing matches the distribution profile.
        """
        debug_entitlements = (
            REPO_ROOT / "ios" / "NorthStar" / "NorthStar.entitlements"
        ).read_text(encoding="utf-8")
        release_entitlements = (
            REPO_ROOT / "ios" / "NorthStar" / "NorthStarRelease.entitlements"
        ).read_text(encoding="utf-8")
        assert "<string>development</string>" in debug_entitlements
        assert "<string>production</string>" in release_entitlements
        project = (REPO_ROOT / "ios" / "project.yml").read_text(encoding="utf-8")
        assert "NorthStarRelease.entitlements" in project

    def test_ios_push_service_source_contract(self):
        """AC1+AC4+AC5: Swift push registrar + onboarding/profile hooks exist."""
        svc = (
            REPO_ROOT / "ios" / "NorthStar" / "Services" / "PushNotificationService.swift"
        ).read_text(encoding="utf-8")
        assert "registerForRemoteNotifications" in svc
        assert "apns_token" in svc or "apnsToken" in svc
        assert "/push/device" in svc

        onboarding = (
            REPO_ROOT / "ios" / "NorthStar" / "Views" / "OnboardingView.swift"
        ).read_text(encoding="utf-8")
        # NS-86 — onboarding records interest only; soft-ask / Profile own OS dialog.
        assert "enableReminders" in onboarding
        assert "markInterestedInReminders" in onboarding

        profile = (
            REPO_ROOT / "ios" / "NorthStar" / "Views" / "ProfileView.swift"
        ).read_text(encoding="utf-8")
        assert "DailyReminderScheduler" in profile
        assert "08:00" in profile or "早上" in profile
