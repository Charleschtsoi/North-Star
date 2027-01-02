"""NS-158 acceptance smoke — soft 「今日落實」 day-carry of one 「可選」.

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


# --- AC: 「落實」 on 可選; 緩一緩 never selectable ---


def test_carry_chip_on_choose_not_ease():
    model = _read("ios/NorthStar/Models/DailyCarry.swift")
    assert 'itemIdKey = "northstar.dailyCarry.yiItemId"' in model
    assert 'dayKeyKey = "northstar.dailyCarry.dayKey"' in model
    assert "func isSelectableCarryItemId" in model
    assert 'hasPrefix("ease-")' in model or 'hasPrefix("ease")' in model
    assert "func set(" in model
    assert "func clear(" in model
    assert "func purgeIfRolledOver" in model
    assert 'applyZh = "落實"' in model
    assert 'appliedZh = "今日落實"' in model
    assert 'clearZh = "先不帶"' in model
    assert 'inviteZh = "今天可以試試"' in model

    agency = _read("ios/NorthStar/Views/DailyAgencyOptionsView.swift")
    assert "DailyCarryChip" in agency
    assert "allowsCarry: true" in agency
    assert "allowsCarry: false" in agency
    assert "carriedItemId" in agency
    assert "onCarry" in agency
    assert "onClearCarry" in agency


# --- AC: cap = 1; day-key rollover; glance once ---


def test_store_cap_rollover_glance():
    model = _read("ios/NorthStar/Models/DailyCarry.swift")
    assert "func shouldShowGlance" in model
    assert "func markGlanceShown" in model
    assert "glanceShownDayKey" in model
    assert "MorningRitualStore.dayKey" in model


# --- AC: invitation copy; ban 記得完成 / 錯過宜事 / 打卡 ---


def test_invitation_copy_bans_obligation():
    model = _read("ios/NorthStar/Models/DailyCarry.swift")
    assert "bannedCopyFragments" in model
    for fragment in ("記得完成", "錯過宜事", "打卡", "streak", "XP"):
        assert fragment in model

    copy_block = model.split("enum Copy")[1].split("MARK: - Analytics")[0]
    for fragment in ("記得完成", "錯過宜事", "打卡", "streak", "XP"):
        assert fragment not in copy_block

    daily_code = _code_lines(_read("ios/NorthStar/Views/DailyHomeView.swift"))
    assert "記得完成" not in daily_code
    assert "錯過宜事" not in daily_code
    assert "打卡" not in daily_code


# --- AC: same-day glance + mid-day crumb; clear 「先不帶」 ---


def test_glance_and_midday_wiring():
    glance = _read("ios/NorthStar/Views/SameDayReopenGlanceView.swift")
    assert "carriedPhrase" in glance
    assert "sameDayGlance.dailyCarry" in glance
    assert "DailyCarryCrumb" in glance
    assert "onClearCarry" in glance

    control = _read("ios/NorthStar/Views/DailyCarryControl.swift")
    assert "struct DailyCarryChip" in control
    assert "struct DailyCarryCrumb" in control
    assert "dailyCarry.apply" in control
    assert "dailyCarry.clear" in control
    assert "SoftPaywall" not in control
    assert "isPremium" not in control

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "refreshDailyCarry" in daily
    assert "handleDailyCarrySet" in daily
    assert "handleDailyCarryClear" in daily
    assert "handleDailyCarryGlanceShown" in daily
    assert "dailyCarry.surface.midDay" in daily
    assert "DailyCarryCrumb" in daily


# --- AC: free tier; hard-day still allows gentle 可選 carry ---


def test_free_tier_and_hard_day_path():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    set_region = daily.split("handleDailyCarrySet")[1].split("handleDailyCarryClear")[0]
    assert "isPremium" not in set_region
    assert "SoftPaywall" not in set_region

    # Hard-day optional move can set carry; yiJi still present for 落實 chips.
    assert "onOptionalMoveTapped" in daily
    hard_region = daily.split("onOptionalMoveTapped:")[1].split("hardDay.surface.daily")[0]
    assert "handleDailyCarrySet" in hard_region
    assert "yiJi(guidance)" in daily


# --- AC: analytics daily_carry_* outside coreFunnel; no completion streak ---


def test_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case dailyCarrySet = "daily_carry_set"' in events
    assert 'case dailyCarryCleared = "daily_carry_cleared"' in events
    assert 'case dailyCarryGlanceShown = "daily_carry_glance_shown"' in events
    assert 'case .dailyCarrySet: return "設定今日落實"' in events
    assert 'case .dailyCarryCleared: return "清除今日落實"' in events
    assert 'case .dailyCarryGlanceShown: return "顯示今日落實一瞥"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackDailyCarrySet" in service
    assert "func trackDailyCarryCleared" in service
    assert "func trackDailyCarryGlanceShown" in service

    model = _read("ios/NorthStar/Models/DailyCarry.swift")
    assert '"item_id"' in model
    assert "completion_rate" not in model
    assert "completion rate" in model  # ban list only

    core = events.split("static let coreFunnel")[1].split("var titleZh")[0]
    assert "dailyCarrySet" not in core
    assert "daily_carry_set" not in core
