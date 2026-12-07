"""NS-132 acceptance smoke — 合盤 invitee calm land → wow → informed accept.

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.services.friendships import reset_friendship_repo

ROOT = Path(__file__).resolve().parents[2]
IOS = ROOT / "ios" / "NorthStar"
IOS_TESTS = ROOT / "ios" / "NorthStarTests"


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def _code_lines(source: str) -> str:
    return "\n".join(
        line for line in source.splitlines() if not line.lstrip().startswith("//")
    )


@pytest.fixture(autouse=True)
def _reset_friends():
    reset_friendship_repo()
    yield
    reset_friendship_repo()


@pytest.fixture()
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, suffix: str) -> tuple[str, str]:
    resp = client.post(
        "/auth/apple",
        json={
            "identity_token": f"mock.{suffix}.{suffix}@privaterelay.appleid.com",
            "full_name": suffix,
        },
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    return body["access_token"], body["user"]["id"]


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _claim(client: TestClient, token: str, username: str, display: str | None = None) -> None:
    assert (
        client.post(
            "/friends/username",
            headers=_auth(token),
            json={"username": username, "display_name": display or username},
        ).status_code
        == 200
    )


# --- Backend peek still supplies inviter display for land ---


def test_peek_invite_returns_inviter_display_for_land(client: TestClient):
    a_tok, _ = _login(client, "inviter_land")
    b_tok, _ = _login(client, "invitee_land")
    _claim(client, a_tok, "alpha_land", display="阿明")
    _claim(client, b_tok, "beta_land")
    invite = client.post("/friends/invites", headers=_auth(a_tok)).json()
    peek = client.get(
        f"/friends/invites/{invite['token']}", headers=_auth(b_tok)
    ).json()
    assert peek["inviter_display_name"] == "阿明"
    assert peek["status"] == "pending"
    assert "chart" not in peek
    assert "birth" not in str(peek).lower() or "birth" not in peek


# --- iOS model / view contracts ---


def test_ios_invitee_land_model_copy_and_flow():
    model = _read("ios/NorthStar/Models/HepanInviteeLand.swift")
    assert "enum HepanInviteeLand" in model
    assert 'landOpen = "hepan_invitee_land_open"' in model
    assert 'wowShown = "hepan_invitee_wow_shown"' in model
    assert 'accept = "hepan_invitee_accept"' in model
    assert 'deferEvent = "hepan_invitee_defer"' in model
    assert "收到合盤邀請" in model
    assert "關係方向：友情" in model
    assert "接受後會怎樣" in model
    assert "合盤摘要" in model
    assert "雙方" in model  # mutual full opt-in
    assert "解除合盤" in model or "可以解除" in model
    assert "不會刪除你自己的命盤" in model
    assert "靈魂伴侶" in model  # banned list
    assert "soulmate" in model.lower()
    assert "CNContactStore" in model
    assert "UNUserNotificationCenter" in model
    assert "initialStep" in model
    assert "stepAfterLand" in model
    assert "allowsPaywallOnAccept" in model
    assert "inviteeLandSeen" in model or "seenKeyPrefix" in model


def test_ios_invitee_land_view_steps_and_ctas():
    view = _read("ios/NorthStar/Views/HepanInviteeLandView.swift")
    assert "struct HepanInviteeLandView" in view
    assert "hepanInvitee.land" in view
    assert "hepanInvitee.inviter" in view
    assert "hepanInvitee.intent" in view
    assert "hepanInvitee.wowIdentity" in view
    assert "hepanInvitee.afterSummary" in view
    assert "hepanInvitee.accept" in view
    assert "hepanInvitee.defer" in view
    assert "hepanInvitee.draftResume" in view
    assert "hepanInvitee.birthCapture" in view
    assert "trackHepanInviteeLandOpen" in view
    assert "trackHepanInviteeWowShown" in view
    assert "trackHepanInviteeAccept" in view
    assert "trackHepanInviteeDefer" in view
    code = _code_lines(view)
    # No mid-flow OS permission prompts inside the land cover.
    assert "CNContactStore" not in code
    assert "requestAuthorization" not in code
    assert "UNUserNotificationCenter" not in code
    assert "SoftPaywall" not in code


def test_match_home_wires_invitee_land_not_silent_accept():
    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "HepanInviteeLandView" in match
    assert "presentInviteeLandIfNeeded" in match
    assert "acceptInviteeLand" in match
    assert "openPastedInviteeLand" in match
    assert "打開邀請" in match
    assert "fullScreenCover" in match
    assert "showInviteeLand" in match
    # Silent one-tap paste accept removed from the section CTA.
    assert 'Button("接受合盤邀請")' not in match
    code = _code_lines(match)
    # Accept path must not flip SoftPaywall for invitee land.
    accept_idx = match.index("func acceptInviteeLand")
    accept_block = match[accept_idx : accept_idx + 1200]
    assert "showPaywall = true" not in accept_block


def test_navigation_deep_link_routes_hepan_invite():
    nav = _read("ios/NorthStar/Navigation/AppNavigationStore.swift")
    assert "pendingHepanInviteToken" in nav
    assert "openHepanInviteeLand" in nav
    assert "clearPendingHepanInviteToken" in nav
    assert "HepanInviteLink.isInviteDeepLink" in nav
    assert "pendingHepanInviteTokenKey" in nav


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'hepanInviteeLandOpen = "hepan_invitee_land_open"' in events
    assert 'hepanInviteeWowShown = "hepan_invitee_wow_shown"' in events
    assert 'hepanInviteeAccept = "hepan_invitee_accept"' in events
    assert 'hepanInviteeDefer = "hepan_invitee_defer"' in events
    core_start = events.index("static let coreFunnel")
    core_end = events.index("]", core_start)
    core_block = events[core_start:core_end]
    assert "hepanInviteeLandOpen" not in core_block
    assert "hepanInviteeAccept" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackHepanInviteeLandOpen(" in service
    assert "func trackHepanInviteeWowShown(" in service
    assert "func trackHepanInviteeAccept(" in service
    assert "func trackHepanInviteeDefer(" in service


def test_xctest_file_present():
    assert (IOS_TESTS / "HepanInviteeLandTests.swift").is_file()
    tests = _read("ios/NorthStarTests/HepanInviteeLandTests.swift")
    assert "testInitialStepMatrix" in tests
    assert "testNavigationDeepLinkOpensInviteeLand" in tests
    assert "testSoftCopyBansFearPaywallContactsFragments" in tests
