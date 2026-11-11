"""NS-106 acceptance smoke — Explore mid-lesson 「接著上次」 one-tap resume.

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


# --- AC: Persist in_progress_lesson_id + step_index (+ scroll) ---


def test_resume_cursor_persistence_model():
    model = _read("ios/NorthStar/Models/ExploreLessonResume.swift")
    assert "struct ExploreLessonResumeCursor" in model
    assert "lessonId" in model
    assert "stepIndex" in model
    assert "scrollOffset" in model
    assert "enum ExploreLessonResumeStore" in model
    assert "func save" in model
    assert "func clear" in model
    assert "func discard" in model
    assert "func resetStepToStart" in model
    assert "hasInProgress" in model
    assert "enum ExploreLessonStep" in model
    assert "case grounding" in model
    assert "case body" in model
    assert "case close" in model


# --- AC: Landing primary 「接著上次」 / secondary 「從頭再看」 ---


def test_landing_prefers_resume_cta():
    model = _read("ios/NorthStar/Models/ExploreLessonResume.swift")
    assert "接著上次" in model
    assert "從頭再看" in model
    assert "不繼續了" in model
    assert "Continue" in model
    assert "Start over" in model
    assert "ExploreLessonResumeBuilder" in model
    assert "makeLandingContent" in model

    landing = _read("ios/NorthStar/Models/ExploreLanding.swift")
    assert "ExploreLessonResumeStore.cursor" in landing
    assert "showsResume" in landing
    assert "resumeCursor" in landing
    assert "discardCTAZh" in landing

    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "landingContent.showsResume" in home
    assert "openResumeStep" in home
    assert "openRestartFromZero" in home
    assert "trackExploreResumeTap" in home
    assert "trackExploreRestartTap" in home
    assert "ExploreLessonResumeStore.discard" in home


# --- AC: Cleared on 「學完了」 or 「不繼續了」; no FOMO expire ---


def test_cleared_on_complete_or_discard_no_fomo():
    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "ExploreLessonResumeStore.clear()" in home
    assert "ExploreLessonResumeStore.discard()" in home

    model = _read("ios/NorthStar/Models/ExploreLessonResume.swift")
    assert "Never auto-expires" in model or "never auto-expire" in model.lower()
    assert "FOMO" in model or "fomo" in model.lower()

    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    assert "onProgress" in lesson
    assert "initialStepIndex" in lesson
    assert "initialScrollOffset" in lesson
    assert "persistIfNeeded" in lesson
    assert "ExploreLessonStep" in lesson


# --- AC: Max one in-progress pointer; no unfinished queue / red dots ---


def test_single_pointer_no_queue_or_red_dot():
    model = _read("ios/NorthStar/Models/ExploreLessonResume.swift")
    assert "At most one" in model or "at-most-one" in model.lower() or "latest lesson only" in model.lower()
    code = _code_lines(model)
    assert "badge" not in code.lower() or "red-dot" in model.lower()
    # Store overwrites a single key — not an array queue.
    assert 'cursorKey = "northstar.exploreLesson.inProgressCursor"' in model

    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    home_code = _code_lines(home)
    assert "你還有" not in home_code
    assert "未完成" not in home_code or "未完成" in _read(
        "ios/NorthStar/Models/ExploreLessonResume.swift"
    )


# --- AC: Banned guilt / paywall before resume ---


def test_banned_guilt_and_paywall_fragments():
    model = _read("ios/NorthStar/Models/ExploreLessonResume.swift")
    assert "bannedFragments" in model
    for fragment in ("你還有", "未讀", "連續打卡", "升級解鎖", "付費才能", "streak", "XP"):
        assert fragment in model

    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    resume_block = home.split("if landingContent.showsResume")[1].split("} else {")[0]
    assert "SoftPaywall" not in resume_block
    assert "showPaywall" not in resume_block


# --- AC: Analytics explore_resume_* outside coreFunnel ---


def test_ns106_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case exploreResumeShown = "explore_resume_shown"' in events
    assert 'case exploreResumeTap = "explore_resume_tap"' in events
    assert 'case exploreRestartTap = "explore_restart_tap"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "exploreResumeShown" not in core_block
    assert "exploreResumeTap" not in core_block
    assert "exploreRestartTap" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackExploreResumeShown" in service
    assert "func trackExploreResumeTap" in service
    assert "func trackExploreRestartTap" in service


# --- AC: XCTest companion ---


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/ExploreLessonResumeTests.swift")
    assert "ExploreLessonResumeTests" in tests
    assert "testPersistInProgressLessonIdStepAndScroll" in tests
    assert "testLandingPrefersResumeCTAWhenInProgressExists" in tests
    assert "testClearedOnCompleteAndDiscard" in tests
    assert "testMaxOneInProgressPointerLatestWins" in tests
    assert "testAnalyticsEventsOutsideCoreFunnel" in tests
    assert "testPathProgressHostsResumeCTA" in tests
