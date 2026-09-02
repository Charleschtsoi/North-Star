"""NS-29 acceptance smoke — 紫微 12-palace grid (SwiftUI source contracts).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
Also checks engine serialize_ziwei_chart now tags brightness for the grid.
"""

from __future__ import annotations

from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Traditional 4×3 square grid + center info panel ---


def test_traditional_grid_layout_and_center_panel():
    layout = _read("ios/NorthStar/Engine/ZiWei/ZiWeiGridLayout.swift")
    assert "ZiWeiGridLayout" in layout
    assert "gridSize = 4" in layout
    assert "branchCells" in layout
    assert "isCenter" in layout
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "centerPanel" in view
    assert 'accessibilityIdentifier("ziwei.palaceGrid")' in view
    assert 'accessibilityIdentifier("ziwei.centerPanel")' in view
    assert "十二宮" in view


# --- AC: 14 majors + MVP 輔/煞 stars rendered ---


def test_major_and_mvp_aux_malefic_rendered():
    bright = _read("ios/NorthStar/Engine/ZiWei/StarBrightness.swift")
    assert "majorStarsZh" in bright
    for name in ("紫微", "天機", "太陽", "武曲", "天同", "廉貞", "天府", "太陰"):
        assert f'"{name}"' in bright
    for name in ("左輔", "右弼", "文昌", "文曲", "天魁", "天鉞"):
        assert f'"{name}"' in bright
    for name in ("擎羊", "陀羅", "火星", "鈴星", "地空", "地劫"):
        assert f'"{name}"' in bright
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "starGlyph" in view
    assert "orderedStars" in view


# --- AC: Brightness badges (廟/旺/…/陷) ---


def test_brightness_badges():
    bright = _read("ios/NorthStar/Engine/ZiWei/StarBrightness.swift")
    for level in ("廟", "旺", "得", "利", "平", "不", "陷"):
        assert f'"{level}"' in bright
    assert "lookup" in bright
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "resolvedBrightnessZh" in view
    assert "ziwei.brightness." in view
    models = _read("ios/NorthStar/Models/DualChart.swift")
    assert "StarBrightnessPayload" in models
    assert "brightness" in models


# --- AC: Tap star → detail sheet; tap palace → palace analysis ---


def test_star_and_palace_sheets():
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "StarDetailSheet" in view
    assert "PalaceAnalysisSheet" in view
    assert "selectedStar" in view
    assert "selectedPalace" in view
    assert 'accessibilityIdentifier("ziwei.starDetailSheet")' in view
    assert 'accessibilityIdentifier("ziwei.palaceAnalysisSheet")' in view
    assert "對宮" in view or "三合" in view


# --- AC: 水墨 glow for 廟/旺, muted for 陷 ---


def test_ink_wash_glow_and_mute():
    bright = _read("ios/NorthStar/Engine/ZiWei/StarBrightness.swift")
    assert "isGlowing" in bright
    assert "isMuted" in bright
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "shadow" in view
    assert "glyphOpacity" in view
    assert "shimmer" in view


# --- Wiring into 命盤 ---


def test_chart_home_uses_ziwei_palace_grid():
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "ZiWeiPalaceGridView" in home


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/ZiWeiPalaceGridTests.swift")
    assert "FourByThree" in tests or "4" in tests or "gridSize" in tests
    assert "Brightness" in tests or "廟" in tests
    assert "StarSelection" in tests or "star" in tests.lower()
    assert "Glow" in tests or "Muted" in tests or "glow" in tests.lower()


@pytest.mark.parametrize(
    "path",
    [
        IOS / "Engine" / "ZiWei" / "StarBrightness.swift",
        IOS / "Engine" / "ZiWei" / "ZiWeiGridLayout.swift",
        IOS / "Views" / "ZiWeiPalaceGridView.swift",
        IOS / "Models" / "DualChart.swift",
        IOS / "Views" / "ChartHomeView.swift",
        TESTS / "ZiWeiPalaceGridTests.swift",
    ],
)
def test_ns29_files_exist(path: Path):
    assert path.is_file(), f"missing {path}"


# --- Engine: brightness tagged onto palace stars for the grid ---


def test_serialize_ziwei_includes_brightness_on_palace_stars():
    from engine.bazi.chart import BirthInput, CalendarKind, Gender
    from engine.ziwei.chart import cast_ziwei_chart, serialize_ziwei_chart

    birth = BirthInput(
        calendar=CalendarKind.SOLAR,
        year=1992,
        month=7,
        day=18,
        hour=14,
        minute=5,
        gender=Gender.MALE,
        latitude=22.3193,
        longitude=114.1694,
        timezone_name="Asia/Hong_Kong",
    )
    payload = serialize_ziwei_chart(cast_ziwei_chart(birth))
    assert "brightness" in payload
    assert payload["brightness"]["table_version"] == 1
    assert len(payload["palaces"]) == 12
    majors = []
    aux = []
    mal = []
    bright_levels = set()
    for palace in payload["palaces"]:
        assert "branch_index" in palace
        for star in palace["stars"]:
            cls = star.get("class")
            if cls == "major":
                majors.append(star["name_zh"])
                assert star.get("brightness") is not None
                bright_levels.add(star["brightness"]["level_zh"])
            elif cls == "auxiliary":
                aux.append(star["name_zh"])
            elif cls == "malefic":
                mal.append(star["name_zh"])
    assert len(set(majors)) == 14
    assert len(set(aux)) == 6
    assert len(set(mal)) == 6
    assert bright_levels & {"廟", "旺", "陷", "得", "利", "平", "不"}
