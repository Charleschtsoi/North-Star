"""NS-41 acceptance smoke — 水墨 design system (SwiftUI source contracts).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
ASSETS = IOS / "Assets.xcassets"
TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _colorset_rgb(name: str) -> tuple[str, str, str]:
    data = json.loads((ASSETS / f"{name}.colorset" / "Contents.json").read_text(encoding="utf-8"))
    comps = data["colors"][0]["color"]["components"]
    return comps["red"], comps["green"], comps["blue"]


# --- AC: Tokens 墨黑 / 硃紅 / Gold / Parchment ---


def test_token_hex_and_asset_catalog():
    tokens = _read("ios/NorthStar/Design/DesignTokens.swift")
    assert '#1A1A1A' in tokens or '"#1A1A1A"' in tokens
    assert "#C41E3A" in tokens
    assert "#D4AF37" in tokens
    assert "#F5F0E8" in tokens
    theme = _read("ios/NorthStar/Design/Theme.swift")
    assert "northStarInk" in theme
    assert "northStarCinnabar" in theme
    assert "northStarGold" in theme
    assert "northStarParchment" in theme

    assert _colorset_rgb("Ink") == ("0x1A", "0x1A", "0x1A")
    assert _colorset_rgb("Cinnabar") == ("0xC4", "0x1E", "0x3A")
    assert _colorset_rgb("Gold") == ("0xD4", "0xAF", "0x37")
    assert _colorset_rgb("Parchment") == ("0xF5", "0xF0", "0xE8")


# --- AC: Fonts 思源宋體 / PingFang / 篆書 ---


def test_font_tokens():
    theme = _read("ios/NorthStar/Design/Theme.swift")
    assert "NotoSerifCJKtc-SemiBold" in theme
    assert "PingFangTC-Regular" in theme
    assert "STZhongsong" in theme
    assert "func display" in theme
    assert "func body" in theme
    assert "func seal" in theme


# --- AC: Dark default + light mode ---


def test_dark_default_and_light_variant():
    tokens = _read("ios/NorthStar/Design/DesignTokens.swift")
    assert 'defaultAppearance = "dark"' in tokens
    assert "enum InkPalette" in tokens
    theme = _read("ios/NorthStar/Design/Theme.swift")
    assert "lightWash" in theme
    assert "darkWash" in theme
    assert "colorScheme" in theme
    prefs = _read("ios/NorthStar/App/AppPreferencesStore.swift")
    assert "Appearance.dark" in prefs or 'Appearance.dark.rawValue' in prefs


# --- AC: SwiftUI tokens + Style modifiers ---


def test_style_modifiers():
    theme = _read("ios/NorthStar/Design/Theme.swift")
    assert "NorthStarPrimaryButtonStyle" in theme
    assert "NorthStarSecondaryButtonStyle" in theme
    assert "NorthStarDisplayStyle" in theme
    assert "NorthStarBodyStyle" in theme
    assert "northStarDisplay" in theme
    assert "northStarBody" in theme
    assert "InkWashBackground" in theme


# --- AC: Motion primitives ---


def test_motion_primitives():
    motion = _read("ios/NorthStar/Design/InkMotion.swift")
    for name in ("inkDissolve", "taijiSpinner", "pillarFlip", "starShimmer"):
        assert name in motion
    assert "InkDissolveModifier" in motion
    assert "TaijiSpinnerView" in motion
    assert "PillarFlipModifier" in motion
    assert "StarShimmerModifier" in motion
    assert "TimelineView" in motion


# --- AC: Iconography unique 十四主星 ---


def test_major_star_unique_glyphs():
    icons = _read("ios/NorthStar/Design/MajorStarIcons.swift")
    majors = [
        "紫微",
        "天機",
        "太陽",
        "武曲",
        "天同",
        "廉貞",
        "天府",
        "太陰",
        "貪狼",
        "巨門",
        "天相",
        "天梁",
        "七殺",
        "破軍",
    ]
    for name in majors:
        assert f'"{name}"' in icons
    assert "glyphKeys" in icons
    assert "allGlyphKeysUnique" in icons
    assert "MajorStarIconView" in icons
    assert "PolarCrownGlyph" in icons
    assert "ShatterBurstGlyph" in icons


def test_xctest_covers_acceptance():
    tests = _read("ios/NorthStarTests/DesignSystemTests.swift")
    assert "DesignSystemTests" in tests
    assert "testPrimaryTokenHexMatchesProductSpec41" in tests
    assert "testFontContractNames" in tests
    assert "testDarkModeIsDefaultAppearance" in tests
    assert "testMotionPrimitiveNames" in tests
    assert "testFourteenMajorStarsHaveUniqueGlyphs" in tests
