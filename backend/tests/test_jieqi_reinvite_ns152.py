"""NS-152 acceptance smoke — Retention 「節氣新氣」 solar-term soft re-invite.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from app.services import jieqi_reinvite as jr
from engine.calendar.solar_terms import (
    BEIJING_TZ,
    current_solar_term,
    new_solar_term_since,
    term_id,
)

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Detect newSolarTermSinceLastOpen via NS-06 ---


def test_current_solar_term_and_crossing():
    before = datetime(2026, 2, 10, 12, 0, tzinfo=BEIJING_TZ)
    after = datetime(2026, 2, 25, 12, 0, tzinfo=BEIJING_TZ)
    early = current_solar_term(before)
    later = current_solar_term(after)
    assert early.name_zh
    assert later.name_zh
    assert term_id(early) != term_id(later)

    crossed = new_solar_term_since(before, after)
    assert crossed is not None
    assert term_id(crossed) == term_id(later)

    same = new_solar_term_since(after, after)
    assert same is None


def test_engine_exposes_helpers_in_solar_terms_module():
    src = _read("backend/engine/calendar/solar_terms.py")
    assert "def current_solar_term" in src
    assert "def new_solar_term_since" in src
    assert "def term_id" in src


# --- AC: Eligibility quiet ≥7 + term crossed; Pause excluded; cap ≤1 ---


def test_eligibility_quiet_and_term():
    last_open = datetime(2026, 2, 10, 12, 0, tzinfo=BEIJING_TZ)
    now = datetime(2026, 2, 25, 12, 0, tzinfo=BEIJING_TZ)
    decision = jr.evaluate(
        last_open_day_key="2026-02-10",
        today_key="2026-02-25",
        last_open_at=last_open,
        now=now,
        is_paused=False,
        already_invited_term_id=None,
        quiet_days_threshold=7,
    )
    assert decision.eligible is True
    assert decision.reason == "eligible"
    assert decision.quiet_days == 15
    assert decision.term is not None
    assert decision.term_key == term_id(decision.term)


def test_not_eligible_when_not_quiet():
    last_open = datetime(2026, 2, 20, 12, 0, tzinfo=BEIJING_TZ)
    now = datetime(2026, 2, 25, 12, 0, tzinfo=BEIJING_TZ)
    decision = jr.evaluate(
        last_open_day_key="2026-02-20",
        today_key="2026-02-25",
        last_open_at=last_open,
        now=now,
        quiet_days_threshold=7,
    )
    assert decision.eligible is False
    assert decision.reason == "not_quiet"


def test_pause_excluded():
    last_open = datetime(2026, 2, 10, 12, 0, tzinfo=BEIJING_TZ)
    now = datetime(2026, 2, 25, 12, 0, tzinfo=BEIJING_TZ)
    decision = jr.evaluate(
        last_open_day_key="2026-02-10",
        today_key="2026-02-25",
        last_open_at=last_open,
        now=now,
        is_paused=True,
    )
    assert decision.eligible is False
    assert decision.reason == "paused"


def test_cap_one_per_term():
    last_open = datetime(2026, 2, 10, 12, 0, tzinfo=BEIJING_TZ)
    now = datetime(2026, 2, 25, 12, 0, tzinfo=BEIJING_TZ)
    first = jr.evaluate(
        last_open_day_key="2026-02-10",
        today_key="2026-02-25",
        last_open_at=last_open,
        now=now,
    )
    assert first.eligible
    second = jr.evaluate(
        last_open_day_key="2026-02-10",
        today_key="2026-02-25",
        last_open_at=last_open,
        now=now,
        already_invited_term_id=first.term_key,
    )
    assert second.eligible is False
    assert second.reason == "already_invited"


def test_never_stack_morning_nudge():
    last_open = datetime(2026, 2, 10, 12, 0, tzinfo=BEIJING_TZ)
    now = datetime(2026, 2, 25, 12, 0, tzinfo=BEIJING_TZ)
    decision = jr.evaluate(
        last_open_day_key="2026-02-10",
        today_key="2026-02-25",
        last_open_at=last_open,
        now=now,
        morning_nudge_same_day=True,
    )
    assert decision.eligible is False
    assert decision.reason == "morning_nudge_stack"


# --- AC: Copy bans + 節氣 headline ---


def test_copy_and_bans():
    assert jr.headline_zh("立春") == "立春到了 · 今日新氣"
    assert "立春" in jr.calm_line_zh("立春")
    assert jr.TITLE_ZH == "節氣新氣"
    assert jr.CTA_ZH == "今日指引"
    assert jr.contains_banned("你已離開 10 天")
    assert jr.contains_banned("斷簽")
    assert jr.contains_banned("大凶")
    assert jr.contains_banned("訂閱才能")
    assert not jr.contains_banned(jr.headline_zh("雨水"))
    assert not jr.contains_banned(jr.calm_line_zh("雨水"))


def test_prefer_jieqi_over_gap_sheet():
    assert jr.prefer_jieqi_over_gap_sheet(jieqi_eligible=True, gap_band="midQuiet")
    assert jr.prefer_jieqi_over_gap_sheet(jieqi_eligible=True, gap_band="longGap")
    assert not jr.prefer_jieqi_over_gap_sheet(jieqi_eligible=False, gap_band="midQuiet")


# --- AC: Analytics event names ---


def test_analytics_event_names():
    assert jr.ELIGIBLE_ANALYTICS == "jieqi_reinvite_eligible"
    assert jr.SHOWN_ANALYTICS == "jieqi_reinvite_shown"
    assert jr.PUSH_SENT_ANALYTICS == "jieqi_reinvite_push_sent"
    assert jr.OPENED_ANALYTICS == "jieqi_reinvite_opened"
    assert jr.DISMISSED_ANALYTICS == "jieqi_reinvite_dismissed"

    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case jieqiReinviteEligible = "jieqi_reinvite_eligible"' in events
    assert 'case jieqiReinviteShown = "jieqi_reinvite_shown"' in events
    assert 'case jieqiReinvitePushSent = "jieqi_reinvite_push_sent"' in events
    assert 'case jieqiReinviteOpened = "jieqi_reinvite_opened"' in events
    assert 'case jieqiReinviteDismissed = "jieqi_reinvite_dismissed"' in events
    assert 'case .jieqiReinviteShown: return "顯示節氣新氣"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "jieqiReinviteShown" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackJieQiReinviteEligible" in service
    assert "func trackJieQiReinviteShown" in service
    assert "func trackJieQiReinvitePushSent" in service
    assert "func trackJieQiReinviteOpened" in service
    assert "func trackJieQiReinviteDismissed" in service


# --- AC: Swift wiring ---


def test_ios_model_and_sheet():
    model = _read("ios/NorthStar/Models/JieQiReinvite.swift")
    assert "struct JieQiReinviteContent" in model
    assert "enum JieQiReinvitePolicy" in model
    assert "quietDaysDefault = 7" in model
    assert "newSolarTermSinceLastOpen" in model
    assert "preferOverGapBand" in model
    assert "morningNudgeSameDay" in model
    assert "到了 · 今日新氣" in model
    assert "\\(term)到了" in model or "termNameZh" in model
    assert "bannedFragments" in model

    sheet = _read("ios/NorthStar/Views/JieQiReinviteSheet.swift")
    assert "struct JieQiReinviteSheet" in sheet
    assert "jieqiReinvite.primaryCTA" in sheet
    assert "jieqiReinvite.secondaryCTA" in sheet
    assert "NorthStarPrimaryButtonStyle()" in sheet
    assert "northStarCinnabar" not in sheet
    assert "SoftPaywall" not in sheet

    cal = _read("ios/NorthStar/Engine/BaZi/JieQiCalendar.swift")
    assert "currentSolarTerm" in cal
    assert "SolarTermBoundary" in cal
    assert "namesZh" in cal
    assert '"立春"' in cal


def test_root_and_scheduler_wiring():
    root = _read("ios/NorthStar/Views/RootView.swift")
    assert "JieQiReinviteSheet" in root
    assert "presentJieQiReinvite" in root
    assert "preferOverGapBand" in root
    assert "band != .pauseResume" in root
    assert "trackJieQiReinviteShown" in root
    assert "trackJieQiReinviteOpened" in root
    assert "trackJieQiReinviteDismissed" in root
    assert "SoftPaywall" not in root

    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "jieqiReinviteNotificationID" in scheduler
    assert "enqueueJieQiReinvite" in scheduler
    assert "jieqiPrefer" in scheduler
    assert 'slot: "jieqi_reinvite"' in scheduler or '"slot"] = "jieqi_reinvite"' in scheduler

    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert 'slot == "jieqi_reinvite"' in app
    assert "trackJieQiReinviteOpened" in app


def test_xctest_companion():
    tests = _read("ios/NorthStarTests/JieQiReinviteTests.swift")
    assert "JieQiReinviteTests" in tests
    assert "testDetectsNewSolarTermSinceLastOpen" in tests
    assert "testEligibilityQuietSevenAndTermCrossed" in tests
    assert "testPauseUsersExcluded" in tests
    assert "testCapOneInvitePerTerm" in tests
    assert "testNeverStackWithMorningNudge" in tests
    assert "testCopyNamesTermWithoutGuiltOrFear" in tests
    assert "testAnalyticsJieQiReinviteEvents" in tests
    assert "testRootViewWiresJieQiSheetPreferOverGap" in tests
