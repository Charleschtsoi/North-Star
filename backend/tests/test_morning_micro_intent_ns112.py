"""NS-112 acceptance smoke — morning 「今日可做」 micro-intent before 「今日已讀」.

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


# --- AC: at most one 「今日可做」 before / adjacent to 「今日已讀」 ---


def test_micro_intent_model_and_view():
    model = _read("ios/NorthStar/Models/MorningMicroIntent.swift")
    assert "enum MorningMicroIntentStore" in model
    assert "enum MorningMicroIntentPicker" in model
    assert "今日可做" in model
    assert "今天可選：" in model
    assert "略過" in model
    assert 'shownAnalyticsName = "morning_micro_intent_shown"' in model
    assert 'chosenAnalyticsName = "morning_micro_intent_chosen"' in model
    assert 'skippedAnalyticsName = "morning_micro_intent_skipped"' in model
    assert "DailyAgencyOptionMapper" in model
    assert "func shouldPresent(" in model
    assert "func markChosen(" in model
    assert "func markSkipped(" in model
    assert "func glanceLine(" in model

    view = _read("ios/NorthStar/Views/MorningMicroIntentView.swift")
    assert "struct MorningMicroIntentView" in view
    assert "morningMicroIntent.choose" in view
    assert "morningMicroIntent.skip" in view
    assert "MorningMicroIntentCopy" in view


def test_morning_lead_hosts_intent_before_done():
    lead = _read("ios/NorthStar/Views/MorningLeadView.swift")
    assert "MorningMicroIntentView" in lead
    assert "showsMicroIntent" in lead
    # Micro-intent appears before markDoneButton in body order.
    assert lead.index("MorningMicroIntentView") < lead.index("markDoneButton")


def test_daily_home_wires_picker_and_skip_on_done():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningMicroIntentPicker.resolve" in daily
    assert "MorningMicroIntentStore.shouldPresent" in daily
    assert "handleMicroIntentShown" in daily
    assert "handleMicroIntentChoose" in daily
    assert "handleMicroIntentSkip" in daily
    assert 'via: "mark_done"' in daily
    assert 'via: "skip_cta"' in daily
    assert "microIntentOutcome" in daily


# --- AC: same-day glance may show chosen line; no re-ask ---


def test_same_day_glance_optional_chosen_line():
    glance = _read("ios/NorthStar/Views/SameDayReopenGlanceView.swift")
    assert "chosenMicroIntentLine" in glance
    assert "sameDayGlance.microIntent" in glance

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningMicroIntentStore.glanceLine" in daily
    assert "chosenMicroIntentLine:" in daily


# --- AC: agency framing; no fear / habit tracker chrome ---


def test_banned_guilt_and_upsell_copy():
    model = _read("ios/NorthStar/Models/MorningMicroIntent.swift")
    assert "bannedFragments" in model
    for banned in ("必須", "大凶", "streak", "你做了嗎", "買開運"):
        assert banned in model

    view = _code_lines(_read("ios/NorthStar/Views/MorningMicroIntentView.swift"))
    assert "streak" not in view.lower()
    assert "SoftPaywall" not in view
    assert "XP" not in view


# --- AC: analytics outside coreFunnel ---


def test_analytics_events_wired():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'morningMicroIntentShown = "morning_micro_intent_shown"' in events
    assert 'morningMicroIntentChosen = "morning_micro_intent_chosen"' in events
    assert 'morningMicroIntentSkipped = "morning_micro_intent_skipped"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackMorningMicroIntentShown(" in service
    assert "func trackMorningMicroIntentChosen(" in service
    assert "func trackMorningMicroIntentSkipped(" in service

    tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "morningMicroIntentShown" in tests
    assert "morning_micro_intent_shown" in tests

    xctest = _read("ios/NorthStarTests/MorningMicroIntentTests.swift")
    assert "MorningMicroIntentTests" in xctest
    assert "testPickerTakesFirstChooseItemOnly" in xctest
    assert "testSkipIsFirstClassAndHidesControl" in xctest
    assert "testRitualCompleteHidesMicroIntentAndGlanceShowsChosenLine" in xctest
    assert "testAnalyticsHelpersFireOnce" in xctest
