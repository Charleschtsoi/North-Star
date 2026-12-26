"""NS-151 acceptance smoke — onboarding 「為何要選曆法」 why-first + 閏月 honesty.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

import json
from pathlib import Path

from engine.bazi.chart import BirthInput, CalendarKind, Gender, cast_bazi_chart
from engine.calendar.lunar import leap_month, lunar_to_solar, solar_to_lunar


ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    """Drop comment-only lines so ban-list comments do not false-positive."""
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


def _birth_date_step_block() -> str:
    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    start = view.index("private var birthDateStep")
    # Next step after date helpers — genderStep is defined earlier; use lunar helpers end.
    end = view.index("private var birthTimeStep")
    return _code_lines(view[start:end])


# --- AC: Date step shows 西曆|農曆 before/with picker ---


def test_calendar_control_before_picker():
    block = _birth_date_step_block()
    assert "OnboardingCalendarWhy.titleZh" in block
    assert "OnboardingCalendarWhy.whyZh" in block
    assert 'Picker("曆法"' in block or "曆法" in block
    assert "BirthCalendarKind" in block
    assert "segmented" in block
    # Control appears before DatePicker / lunar pickers.
    picker_idx = block.index('Picker("曆法"') if 'Picker("曆法"' in block else block.index("曆法")
    solar_idx = block.index("DatePicker")
    assert picker_idx < solar_idx


# --- AC: Why-first microcopy; no fear ---


def test_why_first_copy_is_calm():
    model = _read("ios/NorthStar/Models/OnboardingCalendarWhy.swift")
    assert 'titleZh = "為何要選曆法"' in model
    assert 'whyZh = "依你戶籍／出生證明上的紀錄選"' in model
    assert "whyEn" in model
    assert "bannedFragments" in model
    for fragment in ("錯曆毀命運", "選錯曆法會毀", "錯盤", "大凶"):
        assert fragment in model
    code = _code_lines(model)
    assert "毀一生" in model  # listed as banned
    assert "ruins destiny" in code.lower() or "destroys destiny" in code.lower()


# --- AC: 農曆 marks 閏月; leap flag in payload ---


def test_leap_month_marked_and_payload_flag():
    table = _read("ios/NorthStar/Engine/Calendar/LunarCalendarTable.swift")
    assert "func leapMonth(year:" in table
    assert "func monthOptions(year:" in table
    assert "閏" in table
    assert "LunarMonthOption" in table

    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "LunarCalendarTable.monthOptions" in view
    assert "isLeapMonth" in view
    assert "trackOnboardingLeapMonthUsed" in view
    # Blind Toggle("閏月") must be gone from date step.
    block = _birth_date_step_block()
    assert 'Toggle(isOn: $isLeapMonth)' not in block

    profile = _read("ios/NorthStar/Models/LocalUserProfile.swift")
    assert "isLeapMonth" in profile
    dual = _read("ios/NorthStar/Models/DualChart.swift")
    assert "isLeap" in dual or "is_leap" in dual


# --- AC: Soft 立春 callout + optional expand; never blocks ---


def test_lichun_soft_callout_expandable():
    model = _read("ios/NorthStar/Models/OnboardingCalendarWhy.swift")
    assert "立春" in model
    assert 'expandZh = "了解更多"' in model
    assert "lichunNoteZh" in model
    assert "lichunMoreZh" in model

    block = _birth_date_step_block()
    assert "lichunSoftCallout" in block or "OnboardingCalendarWhy.lichunNoteZh" in block
    assert "trackOnboardingLichunNoteExpanded" in block
    assert "了解更多" in block or "expandZh" in block


# --- AC: Engine converts lunar(+leap) before pillars ---


def test_engine_converts_lunar_leap_before_pillars():
    assert leap_month(2020) == 4
    solar = lunar_to_solar(2020, 4, 1, is_leap=True)
    assert (solar.year, solar.month, solar.day) == (2020, 5, 23)
    lunar = solar_to_lunar(2020, 5, 23)
    assert (lunar.year, lunar.month, lunar.day, lunar.is_leap) == (2020, 4, 1, True)

    chart = cast_bazi_chart(
        BirthInput(
            calendar=CalendarKind.LUNAR,
            year=2020,
            month=4,
            day=1,
            hour=12,
            minute=0,
            gender=Gender.FEMALE,
            latitude=22.3,
            longitude=114.2,
            timezone_name="Asia/Hong_Kong",
            is_leap=True,
        )
    )
    assert chart.lunar_date.is_leap is True
    # Civil instant used for pillars — not raw 農曆 month-as-月柱.
    assert chart.solar_date.month == 5
    assert chart.solar_date.day == 23


def test_lichun_boundary_fixture_not_chunjie():
    """立春 soft-note QA: copy + leap table fixture (春節 ≠ 立春 framing)."""
    model = _read("ios/NorthStar/Models/OnboardingCalendarWhy.swift")
    assert "立春" in model
    assert "農曆新年" in model or "節氣" in model
    # Table JSON + Swift pack must include 2020 leap for picker honesty.
    table_json = json.loads(
        _read("ios/NorthStar/Resources/lunar_calendar_1900_2100.json")
    )
    idx = 2020 - table_json["start_year"]
    assert table_json["years"][idx][0] == 4  # leap month 4
    # 春節 2020 (正月初一) is not the leap-month civil date.
    chunjie = table_json["chunjie_solar"][idx]
    assert chunjie != [2020, 5, 23]


# --- AC: Switching remaps honestly (confirm) ---


def test_calendar_switch_remaps_with_confirm():
    view = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "handleCalendarKindChange" in view
    assert "applyPendingCalendarRemap" in view
    assert "showCalendarRemapConfirm" in view
    assert "solarToLunar" in view
    assert "lunarToSolar" in view
    assert "trackOnboardingCalendarSystemSelected" in view


# --- AC: No GPS / notification / account gate on date step ---


def test_date_step_no_gps_notification_account_gate():
    block = _birth_date_step_block()
    assert "requestAuthorization" not in block
    assert "UNUserNotificationCenter" not in block
    assert "SignInWithApple" not in block
    assert "AuthSoftAsk" not in block
    assert "fillCityFromGPS" not in block
    assert "CLLocation" not in block
    assert "SoftPaywall" not in block


# --- AC: Analytics events ---


def test_analytics_calendar_events():
    event = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'onboardingCalendarSystemSelected = "onboarding_calendar_system_selected"' in event
    assert 'onboardingLeapMonthUsed = "onboarding_leap_month_used"' in event
    assert 'onboardingLichunNoteExpanded = "onboarding_lichun_note_expanded"' in event
    assert '選擇曆法' in event
    assert '選用閏月' in event
    assert '展開立春說明' in event

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackOnboardingCalendarSystemSelected" in service
    assert "trackOnboardingLeapMonthUsed" in service
    assert "trackOnboardingLichunNoteExpanded" in service

    tests = _read("ios/NorthStarTests/AnalyticsTests.swift")
    assert "testOnboardingCalendarWhyAnalyticsHelpers" in tests


# --- AC: VoiceOver reads system + leap ---


def test_voiceover_reads_system_and_leap():
    model = _read("ios/NorthStar/Models/OnboardingCalendarWhy.swift")
    assert "accessibilitySummaryZh" in model
    assert "曆法農曆，閏月" in model
    block = _birth_date_step_block()
    assert "accessibilitySummaryZh" in block
    assert "accessibilityLabel" in block
