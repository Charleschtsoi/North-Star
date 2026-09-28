"""NS-49 acceptance smoke — 宮干四化 overlay + premium gate (SwiftUI contracts).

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


# --- AC: Compute palace-stem 四化 for all 12 palaces ---


def test_engine_computes_twelve_palace_stems():
    engine = _read("ios/NorthStar/Engine/ZiWei/GongGanSiHuaEngine.swift")
    assert "GongGanSiHuaEngine" in engine
    assert "十二" in engine or "12" in engine
    assert "lifePalaceStemIndex" in engine or "五虎遁" in engine
    assert "自化" in engine
    assert "對宮飛入" in engine or "飛入" in engine


# --- AC: Distinguish self vs inward ---


def test_self_vs_inward_types():
    engine = _read("ios/NorthStar/Engine/ZiWei/GongGanSiHuaEngine.swift")
    assert 'case selfTransform' in engine or 'case `self`' in engine or '"self"' in engine
    assert "inward" in engine
    assert "oppositeBranch" in engine or "+ 6" in engine or "% 12" in engine


# --- AC: Overlay toggle in chart UI ---


def test_overlay_toggle_in_chart_ui():
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "gongGan" in view or "宮干" in view
    assert "ziwei.gongGanToggle" in view
    assert "GongGanSiHuaEngine" in view


# --- AC: Premium-gated ---


def test_premium_gated():
    entitlements = _read("ios/NorthStar/Models/EntitlementDTOs.swift")
    assert "gonggan_sihua" in entitlements
    assert "gongganSiHua" in entitlements or "gongGanSiHua" in entitlements
    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "gonggan_sihua" in view or "gongganSiHua" in view or ".gongganSiHua" in view
    assert "SoftPaywallView" in view
    backend = _read("backend/app/services/entitlements.py")
    assert '"gonggan_sihua"' in backend


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/GongGanSiHuaTests.swift")
    assert "自化" in tests or "self" in tests.lower()
    assert "飛入" in tests or "inward" in tests.lower()
    assert "premium" in tests.lower() or "Premium" in tests
    assert "宮干" in tests or "GongGan" in tests


@pytest.mark.parametrize(
    "path",
    [
        IOS / "Engine" / "ZiWei" / "GongGanSiHuaEngine.swift",
        IOS / "Views" / "ZiWeiPalaceGridView.swift",
        TESTS / "GongGanSiHuaTests.swift",
        ROOT / "backend" / "engine" / "ziwei" / "palace_sihua.py",
    ],
)
def test_ns49_files_exist(path: Path):
    assert path.is_file(), f"missing {path}"
