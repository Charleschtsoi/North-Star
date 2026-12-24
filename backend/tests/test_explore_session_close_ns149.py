"""NS-149 acceptance smoke — Explore 「這一頁夠了」 finite micro-lesson close.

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


# --- AC: shared ExploreSessionFooter + 「這一頁夠了」 ---


def test_shared_session_close_model_and_footer():
    model = _read("ios/NorthStar/Models/ExploreSessionClose.swift")
    assert "enum ExploreSessionClose" in model
    assert 'enoughZh = "這一頁夠了"' in model
    assert 'enoughEn = "This page is enough"' in model
    assert 'enoughAltZh = "先這樣就好"' in model
    assert 'curiosityZh = "下一個好奇"' in model
    assert "enum EntryContext" in model
    assert "case daily" in model
    assert "case explore" in model
    assert "case chart" in model
    assert "case lesson" in model
    assert "bannedFragments" in model
    assert "別放棄" in model
    assert "今日未完成" in model
    assert "elapsedSeconds" in model

    footer = _read("ios/NorthStar/Views/ExploreSessionFooter.swift")
    assert "struct ExploreSessionFooter" in footer
    assert "exploreSession.footer" in footer
    assert "NorthStarPrimaryButtonStyle" in footer
    assert "ExploreSessionClose.SoftCopy.enough" in footer
    code = _code_lines(footer)
    assert "XP" not in code
    assert "streak" not in code.lower()
    assert "badge" not in code.lower()
    assert "leaderboard" not in code.lower()


# --- AC: all micro-explain surfaces show primary close ---


def test_all_micro_explain_surfaces_wire_footer():
    daily = _read("ios/NorthStar/Views/DailyTermExplainSheet.swift")
    assert "ExploreSessionFooter" in daily
    assert "dailyTerm.sheet.dismiss" in daily
    assert "trackExplorePageClose" in daily
    assert "EntryContext.daily" in daily

    glossary = _read("ios/NorthStar/Views/GlossaryAcademyView.swift")
    assert "ExploreSessionFooter" in glossary
    assert "explore.glossary.enoughCTA" in glossary
    assert "trackExplorePageClose" in glossary

    bridge = _read("ios/NorthStar/Views/DualThemeBridgeView.swift")
    assert "ExploreSessionFooter" in bridge
    assert "exploreBridge.closeCTA" in bridge
    assert "trackExplorePageClose" in bridge
    assert "handleEnough" in bridge

    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    assert "ExploreSessionFooter" in lesson
    assert "exploreLesson.enoughCTA" in lesson
    assert "handlePageEnough" in lesson
    assert "persistIfNeeded" in lesson

    chip = _read("ios/NorthStar/Models/DailyTermChip.swift")
    assert "ExploreSessionClose.SoftCopy.enoughZh" in chip

    dual = _read("ios/NorthStar/Models/DualThemeBridge.swift")
    assert "ExploreSessionClose.SoftCopy.enoughZh" in dual


# --- AC: primary close returns to entry context; never auto-opens next ---


def test_close_never_auto_opens_next_lesson():
    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    # Extract handlePageEnough body (mid-path close).
    marker = "private func handlePageEnough()"
    assert marker in lesson
    body = lesson.split(marker, 1)[1].split("private func ", 1)[0]
    assert "persistIfNeeded" in body
    assert "dismiss()" in body
    assert "openModule" not in body
    assert "NavigationLink" not in body
    assert "trackExplorePageClose" in body

    bridge_home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "closeBridgeCard" in bridge_home
    # Adjacent nudge only after explicit close — never NavigationLink auto-push.
    assert "showBridgeNudge = true" in bridge_home
    assert "trackExplorePageNudgeAccept" in bridge_home


# --- AC: mid-path updates resume; no FOMO chrome ---


def test_mid_path_resume_and_no_fomo():
    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    assert "onProgress" in lesson
    assert "persistIfNeeded" in lesson
    # Path graduation stays distinct.
    assert "exploreLesson.doneCTA" in lesson
    code = _code_lines(lesson)
    assert "別放棄" not in code
    assert "今日未完成" not in code
    assert "XP" not in code
    assert "streak" not in code.lower()


# --- AC: telemetry close vs nudge accept + time-to-close ---


def test_analytics_page_close_and_nudge_accept():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'explorePageClose = "explore_page_close"' in events
    assert 'explorePageNudgeAccept = "explore_page_nudge_accept"' in events
    assert 'case .explorePageClose: return "這一頁夠了"' in events
    assert 'case .explorePageNudgeAccept: return "接下一個好奇"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackExplorePageClose(" in service
    assert "seconds_open" in service
    assert "entry_context" in service
    assert "func trackExplorePageNudgeAccept(" in service

    tests = _read("ios/NorthStarTests/ExploreSessionCloseTests.swift")
    assert "ExploreSessionCloseTests" in tests
    assert "explore_page_close" in tests
    assert "explore_page_nudge_accept" in tests
    assert "seconds_open" in tests


# --- AC: DualThemeBridge / Daily keep shared enough copy ---


def test_shared_copy_aliases():
    assert 'enoughZh = "這一頁夠了"' in _read(
        "ios/NorthStar/Models/ExploreSessionClose.swift"
    )
    assert "ExploreSessionClose.SoftCopy.enoughZh" in _read(
        "ios/NorthStar/Models/DualThemeBridge.swift"
    )
    assert "ExploreSessionClose.SoftCopy.enoughZh" in _read(
        "ios/NorthStar/Models/DailyTermChip.swift"
    )
