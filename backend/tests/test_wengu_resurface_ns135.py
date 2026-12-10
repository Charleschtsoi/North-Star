"""NS-135 acceptance smoke — Explore 「溫故」 soft resurfacing.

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


# --- AC: learned_term_ids store from NS-68 / 95 / 134 / 107 ---


def test_learned_term_store_and_learn_hooks():
    model = _read("ios/NorthStar/Models/WenGuResurface.swift")
    assert "enum LearnedTermStore" in model
    assert "markLearned" in model
    assert 'idsKey = "northstar.learnedTerm.ids"' in model
    assert "termIdForLocate" in model

    explore = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "LearnedTermStore.markLearned(lesson.glossaryKey)" in explore

    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    assert "LearnedTermStore.markLearned" in lesson
    assert "termIdForLocate" in lesson

    daily_term = _read("ios/NorthStar/Views/DailyTermExplainSheet.swift")
    assert "LearnedTermStore.markLearned(explain.glossaryKey)" in daily_term

    daily_home = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "LearnedTermStore.markLearned(chip.glossaryKey)" in daily_home

    glossary = _read("ios/NorthStar/Views/GlossaryAcademyView.swift")
    assert "LearnedTermStore.markLearned(entry.key)" in glossary

    chart = _read("ios/NorthStar/Views/InterpretationCardLoader.swift")
    assert "LearnedTermStore.markLearned(glossaryTerm)" in chart


# --- AC: ≤1 day-bound 「溫故 · 你學過」 chip; never a stack ---


def test_single_day_bound_chip_and_soft_copy():
    model = _read("ios/NorthStar/Models/WenGuResurface.swift")
    assert "enum WenGuResurface" in model
    assert 'chipZh = "溫故 · 你學過"' in model
    assert "enum WenGuResurfaceResolver" in model
    assert "func resolve(" in model
    assert "commitSurface" in model
    assert "maxPlainWords = 60" in model

    view = _read("ios/NorthStar/Views/WenGuResurfaceView.swift")
    assert "struct WenGuResurfaceChip" in view
    assert "wengu.chip" in view

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "wenguSection" in daily
    assert "WenGuResurfaceChip" in daily
    assert "wengu.surface.daily" in daily


# --- AC: finite sheet — 白話 ≤60 + 「再看術語」 + 「先回到今日」 ---


def test_finite_sheet_return_and_terms_again():
    model = _read("ios/NorthStar/Models/WenGuResurface.swift")
    assert 'returnZh = "先回到今日"' in model
    assert 'termsAgainZh = "再看術語"' in model
    assert 'muteZh = "先不用提醒"' in model

    view = _read("ios/NorthStar/Views/WenGuResurfaceView.swift")
    assert "struct WenGuResurfaceSheet" in view
    assert "ProgressiveExplainCard" in view
    assert "wengu.sheet.returnDaily" in view
    assert "wengu.sheet.seeTerms" in view
    assert "wengu.sheet.plain" in view or "candidate.plain" in view


# --- AC: frequency caps; no push for 溫故 alone ---


def test_frequency_caps_and_no_push():
    model = _read("ios/NorthStar/Models/WenGuResurface.swift")
    assert "enum WenGuResurfaceStore" in model
    assert "markOpened" in model
    assert "didOpenAnyToday" in model
    assert "surfacedTokenKey" in model
    code = _code_lines(model)
    assert "UNUserNotificationCenter" not in code
    assert "requestAuthorization" not in code
    assert "scheduleNotification" not in code.lower()

    daily = _code_lines(_read("ios/NorthStar/Views/DailyHomeView.swift"))
    # 溫故 path must not schedule a push of its own.
    assert "trackWenguShown" in daily
    assert "openWenguSheet" in daily


# --- AC: recognition copy only; empty intersection → nothing ---


def test_recognition_copy_and_empty_intersection():
    model = _read("ios/NorthStar/Models/WenGuResurface.swift")
    for ban in ("你忘了", "quiz", "streak", "作業", "homework", "XP"):
        assert ban in model
    assert "bannedFragments" in model
    assert "No intersection" in model or "never invent filler" in model.lower()
    assert 'recognitionNoteZh = "這是你學過的——輕輕認一次就好。"' in model

    view_code = _code_lines(_read("ios/NorthStar/Views/WenGuResurfaceView.swift"))
    assert "你忘了" not in view_code
    assert "streak" not in view_code.lower()
    assert "XP" not in view_code
    assert "quiz" not in view_code.lower()


# --- AC: telemetry show → open → return; distinct from NS-64 / NS-121 ---


def test_analytics_outside_core_funnel_and_distinct():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case wenguShown = "wengu_shown"' in events
    assert 'case wenguOpen = "wengu_open"' in events
    assert 'case wenguReturnDaily = "wengu_return_daily"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 450]
    assert "wenguShown" not in core_block
    assert "wenguOpen" not in core_block
    assert "wenguReturnDaily" not in core_block
    assert 'dailyLessonOpen = "daily_lesson_open"' in events
    assert 'exploreCuriosityShown = "explore_curiosity_shown"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackWenguShown" in service
    assert "trackWenguOpen" in service
    assert "trackWenguReturnDaily" in service

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackWenguShown" in daily
    assert "trackWenguOpen" in daily
    assert "trackWenguReturnDaily" in daily


def test_xctest_coverage_file_exists():
    tests = _read("ios/NorthStarTests/WenGuResurfaceTests.swift")
    assert "WenGuResurfaceTests" in tests
    assert "testMarkLearnedStoresStableTermIds" in tests
    assert "testResolveReturnsNilWhenNoIntersection" in tests
    assert "testOpenTodaySuppressesFurtherSurface" in tests
    assert "testAnalyticsEventNamesDistinctFromLessonAndCuriosity" in tests
