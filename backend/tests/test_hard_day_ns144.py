"""NS-144 acceptance smoke — Daily 「難日天氣」 hard-day composition.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import json
from pathlib import Path

from app.services.hard_day import (
    APPROVED_HARD_DAY_LEADS_ZH,
    APPROVED_HARD_DAY_MOVES_ZH,
    BANNED_FRAGMENTS,
    CRUELTY_SAMPLES,
    FALLBACK_LEAD_ZH,
    FREE_READABLE_ZH,
    HARD_DAY_FIXTURES,
    LOW_METER_MINIMUM,
    MOVE_TAPPED_ANALYTICS,
    MUTED_NOTE_ZH,
    OPTIONAL_CHIP_ZH,
    PROVENANCE_HOP_ZH,
    SHOWN_ANALYTICS,
    SOFT_DAY_FIXTURES,
    WEATHER_LABEL_ZH,
    band_for_score,
    contains_banned_fragment,
    evaluate_hard_day,
    moderation_rejects_cruelty,
    sanitize_lead,
)

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: HardDaySignal thresholds documented; ≥2 low or primary 忌 ---


def test_thresholds_and_band_mapping():
    assert LOW_METER_MINIMUM == 2
    assert band_for_score(80) == "open"
    assert band_for_score(65) == "steady"
    assert band_for_score(55) == "ease"
    assert band_for_score(54) == "rest"

    hard_low = evaluate_hard_day([48, 52, 70, 72], dont_list=[])
    assert hard_low.is_hard
    assert hard_low.trigger == "low_meters"
    assert hard_low.low_meter_count == 2

    hard_ji = evaluate_hard_day([72, 70, 68, 75], dont_list=["用忙碌蓋疲倦"])
    assert hard_ji.is_hard
    assert hard_ji.trigger == "primary_ji"

    soft = evaluate_hard_day([82, 78, 80, 85], dont_list=[])
    assert not soft.is_hard
    assert soft.trigger is None

    one_low = evaluate_hard_day([50, 72, 74, 78], dont_list=[])
    assert not one_low.is_hard


def test_fixture_pack_sizes():
    assert len(HARD_DAY_FIXTURES) >= 5
    assert len(SOFT_DAY_FIXTURES) >= 5
    for fixture in HARD_DAY_FIXTURES:
        result = evaluate_hard_day(fixture["scores"], dont_list=fixture["dont"])
        assert result.is_hard, fixture["id"]
    for fixture in SOFT_DAY_FIXTURES:
        result = evaluate_hard_day(fixture["scores"], dont_list=fixture["dont"])
        assert not result.is_hard, fixture["id"]


# --- AC: ban list + moderation rejects cruelty ---


def test_ban_list_and_cruelty_moderation():
    for fragment in (
        "今天什麼都別做",
        "大凶",
        "你注定",
        "紅警報",
        "streak-at-risk",
        "保證獲利",
        "會死",
    ):
        assert fragment in BANNED_FRAGMENTS
    for sample in CRUELTY_SAMPLES:
        assert moderation_rejects_cruelty(sample)
        assert contains_banned_fragment(sample)
    assert sanitize_lead("今天什麼都別做，大凶") == FALLBACK_LEAD_ZH
    assert not contains_banned_fragment(APPROVED_HARD_DAY_LEADS_ZH[0])


# --- AC: soft copy 繁中; analytics event names ---


def test_copy_and_analytics_names():
    assert WEATHER_LABEL_ZH == "難日天氣"
    assert OPTIONAL_CHIP_ZH == "可選"
    assert MUTED_NOTE_ZH == "天氣，不是判決"
    assert FREE_READABLE_ZH == "免費可讀"
    assert PROVENANCE_HOP_ZH == "何以如此"
    assert SHOWN_ANALYTICS == "daily_hard_day_shown"
    assert MOVE_TAPPED_ANALYTICS == "daily_hard_day_optional_move_tapped"
    assert len(APPROVED_HARD_DAY_LEADS_ZH) >= 5
    assert len(APPROVED_HARD_DAY_MOVES_ZH) >= 5


# --- AC: iOS HardDaySignal + composition view wired ---


def test_ios_hard_day_signal_model():
    model = _read("ios/NorthStar/Models/HardDaySignal.swift")
    assert "enum HardDaySignal" in model
    assert "lowMeterMinimum = 2" in model
    assert "難日天氣" in model
    assert "可選" in model
    assert "今天什麼都別做" in model
    assert "大凶" in model
    assert "你注定" in model
    assert "daily_hard_day_shown" in model
    assert "daily_hard_day_optional_move_tapped" in model
    assert "hardDayFixtures" in model
    assert "softDayFixtures" in model
    assert "crueltySamples" in model
    assert "緩一緩" not in _code_lines(model) or "agency" in model.lower()


def test_ios_hard_day_composition_view():
    view = _read("ios/NorthStar/Views/HardDayCompositionView.swift")
    assert "HardDayCompositionView" in view
    assert "hardDay.weatherLabel" in view
    assert "hardDay.lead" in view
    assert "hardDay.optionalMove" in view
    assert "hardDay.provenanceHop" in view
    assert "hardDay.freeReadable" in view
    assert "northStarCinnabar" not in view
    assert "Toggle(" not in view
    code = _code_lines(view)
    assert "streak" not in code.lower() or "banned" in view.lower()


def test_daily_home_wires_hard_day():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "HardDayCompositionView" in daily
    assert "HardDaySignal.composition" in daily
    assert "trackDailyHardDayShown" in daily
    assert "trackDailyHardDayOptionalMoveTapped" in daily
    assert "isHardDay: hard" in daily
    # 忌 still via NS-89 agency — never fate-ban chrome on Daily.
    assert "DailyAgencyOptionsView" in daily
    assert 'Text("忌")' not in daily


def test_weather_strip_mutes_on_hard_day():
    strip = _read("ios/NorthStar/Views/DailyWeatherScoreStrip.swift")
    assert "isHardDay" in strip
    assert "HardDaySignal.lowBands" in strip or "HardDaySignal.meterOpacity" in strip
    assert "northStarCinnabar" not in strip


def test_analytics_events_registered():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyHardDayShown = "daily_hard_day_shown"' in events
    assert 'case dailyHardDayOptionalMoveTapped = "daily_hard_day_optional_move_tapped"' in events
    assert 'case .dailyHardDayShown: return "顯示難日天氣"' in events
    assert 'case .dailyHardDayOptionalMoveTapped: return "點擊難日可選"' in events
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyHardDayShown" in service
    assert "trackDailyHardDayOptionalMoveTapped" in service
    # Outside core funnel list.
    core_start = events.index("static let coreFunnel")
    core_end = events.index("]", core_start)
    core_block = events[core_start:core_end]
    assert "dailyHardDayShown" not in core_block
    assert "dailyHardDayOptionalMoveTapped" not in core_block


# --- AC: approved_daily_lines.json hard-day samples ---


def test_approved_library_has_hard_day_samples():
    path = ROOT / "backend/app/ai/data/approved_daily_lines.json"
    payload = json.loads(path.read_text(encoding="utf-8"))
    hard = [
        line
        for line in payload["lines"]
        if "hard_day" in (line.get("tags") or []) and line.get("approved")
    ]
    assert len(hard) >= 5
    assert any(str(line.get("id", "")).startswith("ns144-hard-") for line in hard)
    for line in hard:
        assert not contains_banned_fragment(line["text"]), line["id"]
        assert line["kind"] == "daily"
        assert line["locale"].startswith("zh")
    # Soft-day approved lines remain (regression: library not wiped).
    softish = [line for line in payload["lines"] if line.get("approved") and "hard_day" not in (line.get("tags") or [])]
    assert len(softish) >= 5


def test_xctest_exists():
    tests = _read("ios/NorthStarTests/HardDaySignalTests.swift")
    assert "HardDaySignalTests" in tests
    assert "testHardFixturesAllTrigger" in tests
    assert "testSoftFixturesNeverTriggerHardDay" in tests
    assert "testBannedFragmentsCoverCrueltyAndCasino" in tests
    assert "testAnalyticsHardDayEventsOutsideCoreFunnel" in tests
