"""NS-69 acceptance smoke — Explore ↔ 命盤 contextual handoff.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Chart detail sheets expose single secondary CTA for glossary_key ---


def test_chart_secondary_cta_learn_concept():
    catalog = _read("ios/NorthStar/Models/ChartExploreHandoff.swift")
    assert 'learnCTAZh = "了解這個概念"' in catalog
    assert "glossaryKey" in catalog
    assert "struct ChartExploreTerm" in catalog
    assert "enum ChartExploreCatalog" in catalog

    link = _read("ios/NorthStar/Views/GlossaryAcademyView.swift")
    assert "了解這個概念" in link or "ChartExploreCatalog.learnCTAZh" in link
    assert "openExploreHandoff" in link or "openExploreFromChart" in link
    assert "chart.glossary.learn_more" in link

    interpretation = _read("ios/NorthStar/Views/InterpretationCardLoader.swift")
    assert "GlossaryLearnMoreLink" in interpretation
    assert "ChartExploreCatalog.learnCTAZh" in interpretation

    bazi = _read("ios/NorthStar/Views/BaZiInteractiveChartView.swift")
    assert "日主" in bazi
    assert "GlossaryLearnMoreLink" in bazi


# --- AC: Explore exposes 回到我的盤 restoring chart mode + highlight ---


def test_return_to_chart_restores_mode_and_highlight():
    catalog = _read("ios/NorthStar/Models/ChartExploreHandoff.swift")
    assert 'returnCTAZh = "回到我的盤"' in catalog
    assert "struct ChartExploreReturnContext" in catalog
    assert "ChartHighlightTarget" in catalog

    store = _read("ios/NorthStar/Navigation/ChartExploreHandoffStore.swift")
    assert "func returnToChart" in store
    assert "func consumeChartReturn" in store
    assert "pendingChartReturn" in store

    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "showsReturnToChart: true" in home
    assert "returnToChart" in home
    assert "chartSystems.select" in home

    chart_home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "applyPendingChartReturn" in chart_home
    assert "restoredHighlight" in chart_home
    assert "chart.handoff.highlight" in chart_home

    entry = _read("ios/NorthStar/Views/GlossaryAcademyView.swift")
    assert "explore.handoff.returnToChart" in entry


# --- AC: Stable glossary_key; missing content calm stub ---


def test_stable_keys_and_calm_missing_stub():
    catalog = _read("ios/NorthStar/Models/ChartExploreHandoff.swift")
    assert "bazi.day_master" in catalog
    assert "ziwei.star.紫微" in catalog
    assert "ziwei.sihua" in catalog
    assert "missingStubZh" in catalog
    assert "尚在整理" in catalog or "回你的盤" in catalog
    assert "錯誤" not in catalog.split("missingStubZh")[1].split("\n")[0]

    entry = _read("ios/NorthStar/Views/GlossaryAcademyView.swift")
    assert "missingStub" in entry or "ChartExploreHandoffL10n.missingStub" in entry
    assert "explore.glossary.missingStub" in entry


# --- AC: Dual nudge once — 八字怎麼說 / 紫微怎麼說; not a push ---


def test_dual_explain_toggle_once_not_push():
    catalog = _read("ios/NorthStar/Models/ChartExploreHandoff.swift")
    assert "八字怎麼說" in catalog
    assert "紫微怎麼說" in catalog
    assert "scope: .both" in catalog or "case both" in catalog
    assert "ziwei.star.七殺" in catalog
    assert "dualGlossaryKey" in catalog

    store = _read("ios/NorthStar/Navigation/ChartExploreHandoffStore.swift")
    assert "shouldOfferDualToggle" in store
    assert "toggleDualExplain" in store
    assert "dualToggleConsumedKeys" in store
    assert "autoHopEnabled" in store
    assert "false" in store  # no auto multi-hop

    entry = _read("ios/NorthStar/Views/GlossaryAcademyView.swift")
    assert "explore.handoff.dualToggle" in entry
    assert "toggleDualExplain" in entry


# --- AC: No automatic multi-hop ---


def test_no_automatic_multi_hop():
    store = _read("ios/NorthStar/Navigation/ChartExploreHandoffStore.swift")
    assert "autoHopEnabled: Bool = false" in store or "autoHopEnabled = false" in store
    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "presentPendingHandoffIfNeeded" in home
    assert "consumePendingLearn" in home
    # User must tap — no Timer / auto-open next term.
    assert "Timer" not in home
    assert "autoplay" not in home.lower()


# --- AC: Analytics chart_to_explore / explore_to_chart / dual_explain_toggle ---


def test_analytics_events_and_helpers():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case chartToExplore = "chart_to_explore"' in events
    assert 'case exploreToChart = "explore_to_chart"' in events
    assert 'case dualExplainToggle = "dual_explain_toggle"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "chartToExplore" not in core_block
    assert "exploreToChart" not in core_block
    assert "dualExplainToggle" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackChartToExplore" in service
    assert "func trackExploreToChart" in service
    assert "func trackDualExplainToggle" in service

    store = _read("ios/NorthStar/Navigation/ChartExploreHandoffStore.swift")
    assert "trackChartToExplore" in store
    assert "trackExploreToChart" in store
    assert "trackDualExplainToggle" in store


# --- Wire + XCTest companion ---


def test_app_wires_handoff_store_and_xctest_exists():
    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "ChartExploreHandoffStore" in app
    assert "chartExploreHandoff" in app

    xctest = ROOT / "ios/NorthStarTests/ChartExploreHandoffTests.swift"
    assert xctest.is_file()
    text = xctest.read_text(encoding="utf-8")
    assert "NS-69" in text
    assert "ChartExploreHandoff" in text
    assert "chart_to_explore" in text or "chartToExplore" in text


def test_catalog_has_at_least_twenty_keys():
    catalog = _read("ios/NorthStar/Models/ChartExploreHandoff.swift")
    keys = re.findall(r'glossaryKey:\s*"([^"]+)"', catalog)
    assert len(keys) >= 20, f"expected ≥20 glossary keys, got {len(keys)}: {keys}"
