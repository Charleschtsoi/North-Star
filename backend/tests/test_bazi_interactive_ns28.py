"""NS-28 acceptance smoke — interactive 八字 chart (SwiftUI source contracts).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: 四柱 display with color-coded 五行 ---


def test_wuxing_colors_and_pillar_color_coding():
    colors = _read("ios/NorthStar/Design/WuXingColors.swift")
    assert "WuXingColors" in colors
    assert '"木"' in colors and '"火"' in colors and '"土"' in colors
    assert '"金"' in colors and '"水"' in colors
    view = _read("ios/NorthStar/Views/BaZiInteractiveChartView.swift")
    assert "colorPillar" in view or "WuXingColors.color(forStemZh" in view
    assert "WuXingColors.color(forBranchZh" in view
    assert 'accessibilityIdentifier("bazi.fourPillars")' in view


# --- AC: 十神 overlay toggle ---


def test_ten_gods_overlay_toggle():
    view = _read("ios/NorthStar/Views/BaZiInteractiveChartView.swift")
    assert "showTenGods" in view
    assert "顯示十神" in view
    assert "隱藏十神" in view
    assert 'accessibilityIdentifier("bazi.tenGodsToggle")' in view
    assert "TenGods.name" in view


# --- AC: Horizontal 大運 timeline (tappable decades) ---


def test_dayun_timeline_horizontal_tappable():
    engine = _read("ios/NorthStar/Engine/BaZi/DayunEngine.swift")
    assert "DayunEngine" in engine
    assert "陽男陰女" in engine or "forward" in engine
    assert "struct Decade" in engine
    view = _read("ios/NorthStar/Views/BaZiInteractiveChartView.swift")
    assert "ScrollView(.horizontal" in view
    assert 'accessibilityIdentifier("bazi.dayunTimeline")' in view
    assert "decadeChip" in view
    assert "selectedDecadeIndex" in view


# --- AC: 流年/流月 drill-down ---


def test_liunian_liuyue_drilldown():
    engine = _read("ios/NorthStar/Engine/BaZi/DayunEngine.swift")
    assert "func annuals" in engine
    assert "func monthlies" in engine
    view = _read("ios/NorthStar/Views/BaZiInteractiveChartView.swift")
    assert "流年" in view
    assert "流月" in view
    assert 'accessibilityIdentifier("bazi.liunianDrilldown")' in view
    assert 'accessibilityIdentifier("bazi.liuyueDrilldown")' in view
    assert "selectedAnnualYear" in view


# --- AC: 神煞 tap → explanation ---


def test_shensha_tap_explanation_wired():
    view = _read("ios/NorthStar/Views/BaZiInteractiveChartView.swift")
    assert "ShenShaSection" in view
    section = _read("ios/NorthStar/Views/ShenShaSection.swift")
    assert "ShenShaDetailSheet" in section
    assert "tendency" in section
    assert "practice" in section
    gloss = _read("ios/NorthStar/Engine/BaZi/ShenSha.swift")
    assert "ShenShaDenylist" in gloss
    assert "policyDisclaimer" in gloss


# --- AC: 五行 radar + 格局/喜用神 summary ---


def test_radar_and_pattern_summary():
    radar = _read("ios/NorthStar/Views/WuXingRadarView.swift")
    assert "WuXingRadarView" in radar
    assert "五行氣象" in radar
    assert 'accessibilityIdentifier("bazi.wuxingRadar")' in radar
    view = _read("ios/NorthStar/Views/BaZiInteractiveChartView.swift")
    assert "WuXingRadarView" in view
    assert "ChartPatternSection" in view
    pattern = _read("ios/NorthStar/Views/ChartPatternSection.swift")
    assert "格局與喜用" in pattern


# --- Wiring into 命盤 ---


def test_chart_home_uses_interactive_bazi_view():
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "BaZiInteractiveChartView" in home
    assert home.count("BaZiInteractiveChartView") >= 2  # online + offline


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/BaZiInteractiveChartTests.swift")
    assert "color-coded" in tests.lower() or "WuXingColors" in tests
    assert "TenGods" in tests
    assert "Dayun" in tests or "大運" in tests
    assert "Liunian" in tests or "流年" in tests or "annuals" in tests
    assert "ShenSha" in tests
    assert "Radar" in tests or "ratios" in tests
    assert "GeJu" in tests or "格局" in tests


@pytest.mark.parametrize(
    "path",
    [
        IOS / "Design" / "WuXingColors.swift",
        IOS / "Engine" / "BaZi" / "DayunEngine.swift",
        IOS / "Views" / "WuXingRadarView.swift",
        IOS / "Views" / "BaZiInteractiveChartView.swift",
        IOS / "Views" / "ChartHomeView.swift",
        TESTS / "BaZiInteractiveChartTests.swift",
    ],
)
def test_ns28_files_exist(path: Path):
    assert path.is_file(), f"missing {path}"
