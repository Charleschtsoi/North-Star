"""NS-96 acceptance smoke — soft widget-install education after first Daily value.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: once after Daily value; never cold-launch before; Pause / active widget skip ---


def test_education_policy_gates():
    model = _read("ios/NorthStar/Models/WidgetInstallEducation.swift")
    assert "enum WidgetInstallEducation" in model
    assert "func shouldShow(" in model
    assert "dailyValueDone" in model
    assert "isPaused" in model
    assert "hasActiveWidget" in model
    assert "isCompleted" in model
    assert "completedKey" in model
    assert "fetchHasActiveWidget" in model
    assert "getCurrentConfigurations" in model
    assert "DailyGuidanceWidgetKind" in model
    assert "GuidancePauseSettings.isPaused" in model


def test_daily_home_wires_after_ritual_not_cold_before_value():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "WidgetInstallEducationSheet" in daily
    assert "considerWidgetInstallEducation" in daily
    assert "handleWidgetEduDone" in daily
    assert "handleWidgetEduLater" in daily
    assert 'trigger: "ritual_complete"' in daily
    assert "MorningRitualStore.isComplete()" in daily
    assert "GuidancePauseSettings.isPaused" in daily
    assert "fetchHasActiveWidget" in daily
    # Soft-ask may block; retry after dismiss.
    assert 'trigger: "after_soft_ask"' in daily


# --- AC: sheet composition — identity + headline + ≤2 steps + CTAs ---


def test_sheet_composition_and_steps():
    sheet = _read("ios/NorthStar/Views/WidgetInstallEducationSheet.swift")
    assert "struct WidgetInstallEducationSheet" in sheet
    assert "widgetEdu.identity" in sheet
    assert "widgetEdu.headline" in sheet
    assert "widgetEdu.teaser" in sheet
    assert "widgetEdu.step1" in sheet
    assert "widgetEdu.step2" in sheet
    assert "widgetEdu.primaryCTA" in sheet
    assert "widgetEdu.secondaryCTA" in sheet
    assert "InkWashBackground" in sheet

    model = _read("ios/NorthStar/Models/WidgetInstallEducation.swift")
    assert "把今日指引放在桌面" in model
    assert "我知道了" in model
    assert "稍後" in model
    assert "Got it" in model
    assert "Later" in model
    # Lock + Home optional; does not require both.
    assert "鎖定畫面" in model or "Lock Screen" in model
    assert "主畫面" in model or "Home Screen" in model
    assert "擇一即可" in model or "either is enough" in model.lower()


# --- AC: teaser depth only; no Live Activities; no FOMO / streak ---


def test_teaser_promise_and_banned_copy():
    model = _read("ios/NorthStar/Models/WidgetInstallEducation.swift")
    assert "不是完整每日" in model
    assert "identity" in model.lower() or "身份" in model
    assert "bannedCopyFragments" in model
    for banned in ("錯過", "忘記", "斷簽", "streak", "Live Activity"):
        assert banned in model  # listed in ban bank
    sheet = _read("ios/NorthStar/Views/WidgetInstallEducationSheet.swift")
    # User-facing body only — avoid matching ethical ban lists in comments.
    body = "\n".join(
        line for line in sheet.splitlines() if not line.lstrip().startswith("//")
    )
    assert "Live Activity" not in body
    assert "Dynamic Island" not in body
    assert "Badge(" not in body
    assert "streak" not in body.lower()


# --- AC: analytics widget_edu_* outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case widgetEduShown = "widget_edu_shown"' in events
    assert 'case widgetEduDismiss = "widget_edu_dismiss"' in events
    assert 'case widgetEduDone = "widget_edu_done"' in events
    assert 'case widgetInstalled = "widget_installed"' in events
    # coreFunnel list must not include widget edu events.
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 400]
    assert "widgetEduShown" not in core_block
    assert "widgetEduDismiss" not in core_block
    assert "widgetEduDone" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackWidgetEduShown" in service
    assert "trackWidgetEduDismiss" in service
    assert "trackWidgetEduDone" in service
    assert "trackWidgetInstalled" in service


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/WidgetInstallEducationTests.swift")
    assert "WidgetInstallEducationTests" in tests
    assert "testBlockedBeforeDailyValue" in tests
    assert "testSkippedWhenPaused" in tests
    assert "testSkippedWhenActiveWidget" in tests
    assert "testOnceOnlyAfterCompleted" in tests
    assert "testCopyCompositionBilingualAndCalm" in tests
    assert "testAnalyticsEventNames" in tests
