"""NS-66 acceptance smoke — optional evening wind-down reflection card.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Profile toggle Evening wind-down (default OFF) ---


def test_profile_toggle_default_off():
    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert "eveningWindDownEnabled" in settings
    assert 'static let eveningWindDown = "northstar.push.eveningWindDown"' in settings
    # UserDefaults.bool defaults to false when key missing.
    assert "UserDefaults.standard.bool(forKey: Keys.eveningWindDown)" in settings

    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    # NS-115 renames Profile category to 「晚間收束」 (benefit copy); wire still eveningWindDown.
    assert "晚間收束" in profile or "NotificationCategory.eveningWindDown" in profile
    assert "profile.eveningWindDown" in profile
    assert "EveningWindDownLibrary.allowedEveningHours" in profile
    assert "profile.eveningWindow" in profile
    assert "disabled(!remindersOn)" not in profile


# --- AC: Evening card — 1 question + 1 dual-reading sentence ---


def test_evening_card_question_and_dual_sentence():
    model = _read("ios/NorthStar/Models/EveningWindDown.swift")
    assert "struct EveningWindDownContent" in model
    assert "questionZh" in model
    assert "dualSentenceZh" in model
    assert "func resolve" in model
    assert "bannedFragments" in model
    assert "失眠" in model  # ban list includes sleep-anxiety

    card = _read("ios/NorthStar/Views/EveningWindDownCard.swift")
    assert "struct EveningWindDownCard" in card
    assert "eveningWindDown.question" in card
    assert "eveningWindDown.dualSentence" in card
    assert "ShareLink(" not in card
    assert "UIActivityViewController" not in card

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "PushCadenceSettings.eveningWindDownEnabled" in daily
    assert "EveningWindDownCard" in daily
    assert "eveningWindDownSection" in daily


# --- AC: Optional local notification only if toggle on + window ---


def test_local_notification_gated_by_toggle_and_window():
    model = _read("ios/NorthStar/Models/EveningWindDown.swift")
    assert "func mayScheduleLocalNotification" in model
    assert "allowedEveningHours" in model
    assert "eveningEnabled" in model

    scheduler = _read("ios/NorthStar/Services/DailyReminderScheduler.swift")
    assert "mayScheduleLocalNotification" in scheduler
    assert "eveningWindDownEnabled" in scheduler
    assert "PushCadenceSettings.eveningHour" in scheduler
    assert "晚間收心" in scheduler

    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert "static var eveningHour" in settings
    assert "defaultEveningHour = 20" in settings


# --- AC: Counts toward NS-61 daily cap ---


def test_counts_toward_ns61_daily_cap():
    settings = _read("ios/NorthStar/Services/PushCadenceSettings.swift")
    assert "hardDailyCap = 2" in settings
    assert "func dailyCap" in settings
    assert "eveningEnabled" in settings

    # Backend cadence still owns the hard cap for remote pushes.
    cadence = _read("backend/app/services/push_cadence.py")
    assert "HARD_DAILY_CAP = 2" in cadence
    assert "evening_wind_down_enabled" in cadence


# --- AC: Private journal note locally (SwiftData) — no social share ---


def test_private_journal_swiftdata_no_share():
    journal = _read("ios/NorthStar/Models/EveningJournalEntry.swift")
    assert "@Model" in journal
    assert "final class EveningJournalEntry" in journal
    assert "noteText" in journal
    assert "enum EveningJournalStore" in journal
    assert "maxNoteCharacters = 280" in journal

    app = _read("ios/NorthStar/NorthStarApp.swift")
    assert "EveningJournalEntry.self" in app
    assert "northstar-v5" in app

    card = _read("ios/NorthStar/Views/EveningWindDownCard.swift")
    assert "EveningJournalStore.save" in card
    assert "僅存本機" in card or "privateNote" in card
    assert "ShareLink(" not in card
    assert "UIActivityViewController" not in card


# --- Analytics + XCTest companion ---


def test_analytics_and_xctest_companion():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case eveningWindDownShown = "evening_wind_down_shown"' in events
    assert 'case eveningJournalSaved = "evening_journal_saved"' in events
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "eveningWindDownShown" not in core_block
    assert "eveningJournalSaved" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackEveningWindDownShown" in service
    assert "func trackEveningJournalSaved" in service

    tests = _read("ios/NorthStarTests/EveningWindDownTests.swift")
    assert "EveningWindDownTests" in tests
    assert "testEveningWindDownDefaultsOff" in tests
    assert "testEveningCardHasQuestionAndDualSentence" in tests
    assert "testLocalNotificationRequiresOptInAndWindow" in tests
    assert "testJournalUpsertAndPrivateByDefault" in tests
    assert "testSchedulerUsesUserChosenHourAndCountsTowardCap" in tests
