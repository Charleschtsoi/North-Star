"""NS-101 acceptance smoke — Push 「今日一句」 payload contract.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import date, datetime
from pathlib import Path
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.ai.sample_library import load_approved_lines, reset_sample_library_cache
from app.api.push import reset_push_device_repo
from app.main import create_app
from app.services.apns import MemoryAPNsClient, reset_apns_client, set_apns_client
from app.services.push_copy import build_morning_push_copy, contains_fear_language
from app.services.push_dispatch import (
    MemoryPushDeviceRepository,
    MemoryReadingLookup,
    dispatch_timezone_pushes,
)
from app.services.push_payload import (
    MAX_BODY_CHARS,
    PAYLOAD_SOURCE,
    build_jin_yi_ju_payload,
    contains_payload_banned,
    lint_approved_line,
    truncate_faithfully,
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


def _sample_transit() -> dict:
    return {
        "day_master": "甲木",
        "day_ganzhi": {"label": "甲子"},
        "bazi_transit": {"ten_god": "食神", "ten_god_group": "食傷"},
        "ziwei_transit": {"liuri_palace": "遷移", "liuri_palace_branch_index": 2},
        "one_liner": "今天先對自己說清楚一句真話，外面的節奏會輕很多。",
    }


# --- AC: single content source = 「今日一句」 ---


def test_body_is_jin_yi_ju_not_bait_composite():
    lead = "今天先對自己說清楚一句真話，外面的節奏會輕很多。"
    payload = build_jin_yi_ju_payload(
        jin_yi_ju=lead,
        transit_data=_sample_transit(),
    )
    assert payload.body == lead or payload.body.startswith(lead[:20])
    assert payload.payload_source == PAYLOAD_SOURCE
    # Must NOT force dual bait composite onto the lock screen.
    assert "紫微入遷移 ·" not in payload.body
    assert "unlock" not in payload.body.lower()


def test_build_morning_push_copy_delegates_to_contract():
    transit = _sample_transit()
    copy = build_morning_push_copy(
        transit_data=transit,
        reading_text=transit["one_liner"],
        day_key="2026-11-06",
    )
    assert copy.body == transit["one_liner"]
    assert copy.payload_source == "jin_yi_ju"
    assert "payload_source=jin_yi_ju" in copy.deep_link
    assert copy.bazi_fragment  # dual metadata retained
    assert "紫微" in copy.ziwei_fragment


def test_faithful_truncation_under_50_chars():
    long_line = "甲" * 80
    cut = truncate_faithfully(long_line, max_chars=MAX_BODY_CHARS)
    assert len(cut) <= MAX_BODY_CHARS + 1  # ellipsis
    assert cut.endswith("…")
    payload = build_jin_yi_ju_payload(jin_yi_ju=long_line, transit_data=_sample_transit())
    assert len(payload.body) <= MAX_BODY_CHARS + 1


# --- AC: title soft identity ---


def test_title_is_brand_or_day_master():
    payload = build_jin_yi_ju_payload(
        jin_yi_ju="今天慢一點也仍然在路上。",
        transit_data=_sample_transit(),
    )
    assert payload.title.startswith("北辰")
    assert "甲木" in payload.title or "今天這一句" in payload.title
    assert "升級" not in payload.title
    assert "unlock" not in payload.title.lower()


# --- AC: hard bans in payload QA lint ---


@pytest.mark.parametrize(
    "bad",
    [
        "升級解鎖完整運勢",
        "unlock your chart today",
        "open to see what's coming",
        "打開才看得到今日一句",
        "連續打卡否則斷簽",
        "今天大凶血光之災",
        "保證獲利必賺",
        "paywall trial 免費試用",
    ],
)
def test_payload_bans_upsell_fomo_fear(bad: str):
    assert contains_payload_banned(bad)
    payload = build_jin_yi_ju_payload(jin_yi_ju=bad, transit_data=_sample_transit())
    assert not contains_payload_banned(payload.body)
    assert not contains_fear_language(payload.body)


# --- AC: remote dispatch obeys contract ---


def test_remote_dispatch_payload_source_and_deep_link(_isolate: MemoryAPNsClient):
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
    when = datetime(2026, 11, 6, 0, 5, tzinfo=ZoneInfo("UTC"))
    transit = _sample_transit()
    readings.put(user_id, date(2026, 11, 6), transit, transit["one_liner"])

    result = dispatch_timezone_pushes(
        timezone="Asia/Taipei",
        when=when,
        devices=devices,
        readings=readings,
    )
    assert result.sent == 1
    msg = _isolate.sent[0]
    assert msg.body == transit["one_liner"]
    assert msg.payload.get("payload_source") == "jin_yi_ju"
    assert "daily" in (msg.payload.get("deep_link") or "")
    assert "paywall" not in (msg.body or "").lower()


# --- AC: sample library ≥10 new push-ready lines; CI fails on bans ---


def test_sample_library_has_ns101_push_lines():
    reset_sample_library_cache()
    lines = [
        line
        for line in load_approved_lines()
        if line.kind == "push" and "NS-101" in (line.source or "")
    ]
    assert len(lines) >= 10
    for line in load_approved_lines():
        hits = lint_approved_line(line.text)
        assert hits == [], f"{line.id} banned: {hits}"


# --- AC: iOS builder + analytics + deep-link contracts (source smoke) ---


def test_ios_push_payload_builder_exists():
    builder = _read("ios/NorthStar/Services/PushPayloadBuilder.swift")
    assert "enum PushPayloadBuilder" in builder
    assert 'payloadSource = "jin_yi_ju"' in builder
    assert "maxBodyChars = 50" in builder
    assert "升級" in builder and "unlock" in builder
    assert "open to see" in builder or "打開才看得到" in builder
    assert "deepLinkURL" in builder
    assert "PendingOpen" in builder


def test_scheduler_uses_payload_builder():
    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "morningPushPayload" in scheduler
    assert "PushPayloadBuilder" in scheduler or "payload.title" in scheduler
    assert "payload.userInfo" in scheduler


def test_guidance_library_body_is_headline():
    lib = _read("ios/NorthStar/Services/DailyGuidanceLibrary.swift")
    assert "PushPayloadBuilder.buildMorning" in lib
    assert "g.headline" in lib or "guidance.headline" in lib
    # Obsolete dual bait merge must not drive morning body.
    assert "mergingZiwei(into: rawBody" not in lib


def test_app_delegate_opens_daily_on_tap():
    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "trackPushTapped" in app
    assert "PushPayloadBuilder.openDailyNotification" in app
    assert "payload_source" in app
    assert "PendingOpen.store" in app


def test_daily_open_carries_payload_source():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "consumePayloadSource" in daily
    assert 'source: "push"' in daily
    assert "payloadSource" in daily

    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'pushTapped = "push_tapped"' in events
    # Outside coreFunnel (retention companion).
    assert ".pushTapped" not in events.split("coreFunnel")[1].split("]")[0]

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackPushTapped" in service
    assert "payload_source" in service
    assert "trackDailyOpen(source: String = \"tab\", payloadSource" in service or (
        "payloadSource: String?" in service
    )


def test_no_paywall_before_daily_in_push_path():
    app = _read("ios/NorthStar/NorthStarApp.swift")
    # Tap path must not present SoftPaywall / Entitlement gate before Daily.
    tap_block = app.split("didReceive response")[1].split("willPresent")[0]
    assert "SoftPaywall" not in tap_block
    assert "paywall" not in tap_block.lower()
    assert "openDailyNotification" in tap_block
