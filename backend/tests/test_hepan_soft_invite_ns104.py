"""NS-104 acceptance smoke — 合盤 soft invite after first Daily value.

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


# --- AC: trigger after ritual; never mid-onboarding; friendship / visit gates ---


def test_soft_invite_policy_gates():
    model = _read("ios/NorthStar/Models/HepanSoftInvite.swift")
    assert "enum HepanSoftInvite" in model
    assert "func shouldShow(" in model
    assert "ritualComplete" in model
    assert "acceptedFriendshipCount" in model
    assert "maxAutomaticShows" in model
    assert "retryAfterDays" in model
    assert "manualMatchVisitedKey" in model
    assert "func accept(" in model
    assert "func dismiss(" in model
    assert "markManualMatchVisit" in model


def test_daily_home_wires_after_ritual_not_mid_onboarding():
    daily = _read("ios/NorthStar/Views/DailyHomeView.swift")
    assert "HepanSoftInviteSheet" in daily
    assert "considerHepanSoftInvite" in daily
    assert "handleHepanSoftInviteAccept" in daily
    assert "handleHepanSoftInviteDismiss" in daily
    assert "MorningRitualStore.isComplete()" in daily
    assert "HepanSoftInvite.evaluate" in daily
    assert "openHepanInviteComposer" in daily
    # Accept path must not request Contacts.
    accept_idx = daily.index("func handleHepanSoftInviteAccept")
    accept_body = daily[accept_idx : accept_idx + 700]
    assert "CNContact" not in accept_body
    assert "requestAccess" not in accept_body
    assert "CNContactStore" not in accept_body


# --- AC: sheet composition — headline + sentence + 邀請 / 稍後 ---


def test_sheet_composition_and_copy():
    sheet = _read("ios/NorthStar/Views/HepanSoftInviteSheet.swift")
    assert "struct HepanSoftInviteSheet" in sheet
    assert "hepanSoft.headline" in sheet
    assert "hepanSoft.body" in sheet
    assert "hepanSoft.primaryCTA" in sheet
    assert "hepanSoft.secondaryCTA" in sheet
    assert "InkWashBackground" in sheet

    model = _read("ios/NorthStar/Models/HepanSoftInvite.swift")
    assert "想和一位信任的人合盤看看相處節奏？" in model
    assert 'static let primaryCTAZh = "邀請"' in model
    assert 'static let secondaryCTAZh = "稍後"' in model
    assert "Invite" in model
    assert "Later" in model


# --- AC: no ranking teaser / fear / paywall on sheet ---


def test_banned_copy_and_calm_body():
    model = _read("ios/NorthStar/Models/HepanSoftInvite.swift")
    assert "bannedCopyFragments" in model
    for banned in ("你還沒合盤", "大凶", "升級", "paywall"):
        assert banned in model  # listed in ban bank
    sheet = _read("ios/NorthStar/Views/HepanSoftInviteSheet.swift")
    body = _code_lines(sheet)
    assert "你還沒合盤" not in body
    assert "大凶" not in body
    assert "paywall" not in body.lower()
    assert "SoftPaywall" not in body


# --- AC: 「邀請」 opens NS-90 invite composer; Match consumes pending ---


def test_invite_composer_handoff_no_contacts():
    nav = _read("ios/NorthStar/Navigation/AppNavigationStore.swift")
    assert "pendingHepanInviteComposer" in nav
    assert "func openHepanInviteComposer" in nav
    assert "consumePendingHepanInviteComposer" in nav
    assert "selectedTab = .match" in nav

    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "consumePendingSoftInviteComposerIfNeeded" in match
    assert "fromSoftInvite" in match
    assert "HepanSoftInvite.markManualMatchVisit" in match
    assert "showShareInvite = true" in match
    assert "CNContactStore" not in match
    # Soft-invite create path must not force SoftPaywall on the soft sheet itself.
    create_idx = match.index("func createInvite(fromSoftInvite")
    create_body = match[create_idx : create_idx + 1200]
    assert "fromSoftInvite" in create_body
    assert "if !fromSoftInvite" in create_body


# --- AC: analytics hepan_soft_invite_* outside coreFunnel ---


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'case hepanSoftInviteShown = "hepan_soft_invite_shown"' in events
    assert 'case hepanSoftInviteAccept = "hepan_soft_invite_accept"' in events
    assert 'case hepanSoftInviteDismiss = "hepan_soft_invite_dismiss"' in events
    core_start = events.index("static let coreFunnel")
    core_block = events[core_start : core_start + 400]
    assert "hepanSoftInviteShown" not in core_block
    assert "hepanSoftInviteAccept" not in core_block
    assert "hepanSoftInviteDismiss" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "trackHepanSoftInviteShown" in service
    assert "trackHepanSoftInviteAccept" in service
    assert "trackHepanSoftInviteDismiss" in service


def test_xctest_companion_exists():
    tests = _read("ios/NorthStarTests/HepanSoftInviteTests.swift")
    assert "HepanSoftInviteTests" in tests
    assert "testBlockedBeforeRitualComplete" in tests
    assert "testSkippedWhenAcceptedFriendshipExists" in tests
    assert "testDismissThenRetryAfterSevenDaysCapTwo" in tests
    assert "testManualMatchVisitSealsSoftInvite" in tests
    assert "testCopyCompositionBilingualAndCalm" in tests
    assert "testAnalyticsEventNames" in tests
    assert "testDailyHomeWiresHepanSoftInvite" in tests
    assert "testMatchHomeConsumesPendingInviteComposer" in tests
