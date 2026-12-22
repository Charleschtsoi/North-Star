"""NS-147 acceptance smoke — 合盤 「難處天氣」 friction composition.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

from app.services.hepan_friction import (
    APPROVED_FRICTION_LEADS_ZH,
    APPROVED_FRICTION_MOVES_ZH,
    BANNED_FRAGMENTS,
    DOOM_SAMPLES,
    EASE_FIXTURES,
    FALLBACK_LEAD_ZH,
    FREE_READABLE_ZH,
    FRICTION_FIXTURES,
    LOW_METER_MINIMUM,
    MOVE_TAPPED_ANALYTICS,
    MUTED_NOTE_ZH,
    OPTIONAL_CHIP_ZH,
    PROVENANCE_HOP_ZH,
    SHOWN_ANALYTICS,
    WEATHER_LABEL_ZH,
    band_for_score,
    contains_banned_fragment,
    evaluate_hepan_friction,
    moderation_rejects_doom,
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


# --- AC: HepanFrictionSignal thresholds documented; ≥2 low or primary 沖/刑 ---


def test_thresholds_and_band_mapping():
    assert LOW_METER_MINIMUM == 2
    assert band_for_score(70) == "smooth"
    assert band_for_score(50) == "notice"
    assert band_for_score(49) == "practice"

    both_notice = evaluate_hepan_friction(55, 58)
    assert both_notice.is_friction
    assert both_notice.trigger == "low_meters"
    assert both_notice.low_meter_count == 2
    assert not both_notice.has_primary_chong_xing

    one_practice = evaluate_hepan_friction(40, 78)
    assert one_practice.is_friction
    assert one_practice.trigger == "primary_chong_xing"
    assert one_practice.has_primary_chong_xing

    ease = evaluate_hepan_friction(82, 78)
    assert not ease.is_friction
    assert ease.trigger is None

    one_notice = evaluate_hepan_friction(72, 60)
    assert not one_notice.is_friction


def test_fixture_pack_sizes():
    assert len(FRICTION_FIXTURES) >= 5
    assert len(EASE_FIXTURES) >= 5
    for fixture in FRICTION_FIXTURES:
        result = evaluate_hepan_friction(int(fixture["bazi"]), int(fixture["ziwei"]))
        assert result.is_friction, fixture["id"]
    for fixture in EASE_FIXTURES:
        result = evaluate_hepan_friction(int(fixture["bazi"]), int(fixture["ziwei"]))
        assert not result.is_friction, fixture["id"]


# --- AC: ban list + moderation rejects doom ---


def test_ban_list_and_doom_moderation():
    for fragment in (
        "不合",
        "大凶",
        "注定分手",
        "soulmate %",
        "fate %",
        "無緣",
        "保證獲利",
    ):
        assert fragment in BANNED_FRAGMENTS
    for sample in DOOM_SAMPLES:
        assert moderation_rejects_doom(sample)
        assert contains_banned_fragment(sample)
    assert sanitize_lead("你們注定分手，不合婚") == FALLBACK_LEAD_ZH
    assert not contains_banned_fragment(APPROVED_FRICTION_LEADS_ZH[0])


# --- AC: soft copy 繁中; analytics event names ---


def test_copy_and_analytics_names():
    assert WEATHER_LABEL_ZH == "難處天氣"
    assert OPTIONAL_CHIP_ZH == "可選"
    assert MUTED_NOTE_ZH == "相處天氣，不是判決"
    assert FREE_READABLE_ZH == "免費可讀"
    assert PROVENANCE_HOP_ZH == "何以如此"
    assert SHOWN_ANALYTICS == "hepan_friction_shown"
    assert MOVE_TAPPED_ANALYTICS == "hepan_friction_optional_move_tapped"
    assert len(APPROVED_FRICTION_LEADS_ZH) >= 5
    assert len(APPROVED_FRICTION_MOVES_ZH) >= 5


# --- AC: iOS HepanFrictionSignal + composition view wired ---


def test_ios_hepan_friction_signal_model():
    model = _read("ios/NorthStar/Models/HepanFrictionSignal.swift")
    assert "enum HepanFrictionSignal" in model
    assert "lowMeterMinimum = 2" in model
    assert "難處天氣" in model
    assert "可選" in model
    assert "不合" in model
    assert "大凶" in model
    assert "注定分手" in model
    assert "soulmate %" in model
    assert "hepan_friction_shown" in model
    assert "hepan_friction_optional_move_tapped" in model
    assert "frictionFixtures" in model
    assert "easeFixtures" in model
    assert "doomSamples" in model
    assert "containsRomanticFatalism" in model
    # Birth / peer 忌 must not be part of SoftCopy surface strings.
    soft_block = model.split("enum SoftCopy")[1].split("// MARK:")[0]
    assert "出生" not in soft_block
    assert "忌" not in soft_block


def test_ios_hepan_friction_composition_view():
    view = _read("ios/NorthStar/Views/HepanFrictionCompositionView.swift")
    assert "HepanFrictionCompositionView" in view
    assert "hepanFriction.weatherLabel" in view
    assert "hepanFriction.lead" in view
    assert "hepanFriction.optionalMove" in view
    assert "hepanFriction.provenanceHop" in view
    assert "hepanFriction.freeReadable" in view
    assert "northStarCinnabar" not in view
    code = _code_lines(view)
    assert "soulmate" not in code.lower() or "banned" in view.lower()
    assert "出生" not in code
    # Never sharebait peer 忌 on the friction card.
    assert '"忌"' not in code


def test_match_home_wires_friction():
    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "HepanFrictionCompositionView" in match
    assert "HepanFrictionSignal.composition" in match
    assert "trackHepanFrictionShown" in match
    assert "trackHepanFrictionOptionalMoveTapped" in match
    assert "isFriction: friction != nil" in match
    # NS-133 / NS-67 remain available beside friction path.
    assert "HepanWhyProvenanceView" in match
    assert "HepanConversationPromptCard" in match
    # Birth fields never painted on friction surface wiring.
    assert "birthDate" not in match.split("HepanFrictionCompositionView")[1].split(
        "HepanRhythmScoreView"
    )[0]


def test_rhythm_score_view_mutes_on_friction():
    rhythm = _read("ios/NorthStar/Views/HepanRhythmScoreView.swift")
    assert "isFriction" in rhythm
    assert "HepanFrictionSignal.meterOpacity" in rhythm
    assert "northStarCinnabar" not in rhythm


def test_analytics_events_registered():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case hepanFrictionShown = "hepan_friction_shown"' in events
    assert 'case hepanFrictionOptionalMoveTapped = "hepan_friction_optional_move_tapped"' in events
    assert 'case .hepanFrictionShown: return "顯示難處天氣"' in events
    assert 'case .hepanFrictionOptionalMoveTapped: return "點擊難處可選"' in events
    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackHepanFrictionShown" in service
    assert "trackHepanFrictionOptionalMoveTapped" in service
    # Outside core funnel list.
    core_start = events.index("static let coreFunnel")
    core_end = events.index("]", core_start)
    core_block = events[core_start:core_end]
    assert "hepanFrictionShown" not in core_block
    assert "hepanFrictionOptionalMoveTapped" not in core_block


def test_xctest_exists():
    tests = _read("ios/NorthStarTests/HepanFrictionSignalTests.swift")
    assert "HepanFrictionSignalTests" in tests
    assert "testFrictionFixturesAllTrigger" in tests
    assert "testEaseFixturesNeverTriggerFriction" in tests
    assert "testBannedFragmentsCoverDoomAndFatePercent" in tests
    assert "testFriendshipLensNeverUpgradesToRomanticFatalism" in tests
    assert "testAnalyticsFrictionEventsOutsideCoreFunnel" in tests
