"""NS-31 acceptance smoke — 紫微 大限 timeline UI (SwiftUI source contracts).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
Also cross-checks classical direction / 起限 against the engine transits module.
"""

from __future__ import annotations

from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Horizontal scroll; current period highlighted ---


def test_daxian_timeline_horizontal_scroll_and_current():
    engine = _read("ios/NorthStar/Engine/ZiWei/DaxianEngine.swift")
    assert "enum DaxianEngine" in engine
    assert "struct Decade" in engine
    assert "isCurrent" in engine
    assert "陽男陰女" in engine or "daxianForward" in engine
    assert "起限" in engine or "startAge" in engine

    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "daxianTimelineSection" in view
    assert "ScrollView(.horizontal" in view
    assert 'accessibilityIdentifier("ziwei.daxianTimeline")' in view
    assert "daxianChip" in view
    assert "selectedDaxianIndex" in view
    assert "當前" in view
    assert "isCurrent" in view


# --- AC: Tap period → chart updates to that 大限 ---


def test_tap_daxian_updates_chart():
    engine = _read("ios/NorthStar/Engine/ZiWei/DaxianEngine.swift")
    assert "displayPalaceName" in engine
    assert "overlayPayload" in engine
    assert "isDaxianLifePalace" in engine

    overlay = _read("ios/NorthStar/Engine/ZiWei/SiHuaOverlayEngine.swift")
    assert "selectedDaxianIndex" in overlay
    assert "DaxianEngine.timeline" in overlay or "DaxianEngine.overlayPayload" in overlay

    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "selectedDaxianIndex = decade.index" in view
    assert "ziwei.palace.daxianName." in view
    assert "ziwei.centerPanel.daxian" in view
    assert "buildBundle" in view
    assert "selectedDaxianIndex" in view


# --- AC: AI interpretation hook for premium (Phase 2 stub) ---


def test_ai_interpretation_hook_phase2_stub():
    engine = _read("ios/NorthStar/Engine/ZiWei/DaxianEngine.swift")
    assert "AIInterpretationHook" in engine
    assert "isPhase2Stub" in engine
    assert "promptStub" in engine
    assert "canInvoke" in engine
    assert "ziwei.daxian.aiHook" in engine

    view = _read("ios/NorthStar/Views/ZiWeiPalaceGridView.swift")
    assert "DaxianAIStubSheet" in view
    assert "AI 解讀此大限" in view
    assert "showDaxianAIStub" in view
    assert "fullTimelines" in view
    assert "ziwei.daxianPaywall" in view or "fullTimelines" in view


# --- XCTest suite present ---


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/DaxianTimelineTests.swift")
    assert "DaxianTimelineTests" in tests
    assert "testTimelineBuildsTwelveDecadesWithCurrentFlag" in tests
    assert "testSelectingDecadeUpdatesOverlayLifePalace" in tests
    assert "testAIInterpretationHookIsPhase2Stub" in tests
    assert "testDisplayPalaceNameChangesWithSelectedDecade" in tests


# --- Classical rules align with NS-19 backend ---


def test_daxian_direction_matches_backend_transits():
    from dataclasses import replace

    from engine.bazi.chart import Gender
    from engine.ziwei.bureau import determine_bureau
    from engine.ziwei.transits import build_daxian_timeline, daxian_direction

    assert daxian_direction(gender=Gender.MALE, year_stem_index=8) is True  # 壬 yang male
    assert daxian_direction(gender=Gender.FEMALE, year_stem_index=8) is False

    # 木三局 number=3; force ming 巳=5 via determine_bureau + replace
    bureau = determine_bureau(8, 5)  # 壬 + 巳
    fake = replace(bureau, number=3, name_zh="木三局")
    tl = build_daxian_timeline(
        gender=Gender.MALE,
        year_stem_index=8,
        ming_gong_position=5,
        bureau=fake,
        birth_year=1992,
        reference_age=15,
    )
    assert tl.forward is True
    assert tl.start_age == 3
    assert len(tl.decades) == 12
    assert tl.decades[0].life_branch_index == 5
    assert tl.decades[1].life_branch_index == 6
    current = next(d for d in tl.decades if d.is_current)
    assert current.index == 1

    swift = _read("ios/NorthStar/Engine/ZiWei/DaxianEngine.swift")
    assert "decadeCount: Int = 12" in swift
    assert "max(2, min(6, bureauNumber))" in swift


def test_chart_home_still_wires_ziwei_grid():
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "ZiWeiPalaceGridView(" in home
