"""NS-68 acceptance smoke — Explore 循序命理學堂 progressive path.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Progressive path of finite modules in fixed order ---


def test_fixed_module_order_twelve_to_sihua():
    model = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "enum ExplorePathModuleId" in model
    assert "palace_roles" in model
    assert "major_stars" in model
    assert "day_master_wuxing" in model
    assert "sihua_intro" in model
    assert "十二宮職掌" in model
    assert "十四主星性格" in model
    assert "日主與五行" in model
    assert "四化入門" in model
    # CaseIterable order matches v1 path.
    cases = re.findall(r"case (\w+) = \"([^\"]+)\"", model)
    ids = [raw for _, raw in cases if raw in {
        "palace_roles", "major_stars", "day_master_wuxing", "sihua_intro"
    }]
    assert ids == [
        "palace_roles",
        "major_stars",
        "day_master_wuxing",
        "sihua_intro",
    ]

    stub = json.loads(_read("backend/app/content/explore_path/modules.json"))
    assert stub["order"] == ids
    assert stub["unlock_policy"]["autoplay_next"] is False
    assert stub["unlock_policy"]["max_new_unlocks_per_calendar_day"] == 1


# --- AC: My-chart grounding from stored 日主 / 命宮 ---


def test_my_chart_grounding_not_generic_paste():
    model = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "struct ExploreChartFacts" in model
    assert "dayMaster" in model
    assert "mingGongStars" in model
    assert "groundingZh" in model
    assert "你的命宮" in model or "命宮主星" in model
    assert "日主" in model
    # Factory may be multiline: `from(\n        identity:`
    assert "static func from(" in model and "identity: DualIdentitySummary" in model


# --- AC: ≤3 min session; 學完了 end; no autoplay next ---


def test_finite_session_and_done_cta_no_autoplay():
    model = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "sessionMinutesTarget = 3" in model
    assert "學完了" in model
    assert "doneCTA" in model

    lesson = _read("ios/NorthStar/Views/ExploreLessonView.swift")
    assert "學完了" in lesson or "ExplorePathKeys.doneCTA" in lesson
    assert "do not push the next lesson" in lesson.lower() or "Stay on end state" in lesson
    assert "autoplay" in lesson.lower() or "No autoplay" in lesson or "no autoplay" in lesson.lower()
    assert lesson.count("NorthStarPrimaryButtonStyle()") == 1


# --- AC: Max one new unlock suggestion per calendar day ---


def test_one_new_unlock_per_day_gate():
    model = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "enum ExplorePathProgressStore" in model
    assert "markCompleted" in model
    assert "syncDailyUnlock" in model
    assert "lastUnlockDay" in model or "lastUnlockDayKey" in model
    assert "unlockedThrough" in model
    assert "suggestedModule" in model
    assert "lastUnlockDayKey(defaults: defaults) == dayKey" in model


# --- AC: Tone bans + 繁中 primary ---


def test_tone_bans_and_bilingual_chrome():
    model = _read("ios/NorthStar/Models/ExplorePathModule.swift")
    assert "bannedFragments" in model
    for fragment in ("大凶", "倒霉", "連續打卡", "保證獲利"):
        assert fragment in model
    assert "enum ExplorePathL10n" in model
    assert "zhHant" in model
    assert "titleEn" in model

    for body in ExplorePathLibrary_bodies_from_swift(model):
        for banned in ("大凶", "倒霉", "必死", "保證獲利", "連續打卡"):
            assert banned not in body, f"banned {banned} in body: {body[:40]}"


def ExplorePathLibrary_bodies_from_swift(model: str) -> list[str]:
    # Pull triple-quoted bodyZh blocks from the Swift source.
    return re.findall(r'bodyZh:\s*"""(.*?)"""', model, flags=re.S)


# --- AC: Analytics explore_lesson_* ---


def test_analytics_events_and_helpers():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case exploreLessonOpen = "explore_lesson_open"' in events
    assert 'case exploreLessonComplete = "explore_lesson_complete"' in events
    assert 'case exploreLessonToChart = "explore_lesson_to_chart"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "exploreLessonOpen" not in core_block
    assert "exploreLessonComplete" not in core_block
    assert "exploreLessonToChart" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackExploreLessonOpen" in service
    assert "func trackExploreLessonComplete" in service
    assert "func trackExploreLessonToChart" in service

    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "trackExploreLessonOpen" in home
    assert "trackExploreLessonComplete" in home
    assert "trackExploreLessonToChart" in home


# --- AC: Does not replace NS-47 glossary; stub content OK ---


def test_does_not_replace_glossary_academy():
    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "GlossaryAcademyView" in home
    assert "命理學堂" in home
    assert "ExplorePathCard" in home
    assert "循序命理學堂" in _read("ios/NorthStar/Models/ExplorePathModule.swift")

    stub_path = ROOT / "backend/app/content/explore_path/modules.json"
    assert stub_path.is_file()
    stub = json.loads(stub_path.read_text(encoding="utf-8"))
    assert "Does not replace NS-47" in stub["note"] or "NS-47" in stub["note"]


# --- Wire + XCTest companion ---


def test_explore_home_wires_path_and_xctest_exists():
    home = _read("ios/NorthStar/Views/ExploreHomeView.swift")
    assert "ExplorePathCard" in home
    assert "ExploreLessonView" in home
    assert "navigation.selectedTab = .charts" in home

    xctest = ROOT / "ios/NorthStarTests/ExplorePathTests.swift"
    assert xctest.is_file()
    text = xctest.read_text(encoding="utf-8")
    assert "ExplorePath" in text
    assert "NS-68" in text
