"""NS-99 acceptance smoke — Morning first-viewport 「今日一句」 skim hierarchy.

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


# --- AC: unread first viewport = brand + identity + one sentence + support ---


def test_morning_lead_model_and_resolve():
    model = _read("ios/NorthStar/Models/MorningLead.swift")
    assert "enum MorningLead" in model
    assert "func resolve(" in model
    assert "func supportingClause(" in model
    assert "func baziPeekClause(" in model
    assert "func ziweiPeekClause(" in model
    assert "bannedLeadFragments" in model
    assert 'firstViewportEvent = "daily_first_viewport_impression"' in model
    assert 'dualPeekEvent = "dual_peek_tap"' in model
    assert 'timeToGuidanceEvent = "time_to_first_guidance_ms"' in model
    assert "八字 · 紫微" in model
    assert "今日已讀" in model
    assert "大凶" in model


def test_daily_home_first_viewport_hierarchy():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningLeadView" in daily
    assert "MorningLead.resolve" in daily
    assert "hero(guidance)" in daily
    assert "IdentityGreetingView" in daily
    assert "depthBelowFold" in daily
    assert "Brand.appName" in daily or "topBar" in daily

    greeting_idx = daily.index("IdentityGreetingView")
    hero_idx = daily.index("hero(guidance)")
    depth_idx = daily.index("depthBelowFold")
    weather_idx = daily.index("weatherScores(guidance)")
    yiji_idx = daily.index("yiJi(guidance)")
    assert greeting_idx < hero_idx
    assert hero_idx < depth_idx
    assert depth_idx < weather_idx
    assert depth_idx < yiji_idx


def test_scores_and_yiji_below_fold_not_in_hero():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    hero_start = daily.index("private func hero(")
    hero_end = daily.index("/// Depth stack below first fold", hero_start)
    hero_body = daily[hero_start:hero_end]
    assert "weatherScores" not in hero_body
    assert "yiJi" not in hero_body
    assert "DailyWeatherScoreStrip" not in hero_body
    assert "DailyAgencyOptionsView" not in hero_body
    assert "TabView" not in hero_body


# --- AC: dual peek + path to 今日已讀 ---


def test_dual_peek_and_mark_done_in_lead_view():
    view = _read("ios/NorthStar/Views/MorningLeadView.swift")
    assert "struct MorningLeadView" in view
    assert "morningLead.dualPeek" in view
    assert "morningLead.markDone" in view
    assert "morningLead.baziClause" in view
    assert "morningLead.ziweiClause" in view
    assert "八字" in view or "peekLabel" in view
    assert "onMarkDone" in view


def test_path_to_ns78_remains():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningRitualCompleteFooter" in daily
    assert "performMorningRitualComplete" in daily
    assert "morningLead.markDone" in daily or "onMarkDone" in daily


# --- AC: agency tone / no paywall-before-sentence ---


def test_no_fear_paywall_in_lead_path():
    model = _code_lines(_read("ios/NorthStar/Models/MorningLead.swift"))
    view = _code_lines(_read("ios/NorthStar/Views/MorningLeadView.swift"))
    assert "SoftPaywall" not in view
    assert "ProgressView" not in view
    for banned in ("必做", "unlock", "訂閱才能"):
        assert banned in model  # listed as banned fragments
    assert "bannedLeadFragments" in model


def test_calm_skeleton_no_spinner_void():
    view = _read("ios/NorthStar/Views/MorningLeadView.swift")
    assert "morningLead.skeleton" in view or "leadSkeleton" in view
    assert "RoundedRectangle" in view
    assert "ProgressView" not in _code_lines(view)


# --- AC: analytics outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyFirstViewportImpression = "daily_first_viewport_impression"' in events
    assert 'case dualPeekTap = "dual_peek_tap"' in events
    assert 'case timeToFirstGuidanceMs = "time_to_first_guidance_ms"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 450]
    assert "dailyFirstViewportImpression" not in core_block
    assert "dualPeekTap" not in core_block
    assert "timeToFirstGuidanceMs" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyFirstViewportImpression" in service
    assert "trackDualPeekTap" in service
    assert "trackTimeToFirstGuidanceMs" in service


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/MorningLeadTests.swift")
    assert "MorningLeadTests" in tests
    assert "testResolveBuildsLeadSupportAndDualPeek" in tests
    assert "testDailyHomeWiresMorningLeadHierarchy" in tests
    assert "testAnalyticsEventsOutsideCoreFunnel" in tests
    assert "testBannedLeadSanitizedToSkeleton" in tests
