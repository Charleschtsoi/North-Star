"""NS-52 acceptance smoke — Phase 3 stub 易經占卜 module.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Placeholder only until Phase 3 ---


def test_yijing_module_is_phase3_stub():
    stub = _read("ios/NorthStar/Views/YiJingStubView.swift")
    assert "enum YiJingModule" in stub
    assert "isPhase3Stub = true" in stub
    assert "isMvpCriticalPath = false" in stub
    assert "struct YiJingStubView" in stub
    assert "Phase 3" in stub
    assert "易經占卜" in stub
    assert "不會在此擲幣或產出卦象結果" in stub
    # No live draw surface in the stub.
    assert "func drawHexagram" not in stub
    assert "CoinToss" not in stub


def test_explore_hosts_secondary_yijing_entry_below_primary_composition():
    explore = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "yiJingStubCard" in explore
    assert "YiJingStubView" in explore
    assert "YiJingModule.exploreCTAAccessibilityId" in explore
    assert "Phase 3" in explore
    stub = _read("ios/NorthStar/Views/YiJingStubView.swift")
    assert 'exploreCTAAccessibilityId = "explore.yijing.cta"' in stub
    # First-viewport composition preserved.
    assert "askCard" in explore
    assert "academyCard" in explore
    # Stub card appears after academy in source order.
    assert explore.index("academyCard") < explore.index("yiJingStubCard")


# --- AC: Hexagram draw + interpretation outline documented ---


def test_outline_documents_hexagram_draw_and_interpretation():
    outline = _read("docs/phase3/yijing-outline.md")
    assert "NS-52" in outline
    assert "Phase 3" in outline
    assert "三枚銅錢" in outline or "three-coin" in outline
    assert "本卦" in outline
    assert "之卦" in outline or "transformed" in outline
    assert "解卦" in outline or "Interpretation" in outline
    assert "動爻" in outline or "changing" in outline
    assert "MVP" in outline and "critical path" in outline.lower()
    assert "Placeholder only" in outline or "placeholder only" in outline.lower()


# --- AC: Not in MVP critical path ---


def test_yijing_not_required_by_tab_shell():
    tabs = _read("ios/NorthStar/Navigation/AppTab.swift")
    assert 'case explore = 3' in tabs
    assert "易經" not in tabs

    main = _read("ios/NorthStar/Views/MainTabView.swift")
    assert "ExploreHomeView" in main
    assert "YiJingStubView()" not in main


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/YiJingStubTests.swift")
    assert "YiJingStubTests" in tests
    assert "testModuleIsPhase3StubNotLiveDraw" in tests
    assert "testOutlineDocumentExistsWithDrawAndInterpretation" in tests
    assert "testNotOnMvpCriticalPath" in tests
    assert "testExploreHostsSecondaryStubEntry" in tests
