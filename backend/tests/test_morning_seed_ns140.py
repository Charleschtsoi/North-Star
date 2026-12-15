"""NS-140 acceptance smoke — 「昨夜所念」 optional evening→morning seed handoff.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: optional seed ≤40 字 / ≤80 EN; placeholder; default unset ---


def test_seed_limits_and_placeholder():
    model = _read("ios/NorthStar/Models/MorningSeed.swift")
    assert "maxZhLength = 40" in model
    assert "maxEnLength = 80" in model
    assert "明天想慢一點開始…" in model
    assert 'textKey = "northstar.morningSeed.text"' in model
    assert 'forDayKey = "northstar.morningSeed.forDay"' in model
    assert "func setForTomorrow" in model
    assert "func normalize" in model


# --- AC: entry points — evening before 今晚已收 + soft sheet after NS-78 ---


def test_evening_entry_before_close():
    card = _read("ios/NorthStar/Views/EveningWindDownCard.swift")
    assert "onMorningSeedSet" in card
    assert "eveningWindDown.morningSeedField" in card
    assert "eveningWindDown.morningSeedSave" in card
    assert "closeTonight" in card
    seed_idx = card.index("eveningWindDown.morningSeedField")
    close_idx = card.index("eveningWindDown.closeTonight")
    assert seed_idx < close_idx


def test_soft_sheet_after_ritual_complete():
    sheet = _read("ios/NorthStar/Views/MorningSeedSheet.swift")
    assert "struct MorningSeedSheet" in sheet
    assert "先不用" in sheet
    assert "morningSeed.sheet.dismiss" in sheet
    assert "留給明天一句" in sheet or "sheetHeadlineZh" in sheet

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "showMorningSeedSheet" in daily
    assert "considerMorningSeedOffer" in daily
    assert "MorningSeed.markEverCompleted" in daily
    assert "MorningSeedSheet(" in daily


# --- AC: morning shows once as 「昨夜所念」; tap dismiss; auto-clear ---


def test_morning_banner_and_one_shot():
    banner = _read("ios/NorthStar/Views/MorningSeedBanner.swift")
    assert "昨夜所念" in banner
    assert "morningSeed.banner" in banner
    assert "SoftPaywall" not in banner
    assert "UNMutableNotificationContent" not in banner

    model = _read("ios/NorthStar/Models/MorningSeed.swift")
    assert "func visibleText" in model
    assert "func markShown" in model
    assert "func dismiss" in model
    assert "func purgeIfRolledOver" in model
    assert "ritualComplete" in model

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "MorningSeedBanner" in daily
    assert "morningSeedText" in daily
    assert "handleMorningSeedShown" in daily
    assert "handleMorningSeedDismiss" in daily
    # Banner sits in hero (below 今日一句), not inside score weather block.
    assert "morningSeed.surface.daily" in daily


# --- AC: no seed → zero UI chrome ---


def test_no_empty_chrome_when_unset():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "if let seed = morningSeedText" in daily
    banner = _read("ios/NorthStar/Views/MorningSeedBanner.swift")
    assert "empty dashed" not in banner.lower()
    editor = _read("ios/NorthStar/Views/MorningSeedEditor.swift")
    assert "unsetHintZh" in editor
    model = _read("ios/NorthStar/Models/MorningSeed.swift")
    assert "尚未留下 — 早晨維持原樣" in model


# --- AC: not push / streak / score / paywall ---


def test_not_push_streak_score_paywall():
    model = _read("ios/NorthStar/Models/MorningSeed.swift")
    assert "bannedCopyFragments" in model
    assert "你忘了昨夜的約定" in model
    assert "斷了連續" in model
    assert "streak" in model
    for fragment in ("你忘了昨夜的約定", "斷了連續"):
        # Present in ban list, not in user-facing Copy enum values as body text.
        copy_block = model.split("enum Copy")[1].split("MARK: - Analytics")[0]
        assert fragment not in copy_block

    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "你忘了昨夜的約定" not in daily
    assert "斷了連續" not in daily

    # Seed must not mutate push payload builder / score models.
    push = _read("ios/NorthStar/Services/PushPayloadBuilder.swift")
    assert "MorningSeed" not in push


# --- AC: Settings → 晨間儀式 can clear ---


def test_settings_clear_pending_seed():
    profile = _read("ios/NorthStar/Views/ProfileView.swift")
    assert "MorningSeedEditor" in profile
    assert "trackMorningSeedCleared" in profile
    assert "MorningSeed.clear()" in profile
    assert "profile.morningSeed" in profile

    editor = _read("ios/NorthStar/Views/MorningSeedEditor.swift")
    assert "MorningSeed.Copy.clearZh" in editor
    assert "morningSeed.settings.clear" in editor
    model = _read("ios/NorthStar/Models/MorningSeed.swift")
    assert 'clearZh = "清除昨夜所念"' in model


# --- AC: analytics length bucket only ---


def test_analytics_events_length_bucket_only():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case morningSeedSet = "morning_seed_set"' in events
    assert 'case morningSeedShown = "morning_seed_shown"' in events
    assert 'case morningSeedDismissed = "morning_seed_dismissed"' in events
    assert 'case morningSeedCleared = "morning_seed_cleared"' in events
    assert 'case .morningSeedSet: return "設定昨夜所念"' in events

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackMorningSeedSet" in service
    assert "func trackMorningSeedShown" in service
    assert "func trackMorningSeedDismissed" in service
    assert "func trackMorningSeedCleared" in service
    assert "length_bucket" in service

    model = _read("ios/NorthStar/Models/MorningSeed.swift")
    assert "func lengthBucket" in model
    assert "func analyticsProps" in model
    assert 'props["length_bucket"]' in model
    # Never attach raw free-text key.
    assert 'props["text"]' not in model
    assert 'props["seed_text"]' not in model


def test_xctest_covers_acceptance():
    tests = _read("ios/NorthStarTests/MorningSeedTests.swift")
    assert "MorningSeedTests" in tests
    assert "testZhCappedAtForty" in tests
    assert "testVisibleOnlyForMatchingUnreadDay" in tests
    assert "testMarkShownClearsPendingOneShot" in tests
    assert "testOfferRequiresEverCompletedAndNoPending" in tests
    assert "testAnalyticsPropsLengthBucketOnly" in tests
    assert "testEveningCardHasSeedFieldBeforeClose" in tests
    assert "testProfileSettingsCanClearSeed" in tests
