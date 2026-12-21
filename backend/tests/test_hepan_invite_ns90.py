"""NS-90 — 合盤 consent-first invite accept (QR / link).

Acceptance criteria:
  AC1: Empty 合盤 state shows calm CTA 「邀請好友合盤」 with agency copy
  AC2: Invite via QR + shareable link/token; no birth date/time/place/chart JSON
  AC3: Invitee must accept before any 八字/紫微 compatibility is computed/shown
  AC4: Pending visible both sides; auto-expires ≤7 days with quiet copy
  AC5: Free tier still 1 active friend; resend after expire without dark patterns
  AC6: Revoke/remove clears shared access; analytics event names present
  AC7: Contacts sync opt-in and never auto-sends invites
"""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.services.friendships import (
    BIRTH_PAYLOAD_BANLIST,
    FREE_FRIEND_COMPARISON_LIMIT,
    INVITE_PREFIX,
    INVITE_TTL_DAYS,
    get_friendship_repo,
    reset_friendship_repo,
)

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"


@pytest.fixture(autouse=True)
def _reset_friends():
    reset_friendship_repo()
    yield
    reset_friendship_repo()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str) -> tuple[str, str]:
    resp = client.post(
        "/auth/apple",
        json={
            "identity_token": f"mock.{sub}.{sub}@privaterelay.appleid.com",
            "full_name": sub,
        },
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    return body["access_token"], body["user"]["id"]


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _claim(client: TestClient, token: str, username: str) -> dict:
    resp = client.post(
        "/friends/username",
        headers=_auth(token),
        json={"username": username, "display_name": username},
    )
    assert resp.status_code == 200, resp.text
    return resp.json()


def _publish_chart(client: TestClient, token: str, stem: str, stars: list[str]) -> None:
    resp = client.put(
        "/friends/chart",
        headers=_auth(token),
        json={"chart": {"day_master_stem": stem, "ming_gong_stars": stars}},
    )
    assert resp.status_code == 200, resp.text


def _grant_mutual(client: TestClient, a_tok: str, b_tok: str, a_id: str, b_id: str) -> None:
    assert (
        client.patch(
            "/friends/permissions",
            headers=_auth(a_tok),
            json={
                "friend_id": b_id,
                "share_summary": True,
                "share_bazi": True,
                "share_ziwei": True,
            },
        ).status_code
        == 200
    )
    assert (
        client.patch(
            "/friends/permissions",
            headers=_auth(b_tok),
            json={
                "friend_id": a_id,
                "share_summary": True,
                "share_bazi": True,
                "share_ziwei": True,
            },
        ).status_code
        == 200
    )


# --- AC2: opaque invite payload -------------------------------------------


class TestOpaqueInvitePayload:
    def test_invite_prefix_and_ttl(self):
        assert INVITE_PREFIX == "northstar://hepan/invite/"
        assert INVITE_TTL_DAYS == 7
        assert FREE_FRIEND_COMPARISON_LIMIT == 1

    def test_create_invite_has_no_birth_fields(self, client: TestClient):
        a_tok, _ = _login(client, "inv-a")
        _claim(client, a_tok, "inv_a")
        resp = client.post("/friends/invites", headers=_auth(a_tok))
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["deep_link"].startswith(INVITE_PREFIX)
        assert body["status"] == "pending"
        for banned in BIRTH_PAYLOAD_BANLIST:
            assert banned not in body
            assert banned not in body["deep_link"]
        assert "chart" not in body
        assert "birth" not in body["deep_link"].lower()

    def test_peek_invite_excludes_chart(self, client: TestClient):
        a_tok, _ = _login(client, "peek-a")
        b_tok, _ = _login(client, "peek-b")
        _claim(client, a_tok, "peek_a")
        _claim(client, b_tok, "peek_b")
        _publish_chart(client, a_tok, "壬", ["紫微"])
        invite = client.post("/friends/invites", headers=_auth(a_tok)).json()
        peek = client.get(
            f"/friends/invites/{invite['token']}", headers=_auth(b_tok)
        )
        assert peek.status_code == 200, peek.text
        body = peek.json()
        assert body["inviter_username"] == "peek_a"
        assert "chart" not in body
        assert "day_master" not in body
        assert "pillars" not in body
        for banned in BIRTH_PAYLOAD_BANLIST:
            assert banned not in body


# --- AC3: accept before score ---------------------------------------------


class TestAcceptBeforeScore:
    def test_compare_blocked_until_accept(self, client: TestClient):
        a_tok, a_id = _login(client, "score-a")
        b_tok, b_id = _login(client, "score-b")
        _claim(client, a_tok, "score_a")
        _claim(client, b_tok, "score_b")
        _publish_chart(client, a_tok, "壬", ["紫微"])
        _publish_chart(client, b_tok, "丙", ["天府"])

        invite = client.post("/friends/invites", headers=_auth(a_tok)).json()

        # Before accept — inviter cannot compare against invitee.
        denied = client.post(
            "/friends/compare",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "category": "友情"},
        )
        assert denied.status_code == 403
        assert denied.json()["detail"]["code"] == "not_friends"

        # Accept via deep_link.
        accept = client.post(
            "/friends/invites/accept",
            headers=_auth(b_tok),
            json={"deep_link": invite["deep_link"]},
        )
        assert accept.status_code == 200, accept.text
        assert accept.json()["status"] == "accepted"
        assert accept.json()["method"] == "invite"

        _grant_mutual(client, a_tok, b_tok, a_id, b_id)
        ok = client.post(
            "/friends/compare",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "category": "友情"},
        )
        assert ok.status_code == 200, ok.text
        assert "bazi_score" in ok.json() and "ziwei_score" in ok.json()

    def test_accept_via_token(self, client: TestClient):
        a_tok, _ = _login(client, "tok-a")
        b_tok, _ = _login(client, "tok-b")
        _claim(client, a_tok, "tok_a")
        _claim(client, b_tok, "tok_b")
        invite = client.post("/friends/invites", headers=_auth(a_tok)).json()
        accept = client.post(
            "/friends/invites/accept",
            headers=_auth(b_tok),
            json={"token": invite["token"]},
        )
        assert accept.status_code == 200, accept.text
        friends = client.get("/friends", headers=_auth(a_tok)).json()["friends"]
        assert len(friends) == 1
        assert friends[0]["username"] == "tok_b"


# --- AC4: pending + expiry ------------------------------------------------


class TestPendingAndExpiry:
    def test_pending_outgoing_visible_to_inviter(self, client: TestClient):
        a_tok, _ = _login(client, "pend-a")
        _claim(client, a_tok, "pend_a")
        invite = client.post("/friends/invites", headers=_auth(a_tok)).json()
        bundle = client.get("/friends", headers=_auth(a_tok)).json()
        outgoing = bundle["pending_outgoing_invites"]
        assert len(outgoing) == 1
        assert outgoing[0]["token"] == invite["token"]
        assert outgoing[0]["status"] == "pending"

    def test_auto_expire_within_seven_days(self, client: TestClient):
        assert INVITE_TTL_DAYS <= 7
        repo = get_friendship_repo()
        a_tok, a_id = _login(client, "exp-a")
        b_tok, _ = _login(client, "exp-b")
        _claim(client, a_tok, "exp_a")
        _claim(client, b_tok, "exp_b")
        invite = client.post("/friends/invites", headers=_auth(a_tok)).json()

        # Force expiry in repo.
        with repo._lock:  # noqa: SLF001 — test seam
            stored = repo._invites[invite["token"]]  # noqa: SLF001
            stored.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)

        peek = client.get(
            f"/friends/invites/{invite['token']}", headers=_auth(b_tok)
        )
        assert peek.status_code == 200
        assert peek.json()["status"] == "expired"
        assert "過期" in (peek.json().get("message_zh") or "")
        # Quiet — no guilt / FOMO fragments.
        msg = peek.json().get("message_zh") or ""
        for banned in ("錯過", "趕緊", "落後", "大凶"):
            assert banned not in msg

        gone = client.post(
            "/friends/invites/accept",
            headers=_auth(b_tok),
            json={"token": invite["token"]},
        )
        assert gone.status_code == 410
        assert gone.json()["detail"]["code"] == "invite_expired"
        _ = a_id  # silence lint


# --- AC5: free tier + resend ----------------------------------------------


class TestFreeTierAndResend:
    def test_free_still_one_friend_after_invite_accept(self, client: TestClient):
        a_tok, _ = _login(client, "free2-a")
        b_tok, _ = _login(client, "free2-b")
        c_tok, _ = _login(client, "free2-c")
        _claim(client, a_tok, "free2_a")
        _claim(client, b_tok, "free2_b")
        _claim(client, c_tok, "free2_c")

        invite = client.post("/friends/invites", headers=_auth(a_tok)).json()
        assert (
            client.post(
                "/friends/invites/accept",
                headers=_auth(b_tok),
                json={"token": invite["token"]},
            ).status_code
            == 200
        )
        # Second invite blocked for free inviter at capacity.
        blocked = client.post("/friends/invites", headers=_auth(a_tok))
        assert blocked.status_code == 402
        assert blocked.json()["detail"]["code"] == "free_limit"

    def test_resend_after_expire(self, client: TestClient):
        repo = get_friendship_repo()
        a_tok, _ = _login(client, "resend-a")
        _claim(client, a_tok, "resend_a")
        invite = client.post("/friends/invites", headers=_auth(a_tok)).json()

        with repo._lock:  # noqa: SLF001
            stored = repo._invites[invite["token"]]  # noqa: SLF001
            stored.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)
            stored.status = "expired"

        fresh = client.post(
            "/friends/invites/resend",
            headers=_auth(a_tok),
            json={"token": invite["token"]},
        )
        assert fresh.status_code == 200, fresh.text
        assert fresh.json()["token"] != invite["token"]
        assert fresh.json()["status"] == "pending"
        assert fresh.json()["deep_link"].startswith(INVITE_PREFIX)


# --- AC6: revoke + analytics names ----------------------------------------


class TestRevokeAndAnalytics:
    def test_revoke_clears_compare_access(self, client: TestClient):
        a_tok, a_id = _login(client, "rev-a")
        b_tok, b_id = _login(client, "rev-b")
        _claim(client, a_tok, "rev_a")
        _claim(client, b_tok, "rev_b")
        _publish_chart(client, a_tok, "甲", ["天機"])
        _publish_chart(client, b_tok, "己", ["天梁"])

        invite = client.post("/friends/invites", headers=_auth(a_tok)).json()
        assert (
            client.post(
                "/friends/invites/accept",
                headers=_auth(b_tok),
                json={"token": invite["token"]},
            ).status_code
            == 200
        )
        _grant_mutual(client, a_tok, b_tok, a_id, b_id)
        assert (
            client.post(
                "/friends/compare",
                headers=_auth(a_tok),
                json={"friend_id": b_id, "category": "友情"},
            ).status_code
            == 200
        )

        revoked = client.delete(f"/friends/{b_id}", headers=_auth(a_tok))
        assert revoked.status_code == 204

        friends = client.get("/friends", headers=_auth(a_tok)).json()["friends"]
        assert friends == []
        denied = client.post(
            "/friends/compare",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "category": "友情"},
        )
        assert denied.status_code == 403

    def test_analytics_event_names_in_ios(self):
        events = (IOS / "Analytics" / "AnalyticsEvent.swift").read_text(encoding="utf-8")
        for name in (
            "hepan_invite_sent",
            "hepan_invite_accepted",
            "hepan_invite_expired",
            "hepan_revoke_opened",
            "hepan_revoke_confirmed",
        ):
            assert name in events
        # Outside coreFunnel list.
        core = events.split("static let coreFunnel")[1].split("]")[0]
        assert "hepanInviteSent" not in core
        assert "hepanInviteAccepted" not in core
        assert "hepanRevokeOpened" not in core
        assert "hepanRevokeConfirmed" not in core


# --- AC7: contacts sync ---------------------------------------------------


class TestContactsSync:
    def test_opt_in_never_auto_sends(self, client: TestClient):
        a_tok, _ = _login(client, "contact-a")
        _claim(client, a_tok, "contact_a")
        bundle = client.get("/friends", headers=_auth(a_tok)).json()
        assert bundle["contacts_sync"]["opt_in"] is False
        assert bundle["contacts_sync"]["auto_send_invites"] is False

        updated = client.put(
            "/friends/contacts-sync",
            headers=_auth(a_tok),
            json={"opt_in": True},
        )
        assert updated.status_code == 200, updated.text
        assert updated.json()["opt_in"] is True
        assert updated.json()["auto_send_invites"] is False


# --- Domain unit ----------------------------------------------------------


class TestInviteDomain:
    def test_invite_to_public_dict_strips_banned_keys(self):
        from uuid import uuid4

        from app.services.friendships import HepanInvite

        invite = HepanInvite(token="abc", inviter_id=uuid4())
        public = invite.to_public_dict()
        for banned in BIRTH_PAYLOAD_BANLIST:
            assert banned not in public


# --- AC1 + iOS source contracts -------------------------------------------


class TestHepanInviteIOSContracts:
    def test_empty_state_cta_copy(self):
        empty = (IOS / "Views" / "HepanInviteEmptyState.swift").read_text(
            encoding="utf-8"
        )
        model = (IOS / "Models" / "HepanInvite.swift").read_text(encoding="utf-8")
        assert "HepanInviteCopy.emptyCTATitleZh" in empty
        assert "HepanInviteEmptyState" in empty
        assert 'emptyCTATitleZh = "邀請好友合盤"' in model
        assert "出生資料" in model
        for banned in ("大凶", "錯過緣分", "排名", "不合盤"):
            assert banned in model  # ban list
        assert 'return "大凶"' not in model

    def test_match_home_wires_empty_and_invite(self):
        match = (IOS / "Views" / "MatchHomeView.swift").read_text(encoding="utf-8")
        assert "HepanInviteEmptyState" in match
        assert "createHepanInvite" in match or "createInvite" in match
        assert "trackHepanInviteSent" in match
        assert "trackHepanInviteAccepted" in match
        assert "trackHepanRevokeConfirmed" in match
        assert "HepanRevokeConfirmSheet" in match
        assert "contactsNeverAutoZh" in match or "ContactsSync" in match or "contactsSync" in match

    def test_api_client_invite_endpoints(self):
        api = (IOS / "Networking" / "APIClient.swift").read_text(encoding="utf-8")
        assert "friends/invites" in api
        assert "createHepanInvite" in api
        assert "acceptHepanInvite" in api
        assert "resendHepanInvite" in api
        assert "revokeFriend" in api
        assert "friends/" in api and "/revoke" in api

    def test_xctest_file_present(self):
        assert (IOS_TESTS / "HepanInviteTests.swift").is_file()
