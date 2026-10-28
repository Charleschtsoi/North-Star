"""NS-24 acceptance smoke — dual chart reveal animation (SwiftUI source contracts).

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


# --- AC: 八字四柱 card-flip animation ---


def test_bazi_four_pillar_card_flip():
    model = _read("ios/NorthStar/Onboarding/DualChartRevealModel.swift")
    view = _read("ios/NorthStar/Views/DualChartRevealView.swift")
    assert "baziFlip" in model
    assert "pillarCount = 4" in model
    assert "pillarFlip" in view or "PillarFlip" in view or "rotation3DEffect" in view
    assert "InkMotion.pillarFlipDuration" in view
    assert 'accessibilityIdentifier("reveal.baziPillars")' in view
    assert "年" in view and "四柱" in view


# --- AC: 紫微十二宮 build animation ---


def test_ziwei_twelve_palace_build_animation():
    model = _read("ios/NorthStar/Onboarding/DualChartRevealModel.swift")
    view = _read("ios/NorthStar/Views/DualChartRevealView.swift")
    assert "ziweiBuild" in model
    assert "palaceCount = 12" in model
    assert "radialBuildOrder" in model
    assert "radial" in model.lower() or "radialBuild" in model
    assert 'accessibilityIdentifier("reveal.ziweiBuild")' in view
    assert "十二宮" in view


# --- AC: Summary card 五行 + 命宮主星 ---


def test_summary_card_wuxing_and_ming_gong():
    model = _read("ios/NorthStar/Onboarding/DualChartRevealModel.swift")
    view = _read("ios/NorthStar/Views/DualChartRevealView.swift")
    assert "fiveElementRatios" in model
    assert "mingGongStars" in model
    assert "summary" in model
    assert 'accessibilityIdentifier("reveal.summary")' in view
    assert "五行" in view
    assert "命宮主星" in view
    assert "WuXingColors.orderZh" in view or "fiveElementsStrip" in view


# --- AC: Loading / error + reduced-motion ---


def test_loading_error_and_reduced_motion():
    model = _read("ios/NorthStar/Onboarding/DualChartRevealModel.swift")
    view = _read("ios/NorthStar/Views/DualChartRevealView.swift")
    assert "case loading" in model or ".loading" in model
    assert "case error" in model or ".error" in model
    assert "reduceMotion" in model
    assert "accessibilityReduceMotion" in view
    assert 'accessibilityIdentifier("reveal.loading")' in view
    assert 'accessibilityIdentifier("reveal.error")' in view
    assert "TaijiSpinnerView" in view


# --- Wiring into onboarding ---


def test_onboarding_wires_reveal_step():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "DualChartRevealView" in onboarding
    assert "revealController" in onboarding
    assert "revealStep" in onboarding
    assert "beginReveal" in onboarding
    # NS-92 — reveal continue → climax → finishOnboarding (was completeAfterReveal).
    assert "advanceToClimax" in onboarding
    assert "finishOnboarding" in onboarding
    assert "OnboardingClimaxView" in onboarding


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/DualChartRevealTests.swift")
    assert "baziFlip" in tests or "Pillar" in tests
    assert "radial" in tests.lower() or "ziweiBuild" in tests
    assert "summary" in tests.lower() or "MingGong" in tests or "mingGong" in tests
    assert "reduceMotion" in tests or "ReduceMotion" in tests
    assert "error" in tests.lower() or "Loading" in tests


@pytest.mark.parametrize(
    "path",
    [
        IOS / "Onboarding" / "DualChartRevealModel.swift",
        IOS / "Views" / "DualChartRevealView.swift",
        IOS / "Views" / "OnboardingView.swift",
        TESTS / "DualChartRevealTests.swift",
    ],
)
def test_ns24_files_exist(path: Path):
    assert path.is_file(), f"missing {path}"
