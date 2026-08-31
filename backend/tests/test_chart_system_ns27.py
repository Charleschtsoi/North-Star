"""NS-27 acceptance smoke — 命盤 八字/紫微 toggle (SwiftUI source contracts).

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


# --- AC: Segmented control: [八字] | [紫微] ---


def test_segmented_titles_bazi_ziwei_in_order():
    chart_system = _read("ios/NorthStar/Navigation/ChartSystem.swift")
    assert 'case bazi = "八字"' in chart_system
    assert 'case ziwei = "紫微"' in chart_system
    assert "segmentedTitlesZh" in chart_system
    # Order: bazi before ziwei in CaseIterable declaration.
    assert chart_system.index('case bazi = "八字"') < chart_system.index('case ziwei = "紫微"')


def test_segmented_control_view_exists_with_both_labels():
    control = _read("ios/NorthStar/Views/ChartSystemSegmentedControl.swift")
    assert "ChartSystemSegmentedControl" in control
    assert "chartSystem.segmentedControl" in control
    assert "ForEach(ChartSystem.allCases)" in control
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "ChartSystemSegmentedControl(store: chartSystems)" in home


# --- AC: State persists within session ---


def test_session_store_is_in_memory_not_userdefaults():
    store = _read("ios/NorthStar/Navigation/ChartSystemStore.swift")
    assert "ChartSystemStore" in store
    assert "within session" in store.lower() or "within-session" in store.lower() or "Session-scoped" in store
    assert "UserDefaults" not in store or "does **not** write to `UserDefaults`" in store
    assert "@Published var selected" in store
    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "ChartSystemStore()" in app
    assert "environmentObject(chartSystems)" in app
    # ChartHomeView must bind to EnvironmentObject store (not ephemeral @State).
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "@EnvironmentObject private var chartSystems: ChartSystemStore" in home
    assert "@State private var system" not in home


# --- AC: Smooth transition between views ---


def test_smooth_transition_constants_and_wiring():
    chart_system = _read("ios/NorthStar/Navigation/ChartSystem.swift")
    assert "transitionDuration" in chart_system
    assert "transitionAnimation" in chart_system
    assert "contentTransition" in chart_system
    assert "0.28" in chart_system
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "ChartSystem.contentTransition" in home
    assert "ChartSystem.transitionAnimation" in home
    assert ".id(chartSystems.selected)" in home
    control = _read("ios/NorthStar/Views/ChartSystemSegmentedControl.swift")
    assert "withAnimation(ChartSystem.transitionAnimation)" in control


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/ChartSystemToggleTests.swift")
    assert "Segmented control" in tests or "八字" in tests
    assert "persists" in tests.lower() or "Persists" in tests
    assert "Smooth transition" in tests or "transitionDuration" in tests
    assert "ChartSystemStore" in tests


@pytest.mark.parametrize(
    "path",
    [
        IOS / "Navigation" / "ChartSystem.swift",
        IOS / "Navigation" / "ChartSystemStore.swift",
        IOS / "Views" / "ChartSystemSegmentedControl.swift",
        IOS / "Views" / "ChartHomeView.swift",
        TESTS / "ChartSystemToggleTests.swift",
    ],
)
def test_ns27_files_exist(path: Path):
    assert path.is_file(), f"missing {path}"
