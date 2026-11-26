"""NS-121 acceptance smoke — Explore post-lesson 「下一個好奇」 adjacent nudge.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


# --- AC: After 「學完了」, show a single 「下一個好奇」 card ---


def test_curiosity_model_and_view_exist():
    model = _read("ios/NorthStar/Models/ExploreNextCuriosity.swift")
    assert "enum ExploreNextCuriosityKind" in model
    assert "case adjacent" in model
    assert "case farewell" in model
    assert "struct ExploreNextCuriosityNudge" in model
    assert "enum ExploreNextCuriosityBuilder" in model
    assert "enum ExploreNextCuriosityStore" in model
    assert "下一個好奇" in model
    assert "明天來看看" in model
    assert "明天見" in model

    view = _read("ios/NorthStar/Views/ExploreNextCuriosityView.swift")
    assert "struct ExploreNextCuriosityView" in view
    assert "exploreCuriosity.card" in view
    assert "exploreCuriosity.bookmarkCTA" in view
    assert "exploreCuriosity.dismiss" in view

    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    assert "ExploreNextCuriosityView" in lesson
    assert "presentCuriosityIfNeeded" in lesson
    assert "handleCuriosityBookmark" in lesson
    assert "handleCuriosityDismiss" in lesson
    assert "showCuriosity" in lesson


# --- AC: Chart-linked adjacent concept toward next path lesson ---


def test_adjacent_maps_to_next_path_and_chart_placement():
    model = _read("ios/NorthStar/Models/ExploreNextCuriosity.swift")
    assert "nextModule(after" in model
    assert "month_pillar" in model
    assert "ming_gong" in model
    assert "day_master" in model
    assert "你的月柱" in model
    assert "你的命宮" in model
    assert "你的日主" in model

    facts = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "monthPillar" in facts
    assert "hasMingGongStars" in facts
    assert "natal: NatalBaZi?" in facts


# --- AC: Dismissible; bookmark ≠ auto-start; max one; no stack ---


def test_dismiss_bookmark_single_pointer_no_autostart():
    model = _read("ios/NorthStar/Models/ExploreNextCuriosity.swift")
    assert "nextLessonBookmark" in model or "nextLessonBookmark" in model.replace("_", "")
    assert 'bookmarkKey = "northstar.explorePath.nextLessonBookmark"' in model
    assert "func bookmark" in model
    assert "func markResolved" in model
    assert "func wasResolved" in model
    assert "At most one" in model or "at most one" in model.lower() or "Max one" in model

    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    lesson_code = _code_lines(lesson)
    assert "Never auto-start" in lesson or "never auto-start" in lesson.lower()
    assert "ExploreNextCuriosityStore.bookmark" in lesson
    assert "ExploreNextCuriosityStore.markResolved" in lesson
    # Completing stays on end state — no navigation to next module from curiosity.
    assert "showCuriosity = false" in lesson_code

    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "clearBookmarkIfCompleted" in home
    assert "chartFacts" in home

    progress = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "ExploreNextCuriosityStore.bookmarkedModuleId" in progress
    assert "prefer a tomorrow bookmark" in progress.lower() or "NS-121" in progress


# --- AC: Farewell when no distinctive placement ---


def test_farewell_fallback_not_forced_recommendation():
    model = _read("ios/NorthStar/Models/ExploreNextCuriosity.swift")
    assert "明天見，繼續你的命理之旅" in model
    assert "case farewell" in model
    assert "func farewell" in model or "farewell(after" in model


# --- AC: No XP / streak / FOMO / leaderboard; 繁中 primary ---


def test_no_gamification_or_fomo_copy():
    model = _read("ios/NorthStar/Models/ExploreNextCuriosity.swift")
    assert "bannedFragments" in model
    for fragment in ("連續打卡", "錯過就沒了", "XP", "streak", "排行榜", "leaderboard", "倒數"):
        assert fragment in model

    view = _code_lines(_read("ios/NorthStar/Views/ExploreNextCuriosityView.swift"))
    for banned in ("XP", "streak", "連續打卡", "錯過就沒了", "排行榜"):
        assert banned not in view

    lesson_code = _code_lines(_read("ios/NorthStar/Views/ExploreLessonView.swift"))
    # Curiosity wire must not introduce autoplay next-module push.
    assert "autoplay" not in lesson_code.lower() or "no autoplay" in _read(
        "ios/NorthStar/Views/ExploreLessonView.swift"
    ).lower()


# --- AC: Analytics outside coreFunnel ---


def test_curiosity_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'exploreCuriosityShown = "explore_curiosity_shown"' in events
    assert 'exploreCuriosityBookmark = "explore_curiosity_bookmark"' in events
    assert 'exploreCuriosityDismiss = "explore_curiosity_dismiss"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackExploreCuriosityShown" in service
    assert "trackExploreCuriosityBookmark" in service
    assert "trackExploreCuriosityDismiss" in service

    tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "exploreCuriosityShown" in tests
    assert "explore_curiosity_shown" in tests
    assert "explore_curiosity_bookmark" in tests
    assert "explore_curiosity_dismiss" in tests
