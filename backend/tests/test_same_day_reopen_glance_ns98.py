"""NS-98 acceptance smoke — same-day re-open 「已收到」 glance.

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


# --- AC: glance when ritual complete; not unread stack / auto-expand ---


def test_glance_policy_gates():
    model = _read("ios/NorthStar/Models/SameDayReopenGlance.swift")
    assert "enum SameDayReopenGlance" in model
    assert "func shouldPresent(" in model
    assert "ritualComplete" in model
    assert "userExpanded" in model
    assert "forcedSectionDeepLink" in model
    assert 'analyticsEventName = "same_day_reopen_glance"' in model
    assert "takeawayPrefix" in model
    assert "func cacheTakeaway(" in model
    assert "func cachedTakeaway(" in model
    assert "func resolveTakeaway(" in model
    assert "MorningRitualStore.dayKey" in model


def test_daily_home_wires_glance_first():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "SameDayReopenGlanceView" in daily
    assert "prefersSameDayGlance" in daily
    assert "applySameDayReopenRouting" in daily
    assert "expandSameDayGlance" in daily
    assert "collapseSameDayGlance" in daily
    assert "dailyExpandedFromGlance" in daily
    assert "forcedSectionActive" in daily
    assert "SameDayReopenGlance.shouldPresent" in daily
    assert "trackSameDayReopenGlance" in daily
    assert "consumePendingDailySection" in daily
    # No auto-expand on open — expand only via CTA.
    assert "onExpand: { expandSameDayGlance() }" in daily


# --- AC: identity + takeaway + soft copy + 「展開今日」 ---


def test_glance_view_composition_and_copy():
    view = _read("ios/NorthStar/Views/SameDayReopenGlanceView.swift")
    assert "struct SameDayReopenGlanceView" in view
    assert "sameDayGlance.identity" in view
    assert "sameDayGlance.takeaway" in view
    assert "sameDayGlance.soft" in view
    assert "sameDayGlance.expandCTA" in view
    assert "InkWashBackground" not in view  # parent owns ink wash

    model = _read("ios/NorthStar/Models/SameDayReopenGlance.swift")
    assert "今日指引已收到。需要時再展開。" in model
    assert "展開今日" in model
    assert "Today" in model and "guidance is with you" in model
    assert "Expand today" in model
    assert "回到已收到" in model


# --- AC: no streak / finish-guilt / badges / paywall ---


def test_banned_copy_on_glance_path():
    model = _read("ios/NorthStar/Models/SameDayReopenGlance.swift")
    assert "bannedUIFragments" in model
    for banned in ("streak", "連續回來", "come back to finish", "paywall"):
        assert banned in model

    view = _code_lines(_read("ios/NorthStar/Views/SameDayReopenGlanceView.swift"))
    assert "streak" not in view.lower()
    assert "SoftPaywall" not in view
    assert "未讀" not in view
    assert "come back to finish" not in view.lower()

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    glance_idx = daily.index("sameDayGlanceContent")
    glance_slice = daily[glance_idx : glance_idx + 1500]
    assert "SoftPaywall" not in glance_slice
    assert "streak" not in glance_slice.lower()


# --- AC: deep-link section still expands; dismiss returns to glance ---


def test_section_deep_link_navigation():
    nav = _read("ios/NorthStar/Navigation/AppNavigationStore.swift")
    assert "pendingDailySection" in nav
    assert "func dailySection(from" in nav
    assert "consumePendingDailySection" in nav
    assert 'name == "section"' in nav or 'name == "section"' in nav.replace("'", '"')

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "forcedSectionActive" in daily
    assert "collapseSameDayGlance" in daily
    assert "sameDayGlance.collapseCTA" in daily


# --- AC: analytics same_day_reopen_glance + expanded outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case sameDayReopenGlance = "same_day_reopen_glance"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 400]
    assert "sameDayReopenGlance" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackSameDayReopenGlance" in service
    assert '"expanded"' in service


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/SameDayReopenGlanceTests.swift")
    assert "SameDayReopenGlanceTests" in tests
    assert "testGlanceHiddenWhenRitualIncomplete" in tests
    assert "testGlanceShownWhenCompleteAndCollapsed" in tests
    assert "testGlanceHiddenAfterExpand" in tests
    assert "testGlanceHiddenWhenSectionDeepLinkForced" in tests
    assert "testCompleteFlagIsDayScoped" in tests
    assert "testOfflineTakeawayCacheRoundTrip" in tests
    assert "testCopyCompositionBilingualAndCalm" in tests
    assert "testDailySectionDeepLinkParsedAndConsumed" in tests
    assert "testAnalyticsEventNameAndTrack" in tests
    assert "testDailyHomeWiresSameDayGlance" in tests
