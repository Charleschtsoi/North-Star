"""NS-64 acceptance smoke — Daily 「今日一識」 micro-lesson curiosity loop.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Daily surface shows one lesson card linked to today's 干支 or 流日 star ---


def test_daily_lesson_model_and_card_exist():
    model = _read("ios/NorthStar/Models/DailyLesson.swift")
    assert "struct DailyLesson" in model
    assert "enum DailyLessonLibrary" in model
    assert "enum DailyLessonAnchorKind" in model
    assert "case ganzhi" in model
    assert "case star" in model
    assert "func resolve" in model
    assert "dayPillarLabel" in model
    assert "liuriMajorStars" in model
    assert "今日一識" in model

    card = _read("ios/NorthStar/Views/DailyLessonCard.swift")
    assert "struct DailyLessonCard" in card
    assert "dailyLesson.primaryCTA" in card
    assert "dailyLesson.learnMore" in card


def test_wired_on_daily_surface():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailyLessonCard" in daily
    assert "dailyLessonSection" in daily
    assert "DailyLessonLibrary.resolve" in daily
    assert "dailyLesson.surface.daily" in daily
    assert "liuriMajorStars" in daily


# --- AC: Lesson length ≤ ~120 繁中 characters + optional EN ---


def test_template_bodies_within_120_zh_chars():
    model = _read("ios/NorthStar/Models/DailyLesson.swift")
    assert "maxBodyZhCharacters = 120" in model
    # Extract bodyZh: "..." string literals from Template inits.
    bodies = re.findall(r'bodyZh:\s*"([^"]+)"', model)
    assert len(bodies) >= 20, f"expected stem+star templates, got {len(bodies)}"
    for body in bodies:
        assert len(body) <= 120, f"body len {len(body)}: {body[:40]}…"
        assert len(body) > 0
    # Optional EN present on templates.
    en_bodies = re.findall(r'bodyEn:\s*"([^"]+)"', model)
    assert len(en_bodies) == len(bodies)


# --- AC: Learn more → glossary stub or Explore; one primary CTA; no autoplay video ---


def test_learn_more_routes_to_explore_or_glossary():
    model = _read("ios/NorthStar/Models/DailyLesson.swift")
    assert "glossaryKey" in model
    assert "bazi.ganzhi" in model
    assert "ziwei.star." in model
    assert "exploreDeepLink" in model
    assert "AppTab.explore" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "navigation.selectedTab = .explore" in daily
    assert "學多一點" in model or "learnMore" in daily

    card = _read("ios/NorthStar/Views/DailyLessonCard.swift")
    assert "onLearnMore" in card
    assert "VideoPlayer" not in card
    assert "AVPlayer" not in card
    assert "import AVKit" not in card
    assert "import AVFoundation" not in card
    # Exactly one primary button style usage for complete CTA.
    assert card.count("NorthStarPrimaryButtonStyle()") == 1
    assert "讀完了" in model or "primaryCTA" in card
    # Doc comment forbids autoplay video (AC); no media player APIs above.
    assert "No autoplay video" in card or "no autoplay video" in card.lower()


def test_finite_day_bound_progress_store():
    model = _read("ios/NorthStar/Models/DailyLesson.swift")
    assert "enum DailyLessonProgressStore" in model
    assert "markCompleted" in model
    assert "isCompleted" in model
    assert "northstar.dailyLesson.completed." in model


# --- AC: Analytics daily_lesson_open / daily_lesson_complete ---


def test_analytics_events_and_helpers():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyLessonOpen = "daily_lesson_open"' in events
    assert 'case dailyLessonComplete = "daily_lesson_complete"' in events
    # Outside core funnel list.
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "dailyLessonOpen" not in core_block
    assert "dailyLessonComplete" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackDailyLessonOpen" in service
    assert "func trackDailyLessonComplete" in service

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackDailyLessonOpen" in daily
    assert "trackDailyLessonComplete" in daily


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/DailyLessonTests.swift")
    assert "DailyLessonTests" in tests
    assert "testResolvesStemFromDayPillar" in tests
    assert "testResolvesStarFromLiuriPalaceOnOddDays" in tests
    assert "testAllTemplateBodiesWithinBudget" in tests
    assert "testLearnMoreRoutesToExploreDeepLink" in tests
    assert "testAnalyticsDailyLessonOpenAndComplete" in tests
    assert "daily_lesson_open" in tests
    assert "daily_lesson_complete" in tests

    analytics_tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "daily_lesson_open" in analytics_tests
    assert "testDailyLessonAnalyticsHelpers" in analytics_tests
