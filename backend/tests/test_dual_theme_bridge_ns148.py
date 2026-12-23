"""NS-148 acceptance smoke — Explore 「同一件事 · 兩種說法」 dual-theme bridge.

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


# --- AC: finite 4 life-theme cards (事業 / 財運 / 感情 / 身心) ---


def test_finite_four_theme_catalog():
    model = _read("ios/NorthStar/Models/DualThemeBridge.swift")
    assert "enum DualThemeBridge" in model
    assert "freeThemeCap = 4" in model
    assert "maxWordsPerPanel = 60" in model
    for theme in ("事業", "財運", "感情", "身心"):
        assert theme in model
    assert 'case career = "career"' in model
    assert 'case wealth = "wealth"' in model
    assert 'case relationship = "relationship"' in model
    assert 'case bodyMind = "body_mind"' in model
    assert "isFiniteFreeCatalog" in model


# --- AC: plain question + 八字怎麼說 · 紫微怎麼說 panels ---


def test_dual_panel_soft_copy_and_view():
    model = _read("ios/NorthStar/Models/DualThemeBridge.swift")
    assert 'baziPanelZh = "八字怎麼說"' in model
    assert 'ziweiPanelZh = "紫微怎麼說"' in model
    assert 'sectionTitleZh = "同一件事 · 兩種說法"' in model
    assert 'primaryCTAZh = "在你的盤上看看"' in model
    assert 'secondaryDailyZh = "回每日看看"' in model

    view = _read("ios/NorthStar/Views/DualThemeBridgeView.swift")
    assert "struct DualThemeBridgeView" in view
    assert "struct DualThemeBridgeSection" in view
    assert "exploreBridge.baziPanel" in view
    assert "exploreBridge.ziweiPanel" in view
    assert "exploreBridge.question" in view
    assert "exploreBridge.primaryChartCTA" in view
    assert "exploreBridge.secondaryDailyCTA" in view


# --- AC: 「想學再說」 natal-tied 術語 via NS-134 pattern ---


def test_optional_expand_natal_terms_ns134_pattern():
    model = _read("ios/NorthStar/Models/DualThemeBridge.swift")
    assert "resolveNatalTerms" in model
    assert "progressiveContent" in model
    assert 'expandZh = ProgressiveExplain.SoftCopy.expandZh' in model
    assert "prefix(2)" in model  # cap majors — never full dump
    assert "genericPlacementZh" in model

    view = _read("ios/NorthStar/Views/DualThemeBridgeView.swift")
    assert "exploreBridge.expandTerms" in view
    assert "想學再說" in view or "expandZh" in view
    assert "termBlock" in view
    code = _code_lines(view)
    assert "無限" not in code
    assert "XP" not in code
    assert "streak" not in code.lower()


# --- AC: NS-69 chart handoff + no system ranking ---


def test_chart_handoff_and_complementarity():
    model = _read("ios/NorthStar/Models/DualThemeBridge.swift")
    assert "struct ChartHandoff" in model
    assert 'highlight: .palace("財帛")' in model
    assert 'highlight: .palace("官祿")' in model
    assert 'highlight: .palace("夫妻")' in model
    assert 'highlight: .palace("疾厄")' in model
    assert "complementNoteZh" in model
    assert "沒有高下之分" in model

    store = _read("ios/NorthStar/Navigation/ChartExploreHandoffStore.swift")
    assert "func prepareChartReturn(" in store

    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "DualThemeBridgeSection" in home
    assert "openBridgeChart" in home
    assert "prepareChartReturn" in home
    assert "selectedTab = .charts" in home
    assert "selectedTab = .daily" in home


# --- AC: finite session; nudge only after explicit close ---


def test_finite_session_adjacent_nudge_after_close():
    model = _read("ios/NorthStar/Models/DualThemeBridge.swift")
    assert "func adjacentTheme(after" in model
    assert "DualThemeBridgeProgressStore" in model

    view = _read("ios/NorthStar/Views/DualThemeBridgeView.swift")
    assert "struct DualThemeBridgeNudgeView" in view
    assert "exploreBridge.closeCTA" in view

    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "closeBridgeCard" in home
    assert "showBridgeNudge" in home
    assert "adjacentTheme" in home
    # Keep NS-69 ExploreHome contract: no Timer-driven multi-hop wording.
    assert "Timer" not in home
    assert "autoplay" not in home.lower()


# --- AC: telemetry bridge open → complete → chart toggle; ban list ---


def test_analytics_and_ban_list():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    for raw in (
        "explore_bridge_open",
        "explore_bridge_complete",
        "explore_bridge_chart_toggle",
        "explore_bridge_nudge_shown",
        "explore_bridge_daily_return",
    ):
        assert raw in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackExploreBridgeOpen" in service
    assert "trackExploreBridgeComplete" in service
    assert "trackExploreBridgeChartToggle" in service

    model = _read("ios/NorthStar/Models/DualThemeBridge.swift")
    for fragment in ("不合", "注定", "更準", "保證獲利", "開運商品", "FOMO", "streak", "XP"):
        assert fragment in model

    # Panel string spot-checks — relationship copy must not embed 不合/注定 as guidance.
    assert "不是終局判決或分數排名" in model
    assert "合不合" not in model
    assert "注定分手" not in model


def test_xctest_and_explore_wiring_present():
    tests = _read("ios/NorthStarTests/DualThemeBridgeTests.swift")
    assert "DualThemeBridgeTests" in tests
    assert "testFreeCatalogIsExactlyFourThemes" in tests
    assert "testPanelsWithinSixtyWordsAndCopySafe" in tests
    assert "testBridgeAnalyticsOutsideCoreFunnel" in tests

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "explore_bridge_open" in analytics_tests
    assert "開啟同一件事橋接" in analytics_tests
