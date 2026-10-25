"""NS-89 acceptance smoke — Daily 宜忌 as 「可選 / 緩一緩」 agency options.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: rename/present as 「今日可選」+「今日緩一緩」; no 大吉/大凶 ---


def test_agency_column_titles():
    model = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert 'chooseColumnTitleZh = "今日可選"' in model
    assert 'easeColumnTitleZh = "今日緩一緩"' in model
    assert "大吉" in model  # banned list
    assert "大凶" in model
    assert 'return "大吉"' not in model
    assert 'return "大凶"' not in model

    view = _read("ios/NorthStar/Views/DailyAgencyOptionsView.swift")
    assert "今日可選" in view
    assert "今日緩一緩" in view
    assert 'Text("宜")' not in view
    assert 'Text("忌")' not in view
    assert "northStarCinnabar" not in view  # no doom red for 緩一緩


def test_daily_home_wires_agency_view():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "DailyAgencyOptionsView" in daily
    assert "DailyAgencyOptionMapper.items" in daily
    # Legacy doom labels removed from Daily surface.
    assert 'Text("宜")' not in daily
    assert 'Text("忌")' not in daily


# --- AC: hard cap max 2; empty column allowed ---


def test_hard_cap_max_two_per_column():
    model = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert "maxItemsPerColumn = 2" in model
    assert "prefix(DailyAgencyOptionCopyBank.maxItemsPerColumn)" in model
    assert "empty column" in model.lower() or "Empty is fine" in model or "今天先空著" in model


# --- AC: optional tap → why-line 日主 × 流日 ---


def test_why_line_reuses_ns73_fields():
    model = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert "whyContextPrefix" in model or "DailyWeatherScoreMapper.whyContextPrefix" in model
    assert "whyLine" in model
    assert "流日" in model

    view = _read("ios/NorthStar/Views/DailyAgencyOptionsView.swift")
    assert "whySheet" in view
    assert "whyLine" in view
    assert "chevron.down" in view  # optional disclosure affordance


# --- AC: ban list medical / finance / ultimatum / FOMO / death ---


def test_copy_ban_list():
    model = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert "bannedFragments" in model
    for fragment in (
        "大吉",
        "大凶",
        "保證獲利",
        "治病",
        "會死",
        "再不看會",
        "分手最後通牒",
        "買開運",
    ):
        assert fragment in model
    assert "func containsBannedFragment" in model
    assert "func sanitize" in model


# --- AC: no failed UI for 緩一緩; 今日已讀 independent ---


def test_no_failed_ui_and_complete_independent():
    view = _read("ios/NorthStar/Views/DailyAgencyOptionsView.swift")
    assert "Toggle(" not in view
    assert "Checkbox" not in view
    assert "失敗" not in view
    assert "打勾" not in view

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "morningRitualCompleteSection" in daily
    assert "DailyAgencyOptionsView" in daily
    # Agency function must not mark ritual complete.
    yi_start = daily.index("private func yiJi")
    yi_end = daily.index("private func shareSection", yi_start)
    yi_body = daily[yi_start:yi_end]
    assert "MorningRitualStore" not in yi_body
    assert "DailyCheckInStore" not in yi_body


# --- AC: free tier both columns; no paywall on 忌/緩一緩 ---


def test_free_tier_both_columns_no_paywall():
    model = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert "isPremium" not in model
    # No entitlement gate on mapper (comment may mention paywall ban).
    assert "Entitlement" not in model
    view = _read("ios/NorthStar/Views/DailyAgencyOptionsView.swift")
    assert "isPremium" not in view
    assert "EntitlementStore" not in view
    assert "SoftPaywall" not in view
    # Both columns always rendered.
    assert "chooseItems" in view
    assert "easeItems" in view


# --- AC: unified agency list (not dual 宜忌 walls) ---


def test_unified_not_dual_walls():
    model = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert "unified" in model.lower() or "one merged" in model.lower() or "Unified" in model
    view = _read("ios/NorthStar/Views/DailyAgencyOptionsView.swift")
    assert "八字宜忌" not in view
    assert "紫微宜忌" not in view


# --- AC: analytics daily_agency_tap outside coreFunnel ---


def test_analytics_daily_agency_tap():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyAgencyTap = "daily_agency_tap"' in events
    core_start = events.index("static let coreFunnel")
    core_end = events.index("]", core_start)
    core_block = events[core_start:core_end]
    assert "dailyAgencyTap" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackDailyAgencyTap" in service

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "trackDailyAgencyTap" in daily


# --- Widget crumb uses agency framing ---


def test_widget_headline_agency_framing():
    publisher = _read("ios/NorthStar/Widgets/WidgetDailyPublisher.swift")
    assert "DailyAgencyOptionMapper.widgetHeadline" in publisher
    assert '"宜 ·' not in publisher

    model = _read("ios/NorthStar/Models/DailyAgencyOption.swift")
    assert "widgetHeadline" in model
    assert "今日可選" in model
