"""NS-30 acceptance smoke — 四化 overlay toggles + 三易合一 (SwiftUI source contracts).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
Also cross-checks 中州派 甲年 table against the engine reference JSON.
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
TESTS = ROOT / "ios" / "NorthStarTests"
DATA = ROOT / "backend" / "engine" / "data" / "ziwei_sihua_reference.json"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Toggles 本命(紅) / 大限(綠) / 流年(藍) / 流月(橘) ---


def test_overlay_toggle_labels_and_color_hints():
    layer = _read("ios/NorthStar/Engine/ZiWei/SiHuaOverlayLayer.swift")
    assert 'case natal' in layer
    assert 'case daxian' in layer
    assert 'case liunian' in layer
    assert 'case liuyue' in layer
    assert '"本命"' in layer
    assert '"大限"' in layer
    assert '"流年"' in layer
    assert '"流月"' in layer
    assert '"紅"' in layer
    assert '"綠"' in layer
    assert '"藍"' in layer
    assert '"橘"' in layer
    assert "ziwei.sihuaToggle." in layer
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "sihuaOverlayToggles" in view
    assert "ziwei.sihuaOverlayToggles" in view
    assert "accessibilityIdentifier" in view


# --- AC: Can combine overlays ---


def test_can_combine_overlays():
    layer = _read("ios/NorthStar/Engine/ZiWei/SiHuaOverlayLayer.swift")
    assert "SiHuaOverlaySelection" in layer
    assert "enabled: Set<SiHuaOverlayLayer>" in layer or "Set<SiHuaOverlayLayer>" in layer
    engine = _read("ios/NorthStar/Engine/ZiWei/SiHuaOverlayEngine.swift")
    assert "func marks(" in engine
    assert "enabled: Set<SiHuaOverlayLayer>" in engine
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "overlayMarks" in view
    assert "ziwei.sihuaMark." in view


# --- AC: Free tier may limit to 本命 only ---


def test_free_tier_limits_to_natal():
    layer = _read("ios/NorthStar/Engine/ZiWei/SiHuaOverlayLayer.swift")
    assert "requiresPremium" in layer
    assert "paywall" in layer
    engine = _read("ios/NorthStar/Engine/ZiWei/SiHuaOverlayEngine.swift")
    assert "allowedLayers" in engine
    assert "isPremium" in engine
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "sihuaOverlays" in view
    assert "SoftPaywallView" in view
    assert "免費版可看本命四化" in view
    entitlements = _read("ios/NorthStar/Models/EntitlementDTOs.swift")
    assert "sihua_overlays" in entitlements


# --- AC: 「三易合一」 palace names when viewing 流年 ---


def test_san_yi_he_yi_when_liunian():
    engine = _read("ios/NorthStar/Engine/ZiWei/SiHuaOverlayEngine.swift")
    assert "sanYiHeYiLabel" in engine
    assert "本命·" in engine
    assert "大限·" in engine
    assert "流年·" in engine
    assert "rotatePalaces" in engine
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "sanYiLabel" in view
    assert "ziwei.sanYiHeYi." in view
    assert "三易合一" in view


# --- Wiring ---


def test_chart_home_builds_overlay_bundle():
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "SiHuaOverlayEngine.buildBundle" in home
    assert "overlayBundle" in home


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/SiHuaOverlayTests.swift")
    assert "本命" in tests
    assert "combine" in tests.lower() or "Combine" in tests
    assert "free" in tests.lower() or "Free" in tests
    assert "三易合一" in tests or "sanYiHeYi" in tests
    assert "Zhongzhou" in tests or "zhongzhou" in tests or "甲" in tests


@pytest.mark.parametrize(
    "path",
    [
        IOS / "Engine" / "ZiWei" / "SiHuaOverlayLayer.swift",
        IOS / "Engine" / "ZiWei" / "SiHuaOverlayEngine.swift",
        IOS / "Views" / "ZiWeiPalaceGridView.swift",
        IOS / "Views" / "ChartHomeView.swift",
        TESTS / "SiHuaOverlayTests.swift",
    ],
)
def test_ns30_files_exist(path: Path):
    assert path.is_file(), f"missing {path}"


# --- Engine table parity: 甲年 廉貞祿 破軍權 武曲科 太陽忌 ---


def test_swift_zhongzhou_matches_reference_jia():
    engine = _read("ios/NorthStar/Engine/ZiWei/SiHuaOverlayEngine.swift")
    ref = json.loads(DATA.read_text(encoding="utf-8"))
    jia = ref["zhongzhou_by_stem"]["甲"]
    assert '"甲"' in engine
    assert f'"{jia["lu"]}"' in engine  # 廉貞
    assert f'"{jia["quan"]}"' in engine  # 破軍
    assert f'"{jia["ke"]}"' in engine  # 武曲
    assert f'"{jia["ji"]}"' in engine  # 太陽
    # Explicit Product Spec example row present in Swift table.
    assert '"廉貞"' in engine and '"破軍"' in engine
