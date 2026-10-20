"""NS-78 acceptance smoke — Morning finite 「今日已讀」 ritual complete.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: minimal morning complete condition ---


def test_complete_condition_identity_insight_and_done():
    model = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert "struct MorningRitualCompleteCondition" in model
    assert "identityVisible" in model
    assert "primaryInsightSeen" in model
    assert "usedCheckIn" in model
    assert "usedExplicitDone" in model
    assert "var canComplete" in model
    assert "identityVisible && primaryInsightSeen" in model
    assert "usedCheckIn || usedExplicitDone" in model


# --- AC: soft ink-fade footer / bilingual done copy ---


def test_done_banner_bilingual_copy():
    model = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert "今日指引已收到。去過你的一天吧。" in model
    assert "Today's guidance is with you. Go live the day." in model
    assert 'explicitCTAZh = "今日已讀"' in model

    footer = _read("ios/NorthStar/Views/MorningRitualCompleteFooter.swift")
    assert "MorningRitualCompleteFooter" in footer
    assert "morningRitual.doneBanner" in footer
    assert "easeInOut" in footer
    assert "MorningRitualCompleteCopy.doneZh" in footer


# --- AC: no streak / day X / broken-flame / shame ---


def test_no_streak_or_shame_chrome_on_daily():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningRitualCompleteFooter" in daily
    assert "morningRitualCompleteSection" in daily
    assert "softStreak" not in daily
    assert "連續回來" not in daily
    assert "斷簽" not in daily
    assert "破功" not in daily

    model = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert "bannedUIFragments" in model
    assert "連續回來" in model
    assert "斷簽" in model


# --- AC: local-day scoped; resets after midnight ---


def test_completion_is_local_day_keyed():
    model = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert "enum MorningRitualStore" in model
    assert "func dayKey" in model
    assert "yyyy-MM-dd" in model or "%04d-%02d-%02d" in model
    assert "completePrefix" in model
    assert "func isComplete" in model
    assert "func markComplete" in model


# --- AC: max 1 secondary nudge ---


def test_max_one_secondary_nudge():
    model = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert "secondaryNudgeZh" in model
    assert "想再看一眼今日一識" in model

    footer = _read("ios/NorthStar/Views/MorningRitualCompleteFooter.swift")
    assert "secondaryNudgeTitle" in footer
    assert "morningRitual.secondaryNudge" in footer

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    # Single optional nudge path — not a feed of teasers.
    assert "secondaryNudgeTitle: secondary" in daily
    assert "DailyLessonProgressStore.isCompleted" in daily


# --- AC: analytics morning_ritual_complete ---


def test_analytics_morning_ritual_complete():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case morningRitualComplete = "morning_ritual_complete"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "morningRitualComplete" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackMorningRitualComplete" in service
    assert "duration_sec" in service
    assert "used_explicit_done" in service

    model = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert 'analyticsEventName = "morning_ritual_complete"' in model
    assert "durationSeconds" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackMorningRitualComplete" in daily


# --- AC: works offline with NS-73/74 content path ---


def test_offline_local_store_no_network():
    model = _read("ios/NorthStar/Models/MorningRitualComplete.swift")
    assert "UserDefaults" in model
    assert "Works offline" in model or "offline" in model.lower()
    # No URLSession / APIClient in the complete store.
    assert "URLSession" not in model
    assert "APIClient" not in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningRitualStore.markSessionStarted" in daily
    assert "DailyGuidanceLibrary.guidance" in daily


# --- XCTest companion ---


def test_xctest_companion_covers_acceptance():
    tests = _read("ios/NorthStarTests/MorningRitualCompleteTests.swift")
    assert "MorningRitualCompleteTests" in tests
    assert "testCompleteRequiresIdentityInsightAndDoneControl" in tests
    assert "testCheckInAlsoSatisfiesDoneControl" in tests
    assert "testCompletionIsLocalDayScoped" in tests
    assert "testDoneCopyBilingualAndCalm" in tests
    assert "testDailyHomeHasNoStreakChrome" in tests
    assert "testAnalyticsMorningRitualComplete" in tests
    assert "testSecondaryNudgeCopyIsQuietSingleOption" in tests
    assert "morning_ritual_complete" in tests
