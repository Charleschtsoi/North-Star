"""NS-130 acceptance smoke — Daily 「今天我關心」 day-bound focus lens.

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


# --- AC: compact 「今天我關心」 picker near weather; never blocks 「今日一句」 ---


def test_model_and_picker_exist():
    model = _read("ios/NorthStar/Models/DailyFocusLens.swift")
    assert "enum DailyFocusLens" in model
    assert "enum DailyFocusLensStore" in model
    assert 'titleZh = "今天我關心"' in model
    assert "DailyWeatherScoreCopyBank.domainOrder" in model
    assert "effectiveDomainID" in model
    assert "northstar.daily.focusLens." in model

    picker = _read("ios/NorthStar/Views/DailyFocusLensPicker.swift")
    assert "struct DailyFocusLensPicker" in picker
    assert "dailyFocusLens.title" in picker
    assert "dailyFocusLens.chip." in picker
    assert "SoftPaywall" not in _code_lines(picker)


def test_daily_home_wires_below_fold_not_hero():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailyFocusLensPicker" in daily
    assert "focusLensPicker" in daily
    assert "depthBelowFold" in daily
    assert "refreshFocusLensOverride" in daily
    assert "focusLensOverrideID" in daily

    hero_start = daily.index("private func hero(")
    depth_start = daily.index("private func depthBelowFold")
    hero_body = daily[hero_start:depth_start]
    assert "DailyFocusLensPicker" not in hero_body
    assert "今天我關心" not in hero_body
    assert "focusLensPicker" not in hero_body

    focus_idx = daily.index("focusLensPicker(guidance)")
    weather_idx = daily.index("weatherScores(guidance)")
    yiji_idx = daily.index("yiJi(guidance)")
    assert focus_idx < weather_idx
    assert weather_idx < yiji_idx

    # Must not rewrite MorningLead / 「今日一句」 from the lens path.
    focus_section = daily[daily.index("private func focusLensPicker") :]
    focus_section = focus_section[: focus_section.index("private func weatherScores")]
    assert "headline" not in focus_section
    assert "MorningLead" not in focus_section


# --- AC: domains = shipped meter set; Spec 財運/健康 documented only ---


def test_domains_are_shipped_meter_set():
    weather = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert '("career", "事業")' in weather
    assert '("love", "感情")' in weather
    assert '("energy", "體力")' in weather
    assert '("mood", "心情")' in weather
    assert "財運" in weather  # docs only
    assert "健康" in weather

    model = _read("ios/NorthStar/Models/DailyFocusLens.swift")
    assert "DailyWeatherScoreCopyBank.domainOrder" in model
    assert "Spec" in model or "財運" in model


# --- AC: override emphasizes focus + free readable; optional 宜忌 reorder ---


def test_weather_mapper_accepts_focus_override():
    weather = _read("ios/NorthStar/Models/DailyWeatherScore.swift")
    assert "focusOverrideID" in weather
    assert "DailyFocusLens.effectiveDomainID" in weather


def test_agency_optional_domain_prefer():
    agency = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert "preferDomainID" in agency
    assert "preferDomainOrder" in agency
    assert "DailyFocusLens.softDomainID" in agency


# --- AC: ban list / no streak XP / no FOMO lead rewrite ---


def test_ban_list_covers_fomo_streak_paywall():
    model = _read("ios/NorthStar/Models/DailyFocusLens.swift")
    for banned in (
        "再不看會",
        "wrong focus yesterday",
        "streak",
        "XP",
        "paywall",
        "大凶",
        "FOMO",
    ):
        assert banned in model

    picker = _code_lines(_read("ios/NorthStar/Views/DailyFocusLensPicker.swift"))
    assert "streak" not in picker.lower()
    assert "XP" not in picker
    assert "Color.red" not in picker
    assert "SoftPaywall" not in picker


# --- AC: analytics outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyFocusLensShown = "daily_focus_lens_shown"' in events
    assert 'case dailyFocusLensChanged = "daily_focus_lens_changed"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 450]
    assert "dailyFocusLensShown" not in core_block
    assert "dailyFocusLensChanged" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyFocusLensShown" in service
    assert "trackDailyFocusLensChanged" in service
    assert "DailyFocusLens.domainPropertyKey" in service
    assert 'domainPropertyKey = "daily_focus_lens_domain"' in _read(
        "ios/NorthStar/Models/DailyFocusLens.swift"
    )


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/DailyFocusLensTests.swift")
    assert "DailyFocusLensTests" in tests
    assert "testOverrideReemphasizesMeterAndKeepsFreeReadable" in tests
    assert "testOverridePersistsForDayAndClearsOnEngineReselect" in tests
    assert "testAnalyticsOutsideCoreFunnelAndTracksDomainProperty" in tests
