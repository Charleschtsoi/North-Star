"""NS-60 acceptance smoke — Home one-tap morning life-guidance ritual.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Home primary CTA 今日指引 / Today's guidance ---


def test_morning_ritual_cta_titles_zh_en():
    state = _read("ios/NorthStar/Models/MorningRitualState.swift")
    assert 'titleZh: "今日指引"' in state
    assert 'titleEn: "Today\'s guidance"' in state
    assert "今日指引已備好" in state
    # Invitation language in user-facing copy — never guilt/FOMO.
    for phase_block_marker in ('case .ready:', 'case .loading:', 'case .empty:', 'case .error:'):
        assert phase_block_marker in state
    assert 'supportingZh: "你又' not in state

    cta = _read("ios/NorthStar/Views/MorningRitualCTA.swift")
    assert "MorningRitualCTA" in cta
    assert 'accessibilityIdentifier("morningRitual.cta")' in cta
    assert 'accessibilityIdentifier("morningRitual.title")' in cta


def test_chart_home_hosts_morning_ritual_cta():
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "MorningRitualCTA" in home
    assert "openMorningRitual" in home
    assert "@EnvironmentObject private var navigation: AppNavigationStore" in home
    assert "MorningRitualModel.resolve" in home


# --- AC: deep-link to NS-32 Daily ---


def test_cta_deep_links_to_daily_tab():
    state = _read("ios/NorthStar/Models/MorningRitualState.swift")
    assert "AppTab.daily.deepLinkURL" in state
    assert "dailyDeepLink" in state
    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "navigation.open(url: MorningRitualModel.dailyDeepLink)" in home
    tab = _read("ios/NorthStar/Navigation/AppTab.swift")
    assert 'case daily' in tab or "daily" in tab
    assert "northstar://tab/" in tab


# --- AC: 日主 · 命宮主星 identity chip ---


def test_identity_chip_near_cta():
    state = _read("ios/NorthStar/Models/MorningRitualState.swift")
    assert "identityChip" in state
    assert "DualIdentitySummary" in state
    cta = _read("ios/NorthStar/Views/MorningRitualCTA.swift")
    assert 'accessibilityIdentifier("morningRitual.identityChip")' in cta


# --- AC: loading / empty / error bilingual-ready ---


def test_calm_phase_copy_bilingual():
    state = _read("ios/NorthStar/Models/MorningRitualState.swift")
    for phase in ("loading", "empty", "error", "ready"):
        assert f"case {phase}" in state
    assert "supportingEn" in state
    assert "supportingZh" in state
    assert "Preparing today's dual-system guidance" in state
    assert "Offline guidance is still available" in state
    assert "Finish chart setup" in state


# --- AC: analytics morning_ritual_tap (NS-50) ---


def test_morning_ritual_tap_analytics_event():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case morningRitualTap = "morning_ritual_tap"' in events
    assert "morning_ritual_tap" in events
    # Must not dilute NS-50 core funnel membership.
    assert "static let coreFunnel" in events
    assert ".morningRitualTap" not in events.split("static let coreFunnel")[1].split("]")[0]

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackMorningRitualTap" in service
    assert ".morningRitualTap" in service

    home = _read("ios/NorthStar/Views/ChartHomeView.swift")
    assert "trackMorningRitualTap" in home


def test_xctest_suite_covers_acceptance():
    tests = _read("ios/NorthStarTests/MorningRitualTests.swift")
    assert "今日指引" in tests
    assert "Today's guidance" in tests
    assert "morning_ritual_tap" in tests
    assert "testDailyDeepLinkTargetsDailyTab" in tests
    assert "testIdentityChipNearCTA" in tests
    assert "testLoadingPhaseWhenGeneratingWithoutIdentity" in tests
    assert "testEmptyPhaseWithoutProfile" in tests
    assert "testErrorPhaseAllowsOfflineDailyOpen" in tests


@pytest.mark.parametrize(
    "path",
    [
        IOS / "Models" / "MorningRitualState.swift",
        IOS / "Views" / "MorningRitualCTA.swift",
        IOS / "Views" / "ChartHomeView.swift",
        IOS / "Analytics" / "AnalyticsEvent.swift",
        IOS / "Analytics" / "AnalyticsService.swift",
        TESTS / "MorningRitualTests.swift",
        TESTS / "AnalyticsTests.swift",
    ],
)
def test_ns60_files_exist(path: Path):
    assert path.is_file(), f"missing {path}"
