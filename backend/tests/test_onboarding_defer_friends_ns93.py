"""NS-93 acceptance smoke — defer friends & strip mid-flow OS permission.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: No requestAuthorization during onboarding (incl. post-reveal) ---


def test_onboarding_never_calls_request_authorization():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    climax = _read("ios/NorthStar/Views/OnboardingClimaxView.swift")
    teaser = _read("ios/NorthStar/Views/OnboardingFriendsTeaserSheet.swift")

    for source in (climax, teaser):
        assert "requestAuthorization" not in source
        assert "UNUserNotificationCenter" not in source

    finish = onboarding.split("func finishOnboarding")[1].split(
        "private func makeDraftProfile"
    )[0]
    assert "DailyReminderScheduler.requestAuthorization" not in finish
    assert ".requestAuthorization" not in finish
    assert "requestAuthorization" not in finish
    assert "UNUserNotificationCenter" not in finish
    assert "markInterestedInReminders" in finish
    assert "trackOnboardingOsPermissionBlocked" in finish
    # Full onboarding file must not invoke the OS auth API either.
    assert "DailyReminderScheduler.requestAuthorization" not in onboarding
    assert ".requestAuthorization(" not in onboarding


def test_remind_me_tomorrow_is_in_app_interest_only():
    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "明天提醒我" in onboarding
    assert "不會跳出系統通知對話框" in onboarding
    assert "enableReminders" in onboarding
    assert "markInterestedInReminders" in onboarding
    assert "onboarding.remindersInterest" in onboarding


# --- AC: NS-34 mid-onboarding OS ask timing superseded → NS-86 ---


def test_ns34_timing_superseded_documented():
    doc = _read("docs/onboarding/ns93-permission-deferral.md")
    assert "NS-34" in doc
    assert "superseded" in doc.lower() or "obsolete" in doc.lower()
    assert "NS-86" in doc
    assert "notDetermined" in doc
    assert "requestAuthorization" in doc

    ns34 = _read("backend/tests/test_push_ns34.py")
    assert "NS-86" in ns34 or "NS-93" in ns34
    assert "markInterestedInReminders" in ns34


# --- AC: Optional friends teaser; invitational copy; no contacts auto-ask ---


def test_friends_teaser_optional_and_invitational():
    model = _read("ios/NorthStar/Models/OnboardingFriendsTeaser.swift")
    assert "struct OnboardingFriendsTeaserContent" in model
    assert "有空再邀請" in model
    assert "朋友都在等你" in model  # listed in bannedFragments
    assert "bannedFragments" in model
    assert "enum OnboardingFriendsOutcome" in model

    sheet = _read("ios/NorthStar/Views/OnboardingFriendsTeaserSheet.swift")
    assert "struct OnboardingFriendsTeaserSheet" in sheet
    assert "onboarding.friends.skip" in sheet
    assert "onboarding.friends.start" in sheet
    assert "CNContact" not in sheet
    assert "Contacts" not in sheet
    assert "requestAccess" not in sheet

    onboarding = _read("ios/NorthStar/Views/OnboardingView.swift")
    assert "showFriendsTeaser" in onboarding
    assert "OnboardingFriendsTeaserSheet" in onboarding
    assert "import Contacts" not in onboarding
    assert "CNContactStore" not in onboarding
    assert "requestAccess" not in onboarding
    # Primary climax path skips friends without opening the sheet first.
    primary_block = onboarding.split("onPrimaryDaily:")[1].split("onSecondarySkip:")[0]
    assert "friendsOutcome: .skipped" in primary_block
    assert "showFriendsTeaser = true" not in primary_block
    secondary_block = onboarding.split("onSecondarySkip:")[1].split(
        ".frame(maxWidth: .infinity, maxHeight: .infinity)"
    )[0]
    assert "showFriendsTeaser = true" in secondary_block


def test_friends_teaser_bans_fomo_copy():
    model = _read("ios/NorthStar/Models/OnboardingFriendsTeaser.swift")
    for fragment in (
        "朋友都在等你",
        "錯過好友",
        "大家在等",
        "自動同步通訊錄",
    ):
        assert fragment in model


# --- AC: Analytics outside coreFunnel ---


def test_ns93_analytics_events():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case onboardingFriendsSkipped = "onboarding_friends_skipped"' in events
    assert 'case onboardingFriendsStarted = "onboarding_friends_started"' in events
    assert (
        'case onboardingOsPermissionBlocked = "onboarding_os_permission_blocked"'
        in events
    )
    core_block = events.split("static let coreFunnel")[1].split("]")[0]
    assert "onboardingFriendsSkipped" not in core_block
    assert "onboardingFriendsStarted" not in core_block
    assert "onboardingOsPermissionBlocked" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackOnboardingFriendsSkipped" in service
    assert "func trackOnboardingFriendsStarted" in service
    assert "func trackOnboardingOsPermissionBlocked" in service


# --- AC: QA checklist proves cold install → notDetermined ---


def test_qa_checklist_documents_not_determined():
    doc = _read("docs/onboarding/ns93-permission-deferral.md")
    assert "cold install" in doc.lower() or "Cold install" in doc
    assert "notDetermined" in doc
    assert "onboarding_os_permission_blocked" in doc
    assert "UNAuthorizationStatus" in doc or "authorization" in doc.lower()


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/OnboardingFriendsDeferTests.swift")
    assert "OnboardingFriendsDeferTests" in tests
    assert "testOnboardingNeverCallsRequestAuthorization" in tests
    assert "testFriendsTeaserCopyIsInvitational" in tests
    assert "testAnalyticsOutsideCoreFunnel" in tests
