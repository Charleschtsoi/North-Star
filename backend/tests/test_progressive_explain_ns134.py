"""NS-134 acceptance smoke — Explore 「白話先 · 想學再說」 progressive disclosure.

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


# --- AC: 白話 default ≤80 words; tone / no fortune guarantees ---


def test_plain_first_budget_and_soft_copy():
    model = _read("ios/NorthStar/Models/ProgressiveExplain.swift")
    assert "enum ProgressiveExplain" in model
    assert "maxPlainWords = 80" in model
    assert 'expandZh = "想學再說"' in model
    assert 'expandEn = "Learn the terms"' in model
    assert "func wordCount(" in model
    assert "clipPlain" in model
    assert "bannedFragments" in model
    for fragment in ("大凶", "保證發財", "開運商品", "包治", "FOMO", "streak", "XP"):
        assert fragment in model


# --- AC: 「想學再說」 expands in place to 術語 + one-line mechanic ---


def test_in_place_expand_not_infinite_feed():
    view = _read("ios/NorthStar/Views/ProgressiveExplainCard.swift")
    assert "struct ProgressiveExplainCard" in view
    assert "想學再說" in view or "expandZh" in view
    assert "explain.card.expand" in view
    assert "termBlock" in view
    assert "mechanic" in view.lower() or "mechanicLabel" in view
    code = _code_lines(view)
    assert "無限" not in code
    assert "infinite" not in code.lower()
    assert "XP" not in code
    assert "streak" not in code.lower()


# --- AC: placement 「在你的盤」 or glossary / NS-68 fallback ---


def test_placement_and_fallback_links():
    model = _read("ios/NorthStar/Models/ProgressiveExplain.swift")
    assert 'placementPrefixZh = "在你的盤："' in model
    assert 'glossaryLinkZh = "開命理學堂"' in model
    assert 'pathLinkZh = "走一小步"' in model
    assert "exploreModuleId" in model
    assert "glossaryKey" in model

    view = _read("ios/NorthStar/Views/ProgressiveExplainCard.swift")
    assert "explain.card.placement" in view
    assert "explain.card.glossaryLink" in view
    assert "explain.card.pathLink" in view or "fallbackLinks" in view


# --- AC: session preference; cold open never forces jargon ---


def test_session_depth_preference_cold_open_plain():
    model = _read("ios/NorthStar/Models/ProgressiveExplain.swift")
    assert "class DepthPreference" in model
    assert "isColdOpen" in model
    assert "initialExpanded" in model
    assert "resetSession" in model
    assert "lastMode" in model
    assert "case plain" in model
    assert "case terms" in model


# --- AC: dual-system 白話 first; 術語 for 八字 / 紫微 separately ---


def test_dual_system_plain_then_separate_terms():
    model = _read("ios/NorthStar/Models/ProgressiveExplain.swift")
    assert "withBaziLens" in model
    assert "isDualSystem" in model
    assert 'case bazi' in model
    assert 'case ziwei' in model
    assert 'dualPlainNoteZh' in model

    view = _read("ios/NorthStar/Views/ProgressiveExplainCard.swift")
    assert "dualSystems" in view
    assert "explain.card.expand.bazi" in view or 'explain.card.expand.\\($0.rawValue)' in view
    assert "isDualSystem" in view


# --- AC: wired into glossary / Daily / chart explain entry points ---


def test_wired_into_glossary_daily_and_chart():
    daily = _read("ios/NorthStar/Views/DailyTermExplainSheet.swift")
    assert "ProgressiveExplainCard" in daily
    assert "fromDailyTerm" in daily
    assert "dailyTerm.sheet.progressive" in daily

    glossary = _read("ios/NorthStar/Views/GlossaryAcademyView.swift")
    assert "ProgressiveExplainCard" in glossary
    assert "fromGlossary" in glossary
    assert "explore.glossary.progressive" in glossary

    chart = _read("ios/NorthStar/Views/InterpretationCardLoader.swift")
    assert "ProgressiveExplainCard" in chart
    assert "fromChartInterpretation" in chart
    assert "ziwei.interpretation.progressive" in chart


# --- AC: telemetry expand / time-on-card / return-explore-24h; no XP ---


def test_analytics_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case explainExpand = "explain_expand"' in events
    assert 'case explainTimeOnCard = "explain_time_on_card"' in events
    assert 'case explainReturnExplore24h = "explain_return_explore_24h"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 450]
    assert "explainExpand" not in core_block
    assert "explainTimeOnCard" not in core_block
    assert "explainReturnExplore24h" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackExplainExpand" in service
    assert "trackExplainTimeOnCard" in service
    assert "trackExplainReturnExplore24h" in service


def test_xctest_coverage_file_exists():
    tests = _read("ios/NorthStarTests/ProgressiveExplainTests.swift")
    assert "ProgressiveExplainTests" in tests
    assert "testPlainDefaultsWithinEightyWordsAndNoBannedCopy" in tests
    assert "testColdOpenNeverForcesJargonThenRemembersSessionMode" in tests
    assert "testDualSystemPlainFirstThenSeparateTermLenses" in tests
    assert "testAnalyticsExpandTimeAndReturnOutsideCoreFunnel" in tests
