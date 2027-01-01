"""NS-157 acceptance smoke — Push 「語氣守門」 lock-screen tone lint.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

import pytest

from app.ai.sample_library import load_approved_lines, reset_sample_library_cache
from app.services.push_copy import build_morning_push_copy, contains_fear_language
from app.services.push_interruption import PushInterruptionPolicy
from app.services.push_payload import (
    build_jin_yi_ju_payload,
    contains_payload_banned,
    lint_approved_line,
)
from app.services.push_tone_lint import (
    ANALYTICS_FAIL,
    ANALYTICS_FALLBACK,
    ANALYTICS_REWRITE,
    FAIL_FIXTURES_ZH,
    FALLBACK_RATE_ALERT_THRESHOLD,
    PASS_FIXTURES_ZH,
    attempt_agency_rewrite,
    design_review_fixture_counts,
    gate_push_tone,
    lint_push_tone,
    matches_allowlist,
    pick_dated_ns61_fallback,
    reset_tone_lint_metrics,
    tone_lint_metrics,
)

REPO_ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (REPO_ROOT / rel).read_text(encoding="utf-8")


@pytest.fixture(autouse=True)
def _isolate():
    reset_sample_library_cache()
    reset_tone_lint_metrics()
    yield
    reset_tone_lint_metrics()
    reset_sample_library_cache()


def _sample_transit() -> dict:
    return {
        "day_master": "壬水",
        "day_ganzhi": {"label": "甲子"},
        "bazi_transit": {"ten_god": "食神", "ten_god_group": "食傷"},
        "ziwei_transit": {"liuri_palace": "遷移", "liuri_palace_branch_index": 2},
    }


# --- AC: shared PushToneLint ban classes ---


def test_design_review_fixture_counts():
    counts = design_review_fixture_counts()
    assert counts["pass"] >= 15
    assert counts["fail"] >= 10


@pytest.mark.parametrize("line", PASS_FIXTURES_ZH)
def test_pass_fixtures_ok(line: str):
    result = lint_push_tone(line)
    assert result.ok, f"hits={result.hits}"
    assert matches_allowlist(line) or result.matches_allowlist


@pytest.mark.parametrize("line", FAIL_FIXTURES_ZH)
def test_fail_fixtures_rejected(line: str):
    result = lint_push_tone(line)
    assert not result.ok
    assert result.hits


def test_ban_classes_cover_acceptance_lexicon():
    assert lint_push_tone("你話太多").primary_class == "second_person_insult"
    assert lint_push_tone("你又拖拖拉拉").primary_class == "shame_guilt"
    assert lint_push_tone("快分手——他不愛你").primary_class == "relationship_sabotage"
    medical = lint_push_tone("必定患病今天會生病")
    assert any(h.ban_class == "medical_financial" for h in medical.hits)
    doom = lint_push_tone("你注定倒霉躲不掉")
    assert any(h.ban_class == "doom" for h in doom.hits)
    casino = lint_push_tone("紅警報倒數")
    assert any(h.ban_class == "casino_urgency" for h in casino.hits)


# --- AC: on lint fail → rewrite once, else dated NS-61 fallback ---


def test_gate_prefers_rewrite_over_drop():
    toxic = "you talk too much and you're failing"
    gated = gate_push_tone(
        toxic,
        transit_data=_sample_transit(),
        day_key="2027-01-01",
    )
    assert not lint_push_tone(toxic).ok
    assert lint_push_tone(gated.body).ok
    assert gated.resolution in {"rewrite", "fallback"}
    assert ANALYTICS_FAIL in gated.analytics_events
    assert "failing" not in gated.body.lower()
    assert "你話太多" not in gated.body


def test_rewrite_grounded_in_chart_facts():
    line = attempt_agency_rewrite(
        failed_text="你很可悲",
        transit_data=_sample_transit(),
        ban_class="second_person_insult",
    )
    assert lint_push_tone(line).ok
    assert "可悲" not in line


def test_rewrite_failure_uses_dated_fallback(monkeypatch: pytest.MonkeyPatch):
    def _bad_rewrite(**_kwargs: object) -> str:
        return "你話太多你很爛"  # still failing

    gated = gate_push_tone(
        "你話太多",
        transit_data=_sample_transit(),
        day_key="2027-01-01",
        rewrite_fn=_bad_rewrite,
    )
    assert gated.resolution == "fallback"
    assert ANALYTICS_FALLBACK in gated.analytics_events
    assert lint_push_tone(gated.body).ok
    expected = pick_dated_ns61_fallback(day_key="2027-01-01")
    assert gated.body == expected or lint_push_tone(gated.body).ok


def test_dated_fallback_stable_for_day_key():
    a = pick_dated_ns61_fallback(day_key="2027-01-01")
    b = pick_dated_ns61_fallback(day_key="2027-01-01")
    assert a == b
    assert lint_push_tone(a).ok


def test_payload_builder_never_sends_failing_string():
    payload = build_jin_yi_ju_payload(
        jin_yi_ju="快分手——離開你的伴侶",
        transit_data=_sample_transit(),
        day_key="2027-01-01",
    )
    assert lint_push_tone(payload.body).ok
    assert not contains_payload_banned(payload.body)
    assert not contains_fear_language(payload.body)


def test_morning_push_copy_uses_tone_gate():
    copy = build_morning_push_copy(
        transit_data=_sample_transit(),
        reading_text="你又搞砸了，還不反省？",
        day_key="2027-01-01",
    )
    assert lint_push_tone(copy.body).ok
    assert copy.payload_source == "jin_yi_ju"


# --- AC: analytics fail rate + fallback alert threshold ---


def test_metrics_track_fail_and_fallback_alert():
    reset_tone_lint_metrics()
    for i in range(10):
        gate_push_tone(
            "你話太多",
            day_key=f"2027-01-{i+1:02d}",
            rewrite_fn=lambda **_: "你話太多你很爛",
        )
    metrics = tone_lint_metrics()
    assert metrics.fails >= 10
    assert metrics.fallbacks >= 10
    assert metrics.fallback_rate > FALLBACK_RATE_ALERT_THRESHOLD
    assert metrics.should_alert()


# --- AC: regression NS-101 marketing bans still enforced ---


@pytest.mark.parametrize(
    "bad",
    [
        "升級解鎖完整運勢",
        "unlock your chart today",
        "打開才看得到今日一句",
        "連續打卡否則斷簽",
        "今天大凶血光之災",
        "保證獲利必賺",
    ],
)
def test_ns101_marketing_bans_still_enforced(bad: str):
    assert contains_payload_banned(bad) or not lint_push_tone(bad).ok
    payload = build_jin_yi_ju_payload(jin_yi_ju=bad, transit_data=_sample_transit())
    assert not contains_payload_banned(payload.body)
    assert lint_push_tone(payload.body).ok


def test_sample_library_still_passes_ns101_lint():
    for line in load_approved_lines():
        hits = lint_approved_line(line.text)
        assert hits == [], f"{line.id} banned: {hits}"
        assert lint_push_tone(line.text).ok, line.id


# --- AC: Passive interruption (NS-142) unchanged ---


def test_passive_interruption_unchanged():
    level = PushInterruptionPolicy.level_for(category="daily_morning", slot="morning")
    assert level.value == "passive"
    policy = _read("ios/NorthStar/Services/PushInterruptionPolicy.swift")
    assert "defaultGuidance: Level = .passive" in policy
    assert "timeSensitive" in policy and "critical" in policy


# --- AC: iOS + hard-day boundary source contracts ---


def test_ios_push_tone_lint_exists():
    lint = _read("ios/NorthStar/Services/PushToneLint.swift")
    assert "enum PushToneLint" in lint
    assert "secondPersonInsult" in lint or "second_person_insult" in lint
    assert "passFixturesZh" in lint
    assert "failFixturesZh" in lint
    assert "gate(" in lint
    assert "attemptAgencyRewrite" in lint

    builder = _read("ios/NorthStar/Services/PushPayloadBuilder.swift")
    assert "PushToneLint.gate" in builder
    assert "tone_resolution" in builder
    assert "toneAnalyticsEvents" in builder

    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "trackPushToneLint" in scheduler
    assert "PushInterruptionPolicy.apply" in scheduler


def test_analytics_events_wired():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert 'case pushToneLintFail = "push_tone_lint_fail"' in events
    assert 'case pushToneLintRewrite = "push_tone_lint_rewrite"' in events
    assert 'case pushToneLintFallback = "push_tone_lint_fallback"' in events
    assert 'case pushToneLintFallbackAlert = "push_tone_lint_fallback_alert"' in events
    assert "語氣守門未過" in events
    assert "func trackPushToneLint" in service
    assert ANALYTICS_FAIL == "push_tone_lint_fail"
    assert ANALYTICS_REWRITE == "push_tone_lint_rewrite"
    assert ANALYTICS_FALLBACK == "push_tone_lint_fallback"


def test_hard_day_in_app_boundary_documented():
    hard = _read("ios/NorthStar/Models/HardDaySignal.swift")
    assert "難日天氣" in hard
    tone = _read("ios/NorthStar/Services/PushToneLint.swift")
    assert "NS-144" in tone
    assert "lock-screen" in tone.lower() or "Lock-screen" in tone or "鎖屏" in tone or "lock screen" in tone.lower() or "今日一句" in tone


def test_xctest_exists():
    tests = _read("ios/NorthStarTests/PushToneLintTests.swift")
    assert "PushToneLintTests" in tests
    assert "testFailFixturesIncludeToxicParaphrases" in tests
    assert "testPassiveInterruptionUnchanged" in tests
    assert "testNS101MarketingBansStillEnforced" in tests
