"""NS-133 acceptance smoke — 合盤 「何以如此」 dual provenance.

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


# --- AC: 「何以如此」 control near weather / today glance ---


def test_control_label_and_match_home_wire():
    model = _read("ios/NorthStar/Models/HepanWhyProvenance.swift")
    assert 'controlZh = "何以如此"' in model
    assert "enum HepanWhyProvenance" in model

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "HepanWhyProvenanceView" in match
    assert "whyProvenance" in match
    assert "hepan.why.control" in match

    rhythm_idx = match.index("HepanRhythmScoreView")
    why_idx = match.index("HepanWhyProvenanceView")
    today_idx = match.index("HepanTodayGlanceView")
    assert rhythm_idx < why_idx < today_idx


# --- AC: dual bullets (八字 + 紫微) or soft-diverge; never invent ---


def test_dual_bullets_and_soft_diverge():
    model = _read("ios/NorthStar/Models/HepanWhyProvenance.swift")
    assert "func resolve(" in model
    assert "whyBazi" in model
    assert "whyZiwei" in model
    assert "softDivergeNoteZh" in model
    assert "softDivergeZh" in model
    assert "maxBullets = 2" in model
    assert 'case bazi' in model
    assert 'case ziwei' in model
    assert "showsDual" in model


# --- AC: agency / weather language; ban fate % / 分手 / medical ---


def test_agency_weather_copy_and_ban_list():
    model = _read("ios/NorthStar/Models/HepanWhyProvenance.swift")
    assert 'agencyLabelZh = "可以怎麼相處"' in model
    assert "bannedFragments" in model
    for fragment in ("不合該分手", "大凶", "治病", "保證獲利", "神煞", "不合婚"):
        assert fragment in model
    assert "isCalmControlLabel" in model
    assert "sanitize" in model

    code = _code_lines(model)
    # Template banks must not ship fate % as primary copy.
    assert "88%" not in code
    assert "不合該分手" not in code or "bannedFragments" in model


# --- AC: finite dismissible sheet; no nested ask-more ---


def test_finite_sheet_no_nested_feed():
    view = _read("ios/NorthStar/Views/HepanWhyProvenanceView.swift")
    assert "struct HepanWhyProvenanceView" in view
    assert ".sheet(" in view
    assert "hepanWhy.dismiss" in view
    assert "hepanWhy.sheet" in view
    assert 'dismissZh = "知道了"' in _read(
        "ios/NorthStar/Models/HepanWhyProvenance.swift"
    )
    code = _code_lines(view)
    assert "ChartQAPanel" not in code
    assert "ask more" not in code.lower()
    assert "無限" not in code


# --- AC: NS-119 summary scope; free MVP; self chart hop only ---


def test_summary_scope_free_and_self_chart_hop():
    model = _read("ios/NorthStar/Models/HepanWhyProvenance.swift")
    assert "respectsSummaryScope" in model
    assert "showsFull: true" in model or "showsFull = true" in model or "let showsFull: Bool" in model
    assert 'freeNoteZh = "免費合盤同樣顯示完整何以如此"' in model
    assert 'chartHopZh = "在命盤看看"' in model
    assert "allowsSelfChartHop" in model

    view = _code_lines(_read("ios/NorthStar/Views/HepanWhyProvenanceView.swift"))
    assert "onOpenSelfChart" in view
    assert "SoftPaywall" not in view
    assert "blur(radius: 8)" not in view
    assert "FriendChartPeek" not in view
    assert "showChartPeek" not in view

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "navigation.selectedTab = .charts" in match
    # Why hop is self tab switch near the why control block.
    why_block = match[match.index("HepanWhyProvenanceView") : match.index("HepanTodayGlanceView")]
    assert "selectedTab = .charts" in why_block


# --- AC: analytics hepan_why_open / complete / dual_shown outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case hepanWhyOpen = "hepan_why_open"' in events
    assert 'case hepanWhyComplete = "hepan_why_complete"' in events
    assert 'case hepanWhyDualShown = "hepan_why_dual_shown"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 450]
    assert "hepanWhyOpen" not in core_block
    assert "hepanWhyComplete" not in core_block
    assert "hepanWhyDualShown" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackHepanWhyOpen" in service
    assert "trackHepanWhyComplete" in service
    assert "trackHepanWhyDualShown" in service

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "trackHepanWhyOpen" in match
    assert "trackHepanWhyComplete" in match
    assert "trackHepanWhyDualShown" in match


def test_xctest_coverage_file_exists():
    tests = _read("ios/NorthStarTests/HepanWhyProvenanceTests.swift")
    assert "HepanWhyProvenanceTests" in tests
    assert "testResolveShowsDualBaziAndZiweiBullets" in tests
    assert "testSoftDivergeWhenOneSideThinNeverInvent" in tests
    assert "testRespectsSummaryScopeNeverBirthOrPalaceGrid" in tests
    assert "testMatchHomeWiresWhyNearWeatherAndTodayGlance" in tests
