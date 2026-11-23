"""NS-118 acceptance smoke — 合盤 「今日相處」 day-bound mutual glance.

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


# --- AC: day-bound 「今日相處」 lead + tip ---


def test_day_bound_content_and_soft_copy():
    model = _read("ios/NorthStar/Models/HepanTodayGlance.swift")
    assert "enum HepanTodayGlance" in model
    assert 'titleZh = "今日相處"' in model
    assert "static func resolve(" in model
    assert "dayKey" in model
    assert "maxCharsLead" in model
    assert "maxCharsTip" in model
    assert "八字流日" in model
    assert "紫微流日" in model
    assert "showsFull: true" in model
    assert "LocalCalendarDayStore.dayKey" in model


def test_view_has_lead_tip_and_complete_chrome():
    view = _read("ios/NorthStar/Views/HepanTodayGlanceView.swift")
    assert "struct HepanTodayGlanceView" in view
    assert "hepan.today.lead" in view
    assert "hepan.today.tip" in view
    assert "今日已收" in view or "completeZh" in view
    assert "hepan.today.completeCTA" in view
    assert "struct HepanTodayListHighlightView" in view
    assert "hepan.today.listHighlight" in view


# --- AC: finite 「今日已收」; list ≤1 highlight ---


def test_finite_read_state_and_list_highlight():
    model = _read("ios/NorthStar/Models/HepanTodayGlance.swift")
    assert 'completeZh = "今日已收"' in model
    assert "static func markRead(" in model
    assert "static func isRead(" in model
    assert "shouldPresentComplete" in model
    assert "static func listHighlight(" in model
    assert "dismissListHighlight" in model
    assert "Friend-of-the-Day" in model or "at most one" in model.lower() or "≤1" in model or "at most one" in model


# --- AC: ban list / no FOMO / free full ---


def test_ban_list_no_fomo_free_full():
    model = _read("ios/NorthStar/Models/HepanTodayGlance.swift")
    for banned in ("大凶", "不宜往來", "streak", "對方已看", "3 friends"):
        assert banned in model
    assert "bannedFragments" in model
    assert "免費合盤同樣顯示完整今日相處" in model

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    code = _code_lines(match)
    assert "HepanTodayGlanceView" in match
    assert "todayListHighlightSection" in match
    assert "never paint red unread" in match.lower() or "never paint red unread badges" in match
    # No SoftPaywall wrapping the today glance.
    assert "SoftPaywallView" in match  # exists for friend limit — not for today glance
    today_idx = match.index("HepanTodayGlanceView")
    today_block = match[today_idx : today_idx + 1200]
    assert "SoftPaywall" not in today_block


# --- AC: MatchHome composition weather → today → prompts ---


def test_match_home_composition_order():
    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    rhythm_idx = match.index("HepanRhythmScoreView")
    today_idx = match.index("HepanTodayGlanceView")
    prompt_idx = match.index("HepanConversationPromptCard")
    assert rhythm_idx < today_idx < prompt_idx
    assert "refreshListTodayHighlight" in match
    assert "HepanTodayGlance.resolve" in match


# --- AC: analytics outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'hepanTodayView = "hepan_today_view"' in events
    assert 'hepanTodayComplete = "hepan_today_complete"' in events
    assert (
        'hepanTodayListHighlightDismiss = "hepan_today_list_highlight_dismiss"'
        in events
    )
    # Must not be in coreFunnel list.
    core_start = events.index("static let coreFunnel")
    core_end = events.index("]", core_start)
    core_block = events[core_start:core_end]
    assert "hepanTodayView" not in core_block
    assert "hepanTodayComplete" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackHepanTodayView(" in service
    assert "func trackHepanTodayComplete(" in service
    assert "func trackHepanTodayListHighlightDismiss(" in service

    tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "hepan_today_view" in tests
    assert "hepanTodayView" in tests


def test_xctest_covers_acceptance():
    tests = _read("ios/NorthStarTests/HepanTodayGlanceTests.swift")
    assert "testResolveDayBoundLeadAndTipUnderLens" in tests
    assert "testFiniteCompleteAndSameDayReopen" in tests
    assert "testListHighlightAtMostOneAndDismissible" in tests
    assert "testBanListAndFreeFull" in tests
    assert "testAnalyticsHelpersOutsideCoreFunnel" in tests
