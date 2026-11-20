"""NS-61 — Push ethical cadence & quiet hours (positive habit).

Acceptance criteria:
  AC1: Default 1 morning push/day; hard cap ≤2/day unless evening wind-down opted in
  AC2: Quiet hours setting (default 22:00–07:00 local)
  AC3: Copy rules — agency; ban fatalism / medical / miss-and-suffer FOMO
  AC4: One-tap mute 24h and 7d from notification actions
  AC5: QA sample library of 20 approved lines (extends NS-40)
  AC6: Analytics push_mute_24h, push_opt_out reasons if available
"""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.ai.sample_library import load_approved_lines, reset_sample_library_cache
from app.ai.safety import is_unsafe
from app.api.push import get_push_device_repo, reset_push_device_repo
from app.main import create_app
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from app.services.push_cadence import (
    DEFAULT_DAILY_CAP,
    DEFAULT_QUIET_END_HOUR,
    DEFAULT_QUIET_START_HOUR,
    HARD_DAILY_CAP,
    MUTE_24H_ACTION,
    MUTE_7D_ACTION,
    PUSH_CATEGORY_ID,
    QuietHours,
    daily_cap,
    in_quiet_hours,
    may_send_slot,
    mute_until_iso,
)
from app.services.push_copy import (
    build_morning_push_copy,
    contains_fear_language,
)
from app.services.push_dispatch import (
    MemoryPushDeviceRepository,
    MemoryReadingLookup,
    dispatch_timezone_pushes,
)
from app.tasks import push_notifications as push_tasks

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"


@pytest.fixture(autouse=True)
def _isolate():
    reset_push_device_repo()
    push_tasks.reset_reading_lookup()
    reset_sample_library_cache()
    memory = MemoryAPNsClient()
    set_apns_client(memory)
    yield memory
    reset_apns_client()
    reset_push_device_repo()
    push_tasks.reset_reading_lookup()
    reset_sample_library_cache()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "ns61-user") -> str:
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


# --- AC1: cadence caps ---


class TestCadenceCaps:
    def test_default_cap_is_one_without_evening(self):
        assert daily_cap(evening_wind_down_enabled=False) == DEFAULT_DAILY_CAP == 1
        assert daily_cap(evening_wind_down_enabled=True) == HARD_DAILY_CAP == 2

    def test_morning_only_by_default(self, _isolate: MemoryAPNsClient):
        devices = MemoryPushDeviceRepository()
        readings = MemoryReadingLookup()
        user_id = uuid4()
        devices.upsert(
            user_id=user_id,
            apns_token="a" * 64,
            timezone="Asia/Taipei",
            environment="sandbox",
            daily_push_enabled=True,
            evening_wind_down_enabled=False,
        )
        readings.put(user_id, date(2026, 10, 8), _sample_transit(), "溫柔的一句。")
        morning = datetime(2026, 10, 8, 0, 5, tzinfo=ZoneInfo("UTC"))  # 08:05 Taipei
        r1 = dispatch_timezone_pushes(
            timezone="Asia/Taipei",
            when=morning,
            devices=devices,
            readings=readings,
            slot="morning",
        )
        assert r1.sent == 1
        evening = datetime(2026, 10, 8, 12, 5, tzinfo=ZoneInfo("UTC"))  # 20:05 Taipei
        r2 = dispatch_timezone_pushes(
            timezone="Asia/Taipei",
            when=evening,
            devices=devices,
            readings=readings,
            slot="evening",
        )
        assert r2.sent == 0
        assert len(_isolate.sent) == 1

    def test_evening_opt_in_allows_second_push(self, _isolate: MemoryAPNsClient):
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
        devices.set_preferences(user_id=user_id, evening_wind_down_enabled=True)
        readings.put(user_id, date(2026, 10, 8), _sample_transit(), "溫柔的一句。")
        morning = datetime(2026, 10, 8, 0, 5, tzinfo=ZoneInfo("UTC"))
        evening = datetime(2026, 10, 8, 12, 5, tzinfo=ZoneInfo("UTC"))
        assert (
            dispatch_timezone_pushes(
                timezone="Asia/Taipei",
                when=morning,
                devices=devices,
                readings=readings,
                slot="morning",
            ).sent
            == 1
        )
        assert (
            dispatch_timezone_pushes(
                timezone="Asia/Taipei",
                when=evening,
                devices=devices,
                readings=readings,
                slot="evening",
            ).sent
            == 1
        )
        assert len(_isolate.sent) == 2
        # Hard cap: third attempt same day blocked.
        assert (
            dispatch_timezone_pushes(
                timezone="Asia/Taipei",
                when=evening,
                devices=devices,
                readings=readings,
                slot="evening",
            ).sent
            == 0
        )


# --- AC2: quiet hours ---


class TestQuietHours:
    def test_defaults(self):
        assert DEFAULT_QUIET_START_HOUR == 22
        assert DEFAULT_QUIET_END_HOUR == 7

    def test_overnight_window(self):
        when = datetime(2026, 10, 8, 15, 0, tzinfo=ZoneInfo("UTC"))  # 23:00 Taipei
        assert in_quiet_hours("Asia/Taipei", when, quiet=QuietHours(22, 7))
        morning = datetime(2026, 10, 8, 0, 5, tzinfo=ZoneInfo("UTC"))  # 08:05
        assert not in_quiet_hours("Asia/Taipei", morning, quiet=QuietHours(22, 7))

    def test_dispatch_skips_during_quiet_hours(self, _isolate: MemoryAPNsClient):
        devices = MemoryPushDeviceRepository()
        readings = MemoryReadingLookup()
        user_id = uuid4()
        devices.upsert(
            user_id=user_id,
            apns_token="d" * 64,
            timezone="Asia/Taipei",
            environment="sandbox",
            daily_push_enabled=True,
        )
        # Force quiet hours to cover morning so we can assert skip without waiting.
        devices.set_preferences(
            user_id=user_id, quiet_hours_start=0, quiet_hours_end=23
        )
        readings.put(user_id, date(2026, 10, 8), _sample_transit(), "hi")
        when = datetime(2026, 10, 8, 0, 5, tzinfo=ZoneInfo("UTC"))
        result = dispatch_timezone_pushes(
            timezone="Asia/Taipei",
            when=when,
            devices=devices,
            readings=readings,
            slot="morning",
        )
        assert result.sent == 0
        assert _isolate.sent == []

    def test_preferences_api_quiet_hours(self, client: TestClient):
        token = _login(client)
        _register(client, token)
        headers = {"Authorization": f"Bearer {token}"}
        prefs = client.get("/push/preferences", headers=headers)
        assert prefs.status_code == 200
        body = prefs.json()
        assert body["quiet_hours_start"] == "22:00"
        assert body["quiet_hours_end"] == "07:00"
        assert body["evening_wind_down_enabled"] is False

        patched = client.patch(
            "/push/preferences",
            headers=headers,
            json={
                "evening_wind_down_enabled": True,
                "quiet_hours_start": "23:00",
                "quiet_hours_end": "06:00",
            },
        )
        assert patched.status_code == 200, patched.text
        assert patched.json()["evening_wind_down_enabled"] is True
        assert patched.json()["quiet_hours_start"] == "23:00"
        assert patched.json()["quiet_hours_end"] == "06:00"


# --- AC3: copy rules ---


class TestCopyRules:
    @pytest.mark.parametrize(
        "bad",
        [
            "再不看會倒霉，錯過會後悔一辈子。",
            "命運已定，今天會生病。",
            "miss this and you'll regret missing it",
            "保證治好你的病",
        ],
    )
    def test_bans_fomo_fatalism_medical(self, bad: str):
        assert contains_fear_language(bad) or is_unsafe(bad)
        copy = build_morning_push_copy(
            transit_data=_sample_transit(),
            reading_text=bad,
        )
        assert not contains_fear_language(copy.body)
        assert not is_unsafe(copy.body)


# --- AC4: mute ---


class TestMuteActions:
    def test_mute_until_iso_24h_and_7d(self):
        now = datetime(2026, 10, 8, 12, 0, tzinfo=timezone.utc)
        u24 = mute_until_iso("24h", now=now)
        u7 = mute_until_iso("7d", now=now)
        assert datetime.fromisoformat(u24) - now == timedelta(hours=24)
        assert datetime.fromisoformat(u7) - now == timedelta(days=7)

    def test_mute_api_and_dispatch_skip(self, client: TestClient, _isolate: MemoryAPNsClient):
        token = _login(client, sub="mute-user")
        _register(client, token)
        headers = {"Authorization": f"Bearer {token}"}
        muted = client.post(
            "/push/mute",
            headers=headers,
            json={"duration": "24h", "reason": "notification_action"},
        )
        assert muted.status_code == 200, muted.text
        assert muted.json()["duration"] == "24h"
        assert muted.json()["mute_until"]

        repo = get_push_device_repo()
        # Find the only device and try morning dispatch.
        readings = MemoryReadingLookup()
        # user id from preference
        target = None
        for t in repo._by_token.values():
            target = t
        assert target is not None
        readings.put(target.user_id, date(2026, 10, 8), _sample_transit(), "ok")
        when = datetime(2026, 10, 8, 0, 5, tzinfo=ZoneInfo("UTC"))
        result = dispatch_timezone_pushes(
            timezone="Asia/Taipei",
            when=when,
            devices=repo,
            readings=readings,
            slot="morning",
        )
        assert result.sent == 0

    def test_may_send_blocked_when_muted(self):
        until = mute_until_iso(
            "24h", now=datetime(2026, 10, 8, 0, 0, tzinfo=timezone.utc)
        )
        ok, reason = may_send_slot(
            slot="morning",
            day_key="2026-10-08",
            morning_sent_on=None,
            evening_sent_on=None,
            evening_wind_down_enabled=False,
            daily_push_enabled=True,
            mute_until=until,
            timezone_name="Asia/Taipei",
            when=datetime(2026, 10, 8, 0, 5, tzinfo=ZoneInfo("UTC")),
        )
        assert ok is False
        assert reason == "muted"

    def test_action_ids_stable(self):
        assert MUTE_24H_ACTION == "MUTE_24H"
        assert MUTE_7D_ACTION == "MUTE_7D"
        assert PUSH_CATEGORY_ID == "northstar.daily.ethical"


# --- AC5: sample library ≥20 ---


class TestSampleLibraryTwenty:
    def test_at_least_twenty_approved_lines(self):
        lines = load_approved_lines()
        assert len(lines) >= 20
        assert all(line.approved for line in lines)
        for line in lines:
            assert not is_unsafe(line.text), line.id


# --- AC6: analytics + opt-out reason ---


class TestAnalyticsAndOptOut:
    def test_opt_out_reason_persisted(self, client: TestClient):
        token = _login(client, sub="optout-user")
        _register(client, token)
        headers = {"Authorization": f"Bearer {token}"}
        off = client.patch(
            "/push/preferences",
            headers=headers,
            json={
                "daily_push_enabled": False,
                "opt_out_reason": "too_many",
            },
        )
        assert off.status_code == 200, off.text
        assert off.json()["daily_push_enabled"] is False
        assert off.json()["opt_out_reason"] == "too_many"

    def test_ios_analytics_events_present(self):
        events = (IOS / "Analytics" / "AnalyticsEvent.swift").read_text(encoding="utf-8")
        assert 'case pushMute24h = "push_mute_24h"' in events
        assert 'case pushOptOut = "push_opt_out"' in events
        svc = (IOS / "Analytics" / "AnalyticsService.swift").read_text(encoding="utf-8")
        assert "trackPushMute24h" in svc or "pushMute24h" in svc
        assert "trackPushOptOut" in svc or "pushOptOut" in svc


class TestIOSContracts:
    def test_push_cadence_settings_and_categories(self):
        cadence = (IOS / "Services" / "PushCadenceSettings.swift").read_text(
            encoding="utf-8"
        )
        assert "quietHoursStartHour" in cadence
        assert "22" in cadence
        assert "eveningWindDownEnabled" in cadence

        assert "MUTE_24H" in cadence
        assert "MUTE_7D" in cadence
        assert "northstar.daily.ethical" in cadence

        push = (IOS / "Services" / "PushNotificationService.swift").read_text(
            encoding="utf-8"
        )
        assert "mute24hActionId" in push
        assert "mute7dActionId" in push
        assert "registerEthicalCategories" in push
        assert "/push/mute" in push or "mutePush" in push

        profile = (IOS / "Views" / "ProfileView.swift").read_text(encoding="utf-8")
        assert "安靜時段" in profile
        # NS-115 — Profile evening category label is 「晚間收束」 (prefs benefit copy).
        assert "晚間收束" in profile or "晚間收心" in profile or "eveningWindDown" in profile

        app = (IOS / "NorthStarApp.swift").read_text(encoding="utf-8")
        assert "registerEthicalCategories" in app
