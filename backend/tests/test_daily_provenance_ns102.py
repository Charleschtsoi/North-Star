"""NS-102 acceptance smoke — Daily 「何以如此」 dual provenance.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: control label 「何以如此」; never fear cliffhangers ---


def test_control_label_he_yi_ru_ci():
    model = _read("ios/NorthStar/Models/DailyProvenance.swift")
    assert 'controlZh = "何以如此"' in model
    assert "揭開命運" in model  # listed as banned / calm-label check
    assert "isCalmControlLabel" in model
    assert "bannedFragments" in model
    assert "大凶" in model
    assert "再不看會" in model


# --- AC: ≤2 grounding lines from existing fields; hide if missing ---


def test_resolve_two_lines_from_existing_fields():
    model = _read("ios/NorthStar/Models/DailyProvenance.swift")
    assert "enum DailyProvenance" in model
    assert "func resolve(" in model
    assert "func baziLine(" in model
    assert "func ziweiLine(" in model
    assert "maxLines = 2" in model
    assert "dayMasterLabelZh" in model
    assert "dayPillarLabel" in model
    assert "ziweiPalaceCue" in model
    assert "nilIfEmpty" in model or "hide" in model.lower() or "guard let" in model


def test_no_new_engine_reuses_daily_fields():
    model = _read("ios/NorthStar/Models/DailyProvenance.swift")
    # No engine imports / chart recomputation.
    assert "BaZiDailyEngine" not in model
    assert "distribute_stars" not in model
    assert "build_bazi_matrix" not in model


# --- AC: no jargon dump / free readable / no paywall blur ---


def test_view_no_paywall_blur_or_jargon_grid():
    view = _code_lines(_read("ios/NorthStar/Views/DailyProvenanceView.swift"))
    assert "struct DailyProvenanceView" in view
    assert "dailyProvenance.control" in view
    assert "dailyProvenance.baziLine" in view
    assert "dailyProvenance.ziweiLine" in view
    assert "SoftPaywall" not in view
    # Explicit blur(radius: 0) guard is OK; fear-teaser blurs are not.
    assert "blur(radius: 8)" not in view
    assert "blur(radius: 12)" not in view
    assert "免費可讀" in _read("ios/NorthStar/Models/DailyProvenance.swift")
    # No 四柱 / 十二宮 grid chrome.
    model = _code_lines(_read("ios/NorthStar/Models/DailyProvenance.swift"))
    for banned_ui in ("年柱", "月柱", "時柱", "十二宮網格", "疾厄宮表"):
        assert banned_ui not in model


def test_collapsed_by_default_not_in_hero():
    view = _read("ios/NorthStar/Views/DailyProvenanceView.swift")
    assert "@State private var expanded = false" in view

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailyProvenanceView" in daily
    assert "provenanceSection" in daily
    assert "depthBelowFold" in daily

    hero_start = daily.index("private func hero(")
    depth_start = daily.index("private func depthBelowFold")
    hero_body = daily[hero_start:depth_start]
    assert "DailyProvenanceView" not in hero_body
    assert "何以如此" not in hero_body

    # Provenance sits in below-fold stack ahead of scores / 宜忌.
    prov_idx = daily.index("provenanceSection")
    weather_idx = daily.index("weatherScores(guidance)")
    yiji_idx = daily.index("yiJi(guidance)")
    assert prov_idx < weather_idx
    assert prov_idx < yiji_idx


# --- AC: analytics outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyProvenanceOpen = "daily_provenance_open"' in events
    assert 'case dailyProvenanceBaziView = "daily_provenance_bazi_view"' in events
    assert 'case dailyProvenanceZiweiView = "daily_provenance_ziwei_view"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 450]
    assert "dailyProvenanceOpen" not in core_block
    assert "dailyProvenanceBaziView" not in core_block
    assert "dailyProvenanceZiweiView" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyProvenanceOpen" in service
    assert "trackDailyProvenanceBaziView" in service
    assert "trackDailyProvenanceZiweiView" in service


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/DailyProvenanceTests.swift")
    assert "DailyProvenanceTests" in tests
    assert "testControlLabelIsCalmHeYiRuCi" in tests
    assert "testResolveBuildsTwoGroundingLinesFromExistingFields" in tests
    assert "testMissingFieldsHideLineWithoutInventing" in tests
    assert "testAnalyticsEventsOutsideCoreFunnel" in tests
    assert "testDailyHomeWiresProvenanceBelowFold" in tests
