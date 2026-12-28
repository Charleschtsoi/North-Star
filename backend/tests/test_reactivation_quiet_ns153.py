"""NS-153 acceptance smoke — 「先安靜一陣子」 re-activation quiet exit.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import datetime, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.api.push import get_push_device_repo, reset_push_device_repo
from app.main import create_app
from app.services import jieqi_reinvite as jr
from app.services import reactivation_quiet as rq
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from engine.calendar.solar_terms import BEIJING_TZ

REPO_ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (REPO_ROOT / rel).read_text(encoding="utf-8")


@pytest.fixture(autouse=True)
def _isolate():
    reset_push_device_repo()
    memory = MemoryAPNsClient()
    set_apns_client(memory)
    yield memory
    reset_apns_client()
    reset_push_device_repo()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "ns153-user") -> str:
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


# --- AC: reactivation_touch types distinct from morning ---


def test_reactivation_touch_types_distinct():
    assert "jieqi_reinvite" in rq.REACTIVATION_TOUCH_TYPES
    assert "kind_value_restatement" in rq.REACTIVATION_TOUCH_TYPES
    assert rq.is_reactivation_touch("jieqi_reinvite", None)
    assert rq.is_reactivation_touch(None, "kind_value_restatement")
    assert not rq.is_reactivation_touch("morning", None)
    assert not rq.is_reactivation_touch("evening", "daily_morning")

    model = _read("ios/NorthStar/Models/ReactivationQuiet.swift")
    assert "enum ReactivationQuietSettings" in model
    assert "jieqi_reinvite" in model
    assert "kind_value_restatement" in model
    assert "morning" in model.lower()
    assert "48" in model
    assert "defaultIgnoreThreshold = 2" in model


# --- AC: ignore signal — dismiss OR no open within 48h ---


def test_ignore_window_48h_documented():
    assert rq.IGNORE_WINDOW_HOURS == 48
    sent = datetime(2026, 3, 1, 8, 0, tzinfo=ZoneInfo("Asia/Taipei"))
    assert rq.should_count_delivered_as_ignored(
        sent_at=sent,
        engaged_at=None,
        now=sent + timedelta(hours=48),
    )
    assert not rq.should_count_delivered_as_ignored(
        sent_at=sent,
        engaged_at=sent + timedelta(hours=1),
        now=sent + timedelta(hours=48),
    )
    assert not rq.should_count_delivered_as_ignored(
        sent_at=sent,
        engaged_at=None,
        now=sent + timedelta(hours=47),
    )


# --- AC: M=2 → reactivation_quiet_active ---


def test_two_ignores_enter_quiet():
    assert rq.DEFAULT_IGNORE_THRESHOLD == 2
    r1 = rq.next_streak_after_ignore(
        current_streak=0,
        last_ignored_touch_id=None,
        touch_id="term-a",
        quiet_active=False,
    )
    assert r1.streak == 1
    assert r1.entered_quiet is False

    r2 = rq.next_streak_after_ignore(
        current_streak=1,
        last_ignored_touch_id="term-a",
        touch_id="term-b",
        quiet_active=False,
    )
    assert r2.streak == 2
    assert r2.entered_quiet is True

    same = rq.next_streak_after_ignore(
        current_streak=1,
        last_ignored_touch_id="term-a",
        touch_id="term-a",
        quiet_active=False,
    )
    assert same.already_counted is True
    assert same.streak == 1


def test_should_skip_while_quiet():
    assert rq.should_skip_reactivation_outbound(quiet_active=True)
    assert not rq.should_skip_reactivation_outbound(quiet_active=False)


# --- AC: gate NS-152 節氣 on reactivation_quiet ---


def test_jieqi_evaluate_blocked_when_quiet():
    last_open = datetime(2026, 2, 10, 12, 0, tzinfo=BEIJING_TZ)
    now = datetime(2026, 2, 25, 12, 0, tzinfo=BEIJING_TZ)
    decision = jr.evaluate(
        last_open_day_key="2026-02-10",
        today_key="2026-02-25",
        last_open_at=last_open,
        now=now,
        is_paused=False,
        reactivation_quiet_active=True,
    )
    assert decision.eligible is False
    assert decision.reason == "reactivation_quiet"


def test_jieqi_still_eligible_when_not_quiet():
    last_open = datetime(2026, 2, 10, 12, 0, tzinfo=BEIJING_TZ)
    now = datetime(2026, 2, 25, 12, 0, tzinfo=BEIJING_TZ)
    decision = jr.evaluate(
        last_open_day_key="2026-02-10",
        today_key="2026-02-25",
        last_open_at=last_open,
        now=now,
        is_paused=False,
        reactivation_quiet_active=False,
    )
    assert decision.eligible is True
    assert decision.reason == "eligible"


# --- AC: calm copy; no urgency escalation ---


def test_quiet_notice_guilt_free():
    assert not rq.contains_banned(rq.QUIET_NOTICE_ZH)
    assert not rq.contains_banned(rq.PROFILE_STATUS_ZH)
    assert "安靜一陣子" in rq.QUIET_NOTICE_ZH
    assert rq.PROFILE_STATUS_ZH == "再啟通知：等你回來再說"
    assert rq.RESUME_CTA_ZH == "恢復季節提醒"
    assert rq.contains_banned("再不回來就錯過了")
    assert rq.contains_banned("last chance discount")


# --- AC: exit resets; precedence documented ---


def test_exit_quiet_resets_counter():
    streak, active = rq.exit_quiet_on_meaningful_open()
    assert streak == 0
    assert active is False


def test_outbound_precedence_order():
    order = rq.outbound_precedence()
    assert order.index("pause") < order.index("mute")
    assert order.index("mute") < order.index("reactivation_quiet")
    assert order.index("reactivation_quiet") < order.index("jieqi_eligibility")
    assert order.index("jieqi_eligibility") < order.index("morning_cooldown")


# --- AC: analytics event names ---


def test_analytics_event_names():
    assert rq.IGNORE_COUNT_ANALYTICS == "reactivation_ignore_count"
    assert rq.QUIET_ENTERED_ANALYTICS == "reactivation_quiet_entered"
    assert rq.QUIET_EXITED_ANALYTICS == "reactivation_quiet_exited"
    assert rq.OPT_OUT_ANALYTICS == "push_opt_out"

    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case reactivationIgnoreCount = "reactivation_ignore_count"' in events
    assert 'case reactivationQuietEntered = "reactivation_quiet_entered"' in events
    assert 'case reactivationQuietExited = "reactivation_quiet_exited"' in events
    assert 'case .reactivationQuietEntered: return "進入再啟安靜"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 400]
    assert "reactivationQuietEntered" not in core_block


# --- AC: iOS wiring — scheduler cancel + Daily open exit; NS-114 not swallowed ---


def test_ios_wiring_does_not_swallow_morning_cooldown():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "cancelPendingReactivationForQuiet" in scheduler
    assert "skipReactivationQuiet" in scheduler
    assert "wantsJieQi" in scheduler
    assert "skipMorningForCooldown" in scheduler
    # 節氣 may fire while morning cooldown is active.
    assert "NS-153" in scheduler

    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "isReactivationDismiss" in app
    assert "trackReactivationQuietEntered" in app

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "recordMeaningfulOpen" in daily
    assert "trackReactivationQuietExited" in daily

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "再啟通知：等你回來再說" in profile or "profileStatusZh" in profile
    assert "resumeReactivationQuiet" in profile

    jieqi = _read("ios/NorthStar/Models/JieQiReinvite.swift")
    assert "reactivationQuietActive" in jieqi
    assert "reactivation_quiet" in jieqi


# --- AC: API sync ---


def test_reactivation_quiet_sync_api(client: TestClient):
    token = _login(client)
    _register(client, token)
    headers = {"Authorization": f"Bearer {token}"}

    enter = client.post(
        "/push/reactivation-quiet",
        headers=headers,
        json={
            "quiet_active": True,
            "ignore_streak": 2,
            "touch_id": "2026-02-04#0",
            "signal": "dismissed",
            "timezone": "Asia/Taipei",
        },
    )
    assert enter.status_code == 200, enter.text
    body = enter.json()
    assert body["quiet_active"] is True
    assert body["ignore_streak"] == 2
    assert body["daily_push_enabled"] is True

    exit_resp = client.post(
        "/push/reactivation-quiet",
        headers=headers,
        json={
            "quiet_active": False,
            "ignore_streak": 0,
            "signal": "daily_open",
            "timezone": "Asia/Taipei",
        },
    )
    assert exit_resp.status_code == 200, exit_resp.text
    assert exit_resp.json()["quiet_active"] is False
    assert exit_resp.json()["ignore_streak"] == 0


def test_morning_cooldown_api_still_independent(client: TestClient):
    """NS-153 must not break NS-114 morning cooldown sync."""
    token = _login(client, sub="ns153-cooldown")
    _register(client, token)
    headers = {"Authorization": f"Bearer {token}"}
    resp = client.post(
        "/push/cooldown",
        headers=headers,
        json={
            "cooldown_active": True,
            "morning_ignore_streak": 3,
            "day_key": "2026-03-01",
            "signal": "dismissed",
            "timezone": "Asia/Taipei",
        },
    )
    assert resp.status_code == 200, resp.text
    assert resp.json()["cooldown_active"] is True
