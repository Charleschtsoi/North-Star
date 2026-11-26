"""NS-107 acceptance smoke — Explore in-lesson 「找找你的盤」 guided locate.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: Lesson schema supports optional locate step ---


def test_locate_schema_on_lesson_and_cms():
    model = _read("ios/NorthStar/Models/ExploreLocatePractice.swift")
    assert "struct ExploreLocateStep" in model
    assert "case bazi" in model
    assert "case ziwei" in model
    assert "targetKey" in model
    assert "hintZh" in model
    assert "hintEn" in model

    path_mod = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "let locate: ExploreLocateStep?" in path_mod
    assert "ExploreLocateBuilder.locateStep" in path_mod

    cms = json.loads(_read("backend/app/content/explore_path/modules.json"))
    assert cms["version"] >= 2
    assert "locate_policy" in cms
    for mod in cms["modules"]:
        assert "locate" in mod
        locate = mod["locate"]
        assert locate["system"] in {"bazi", "ziwei"}
        assert "target_key" in locate
        assert "hint_zh" in locate
        assert "hint_en" in locate


# --- AC: Mini chart one highlight; wrong nudge; found / skip ---


def test_locate_view_contracts():
    view = _read("ios/NorthStar/Views/ExploreLocatePracticeView.swift")
    assert "找找你的盤" in view or "ExploreLocateKeys.headline" in view
    assert "找到了" in _read("ios/NorthStar/Models/ExploreLocatePractice.swift")
    assert "先略過" in _read("ios/NorthStar/Models/ExploreLocatePractice.swift")
    assert "exploreLocate.miniChart" in view
    assert "exploreLocate.hint" in view
    assert "exploreLocate.foundCTA" in view
    assert "exploreLocate.skipCTA" in view
    assert "wrongNudge" in _read("ios/NorthStar/Models/ExploreLocatePractice.swift")
    assert "func confirmFound" in _read("ios/NorthStar/Models/ExploreLocatePractice.swift")
    assert "func skip" in _read("ios/NorthStar/Models/ExploreLocatePractice.swift")


def test_lesson_view_wires_locate_before_done():
    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    assert "ExploreLocatePracticeView" in lesson
    assert "lesson.locate" in lesson
    assert "ExploreLessonStep.locate" in lesson
    # Done CTA remains available (skip still allows 學完了).
    assert "exploreLesson.doneCTA" in lesson
    assert "Always available even if locate was skipped" in lesson or "學完了" in _read(
        "ios/NorthStar/Models/ExplorePathModule.swift"
    )


# --- AC: Dual peek at most once / ≤60s ---


def test_dual_peek_finite_sheet():
    model = _read("ios/NorthStar/Models/ExploreLocatePractice.swift")
    assert "dualPeekBudgetSeconds = 60" in model
    assert "offersDualPeek" in model
    assert "struct ExploreLocateDualPeek" in model
    assert "另一盤怎麼說" in model

    view = _read("ios/NorthStar/Views/ExploreLocatePracticeView.swift")
    assert "dualPeekOpenedOnce" in view
    assert "exploreLocate.dualPeekCTA" in view
    assert "exploreLocate.dualPeekSheet" in view
    assert ".medium" in view  # finite sheet, not a second lesson

    # Dual only when mapping exists (七殺 → bazi.shishen).
    assert 'mingGongStars.contains("七殺")' in model
    assert '"bazi.shishen"' in model


# --- AC: No XP / races / leaderboards / FOMO / paywall ---


def test_banned_casino_and_shame_fragments():
    model = _read("ios/NorthStar/Models/ExploreLocatePractice.swift")
    assert "bannedFragments" in model
    for fragment in (
        "大凶",
        "別人找到了",
        "連續打卡",
        "答錯扣分",
        "XP",
        "leaderboard",
        "streak",
        "升級解鎖",
        "付費才能",
    ):
        assert fragment in model

    view_code = _code_lines(_read("ios/NorthStar/Views/ExploreLocatePracticeView.swift"))
    for fragment in ("XP", "streak", "leaderboard", "別人找到了", "付費"):
        assert fragment not in view_code

    cms = json.loads(_read("backend/app/content/explore_path/modules.json"))
    policy = cms["locate_policy"]
    assert policy["skip_always_visible"] is True
    assert policy["skip_still_allows_done"] is True
    assert policy["no_xp_timed_races_leaderboards"] is True
    assert policy["dual_peek_budget_seconds"] == 60


# --- AC: Analytics events outside coreFunnel ---


def test_locate_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'exploreLocateShown = "explore_locate_shown"' in events
    assert 'exploreLocateSuccess = "explore_locate_success"' in events
    assert 'exploreLocateSkip = "explore_locate_skip"' in events
    assert 'exploreLocateDualPeek = "explore_locate_dual_peek"' in events
    assert "顯示探索找盤練習" in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackExploreLocateShown" in service
    assert "func trackExploreLocateSuccess" in service
    assert "func trackExploreLocateSkip" in service
    assert "func trackExploreLocateDualPeek" in service

    # coreFunnel list must not absorb locate events.
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "exploreLocate" not in core_block
    assert "explore_locate_" not in core_block


# --- AC: Resume step index includes locate ---


def test_resume_step_includes_locate():
    resume = _read("ios/NorthStar/Models/ExploreLessonResume.swift")
    assert "case locate = 3" in resume
    assert "ExploreLessonStep.locate.rawValue" in resume or "locate.rawValue" in resume


# --- Home wires chart facts into lesson ---


def test_home_passes_facts_into_lesson():
    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    # NS-121: home centralizes facts via `chartFacts` (identity + optional 月柱 natal).
    assert "facts: chartFacts" in home or "ExploreChartFacts.from(identity:" in home
    assert "ExploreChartFacts.from(identity: resolvedIdentity" in home
    assert "private var chartFacts: ExploreChartFacts" in home
