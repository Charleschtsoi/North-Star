"""NS-117 acceptance smoke — Daily 「兩種天氣」 soft dual-lens.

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


# --- AC: payload-driven soft | none; absent → none; no new engine math ---


def test_payload_driven_resolve_no_engine_math():
    model = _read("ios/NorthStar/Models/DailySoftDivergence.swift")
    assert "enum DailySoftDivergence" in model
    assert "func resolve(payload:" in model
    assert "func parseState(" in model
    assert "case none" in model
    assert "case soft" in model
    assert "struct Payload" in model
    assert "baziLens" in model
    assert "ziweiLens" in model
    assert "bridge" in model
    # No new engine recomputation in this story.
    assert "BaZiDailyEngine" not in model
    assert "distribute_stars" not in model
    assert "build_bazi_matrix" not in model


def test_guidance_carries_optional_soft_divergence_payload():
    lib = _read("ios/NorthStar/Services/DailyGuidanceLibrary.swift")
    assert "softDivergence: DailySoftDivergence.Payload?" in lib
    assert "softDivergence: DailySoftDivergence.Payload? = nil" in lib


# --- AC: none → no empty chrome; soft → 「兩種天氣」 + two lenses + bridge ---


def test_label_and_soft_copy():
    model = _read("ios/NorthStar/Models/DailySoftDivergence.swift")
    assert 'labelZh = "兩種天氣"' in model
    assert "labelEn" in model
    assert "maxCharsPerLens" in model
    assert "maxCharsBridge" in model
    assert "fixtureSoft" in model


def test_view_shows_lenses_and_bridge():
    view = _read("ios/NorthStar/Views/DailySoftDivergenceView.swift")
    assert "struct DailySoftDivergenceView" in view
    assert "dailyDivergence.label" in view
    assert "dailyDivergence.baziLens" in view
    assert "dailyDivergence.ziweiLens" in view
    assert "dailyDivergence.bridge" in view
    assert "dailyDivergence.freeReadable" in view


# --- AC: ban list / free readable / no paywall / no red-alert ---


def test_ban_list_and_no_paywall_blur():
    model = _read("ios/NorthStar/Models/DailySoftDivergence.swift")
    for banned in (
        "互相矛盾所以不准",
        "pick the true fate",
        "大凶",
        "unlock the hidden conflict",
        "paywall",
        "FOMO",
    ):
        assert banned in model

    view = _code_lines(_read("ios/NorthStar/Views/DailySoftDivergenceView.swift"))
    assert "SoftPaywall" not in view
    assert "blur(radius: 8)" not in view
    assert "blur(radius: 12)" not in view
    assert "Color.red" not in view
    assert "免費可讀" in _read("ios/NorthStar/Models/DailySoftDivergence.swift")


# --- AC: below lead / after dual peek (respect NS-99); optional one hop ---


def test_daily_home_wires_below_fold_not_hero():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailySoftDivergenceView" in daily
    assert "softDivergenceSection" in daily
    assert "depthBelowFold" in daily

    hero_start = daily.index("private func hero(")
    depth_start = daily.index("private func depthBelowFold")
    hero_body = daily[hero_start:depth_start]
    assert "DailySoftDivergenceView" not in hero_body
    assert "兩種天氣" not in hero_body
    assert "softDivergenceSection" not in hero_body

    soft_idx = daily.index("softDivergenceSection(guidance)")
    weather_idx = daily.index("weatherScores(guidance)")
    yiji_idx = daily.index("yiJi(guidance)")
    assert soft_idx < weather_idx
    assert soft_idx < yiji_idx

    # Optional chart hop wired (one hop max).
    section = daily[daily.index("private func softDivergenceSection") :]
    section = section[: section.index("\n    /// Below-fold insight depth")]
    assert "onOpenChart" in section
    assert "selectedTab = .charts" in section
    assert "trackDailyDivergenceChartHandoff" in section


# --- AC: analytics outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyDivergenceShown = "daily_divergence_shown"' in events
    assert 'case dailyDivergenceBaziFocus = "daily_divergence_bazi_focus"' in events
    assert 'case dailyDivergenceZiweiFocus = "daily_divergence_ziwei_focus"' in events
    assert 'case dailyDivergenceChartHandoff = "daily_divergence_chart_handoff"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 450]
    assert "dailyDivergenceShown" not in core_block
    assert "dailyDivergenceBaziFocus" not in core_block
    assert "dailyDivergenceZiweiFocus" not in core_block
    assert "dailyDivergenceChartHandoff" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyDivergenceShown" in service
    assert "trackDailyDivergenceBaziFocus" in service
    assert "trackDailyDivergenceZiweiFocus" in service
    assert "trackDailyDivergenceChartHandoff" in service


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/DailySoftDivergenceTests.swift")
    assert "DailySoftDivergenceTests" in tests
    assert "testAbsentOrNoneHidesChrome" in tests
    assert "testSoftWithCompleteLensesResolves" in tests
    assert "testBanListCoversNS117Phrases" in tests
    assert "testDailyHomeWiresDivergenceBelowFoldNotHero" in tests
    assert "testAnalyticsEventsOutsideCoreFunnel" in tests
