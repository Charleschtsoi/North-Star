"""NS-146 acceptance smoke — 合盤 「解除合盤」 soft revoke / unfriend.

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


def _claim(client: TestClient, token: str, username: str) -> None:
    assert (
        client.post(
            "/friends/username",
            headers=_auth(token),
            json={"username": username, "display_name": username},
        ).status_code
        == 200
    )


def _publish_chart(client: TestClient, token: str, stem: str, stars: list[str]) -> None:
    assert (
        client.put(
            "/friends/chart",
            headers=_auth(token),
            json={
                "chart": {
                    "day_master_stem": stem,
                    "day_master_element": "水",
                    "ming_gong_stars": stars,
                }
            },
        ).status_code
        == 200
    )


def _accept_pair(client: TestClient, a_tok: str, b_tok: str, b_name: str) -> None:
    assert (
        client.post(
            "/friends/add", headers=_auth(a_tok), json={"username": b_name}
        ).status_code
        == 200
    )
    pending = client.get("/friends", headers=_auth(b_tok)).json()["pending_incoming"]
    assert pending, "expected pending request"
    assert (
        client.post(
            "/friends/respond",
            headers=_auth(b_tok),
            json={"requester_id": pending[0]["requester_id"], "accept": True},
        ).status_code
        == 200
    )


def _grant_mutual(
    client: TestClient, a_tok: str, b_tok: str, a_id: str, b_id: str
) -> None:
    for tok, fid in ((a_tok, b_id), (b_tok, a_id)):
        assert (
            client.patch(
                "/friends/permissions",
                headers=_auth(tok),
                json={
                    "friend_id": fid,
                    "share_summary": True,
                    "share_bazi": True,
                    "share_ziwei": True,
                },
            ).status_code
            == 200
        )


# --- AC: idempotent DELETE/POST /friends/{id}/revoke ---


class TestRevokeAPIIdempotent:
    def test_delete_revoke_ends_friendship_and_compare(self, client: TestClient):
        a_tok, a_id = _login(client, "rv146-a")
        b_tok, b_id = _login(client, "rv146-b")
        _claim(client, a_tok, "rv146_a")
        _claim(client, b_tok, "rv146_b")
        _publish_chart(client, a_tok, "甲", ["天機"])
        _publish_chart(client, b_tok, "己", ["天梁"])
        _accept_pair(client, a_tok, b_tok, "rv146_b")
        _grant_mutual(client, a_tok, b_tok, a_id, b_id)

        assert (
            client.post(
                "/friends/compare",
                headers=_auth(a_tok),
                json={"friend_id": b_id, "category": "友情"},
            ).status_code
            == 200
        )

        first = client.delete(f"/friends/{b_id}/revoke", headers=_auth(a_tok))
        assert first.status_code == 204

        friends_a = client.get("/friends", headers=_auth(a_tok)).json()["friends"]
        friends_b = client.get("/friends", headers=_auth(b_tok)).json()["friends"]
        assert friends_a == []
        assert friends_b == []

        denied = client.post(
            "/friends/compare",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "category": "友情"},
        )
        assert denied.status_code == 403

        # Peer also cannot compare after mutual revoke.
        denied_b = client.post(
            "/friends/compare",
            headers=_auth(b_tok),
            json={"friend_id": a_id, "category": "友情"},
        )
        assert denied_b.status_code == 403

    def test_revoke_idempotent_second_call_still_204(self, client: TestClient):
        a_tok, _ = _login(client, "rv146-id-a")
        b_tok, b_id = _login(client, "rv146-id-b")
        _claim(client, a_tok, "rv146_ida")
        _claim(client, b_tok, "rv146_idb")
        _accept_pair(client, a_tok, b_tok, "rv146_idb")

        assert client.delete(f"/friends/{b_id}/revoke", headers=_auth(a_tok)).status_code == 204
        # Second call — already disconnected — still success (NS-146 idempotent).
        assert client.delete(f"/friends/{b_id}/revoke", headers=_auth(a_tok)).status_code == 204
        # POST alias also idempotent.
        assert client.post(f"/friends/{b_id}/revoke", headers=_auth(a_tok)).status_code == 204

    def test_legacy_delete_friends_id_also_idempotent(self, client: TestClient):
        a_tok, _ = _login(client, "rv146-leg-a")
        b_tok, b_id = _login(client, "rv146-leg-b")
        _claim(client, a_tok, "rv146_lega")
        _claim(client, b_tok, "rv146_legb")
        _accept_pair(client, a_tok, b_tok, "rv146_legb")

        assert client.delete(f"/friends/{b_id}", headers=_auth(a_tok)).status_code == 204
        assert client.delete(f"/friends/{b_id}", headers=_auth(a_tok)).status_code == 204


# --- AC: iOS confirm sheet + friend detail primary + analytics ---


class TestHepanRevokeIOSContracts:
    def test_model_copy_and_effects(self):
        model = _read("ios/NorthStar/Models/HepanRevoke.swift")
        assert 'actionZh = "解除合盤"' in model
        assert 'agencyLeadZh = "你可以隨時結束。"' in model
        assert "effectSummaryZh" in model
        assert "effectTodayZh" in model
        assert "effectFullChartZh" in model
        assert 'muteInvitesZh = "不再接收對方的邀請"' in model
        assert "也封鎖" in model  # ban list
        assert 'openedEvent = "hepan_revoke_opened"' in model
        assert 'confirmedEvent = "hepan_revoke_confirmed"' in model
        assert 'toastDoneZh = "已解除"' in model

        code = _code_lines(model)
        for banned in ("失去這段緣分", "緣盡", "合盤天數", "你落後了"):
            # Ban-list entries may appear as string literals in the array —
            # ensure they are not used as agency / toast copy.
            assert f'agencyLeadZh = "{banned}"' not in model
            assert f'toastDoneZh = "{banned}"' not in model
        assert "失去這段緣分" not in code.split("bannedFragments")[0]

    def test_confirm_sheet_equal_weight_no_prechecked_block(self):
        sheet = _read("ios/NorthStar/Views/HepanRevokeConfirmSheet.swift")
        assert "struct HepanRevokeConfirmSheet" in sheet
        assert 'hepanRevoke.cancel' in sheet
        assert 'hepanRevoke.confirm' in sheet
        assert "muteInvites = false" in sheet
        assert "也封鎖" not in _code_lines(sheet)
        assert "SoftPaywall" not in sheet
        assert "isPremium" not in sheet
        # Equal-weight — both buttons use the same plain overlay style.
        assert sheet.count("stroke(Color.northStarParchment.opacity(0.35)") >= 2
        assert "NorthStarPrimaryButtonStyle" not in sheet

    def test_match_home_wires_detail_primary_not_naked_list(self):
        match = _read("ios/NorthStar/Views/MatchHomeView.swift")
        assert "HepanRevokeConfirmSheet" in match
        assert "openRevokeConfirm" in match
        assert "trackHepanRevokeOpened" in match
        assert "trackHepanRevokeConfirmed" in match
        assert "hepanRevoke.open" in match
        assert "hepanRevoke.toast" in match
        # List row no longer instant-revokes without confirm.
        friends_section = match.split("friendsSection")[1].split("private func selectFriend")[0]
        assert "Task { await revoke(friend) }" not in friends_section
        # Revoke open path never gates SoftPaywall (free exit).
        open_fn = match.split("func openRevokeConfirm")[1].split("@MainActor")[0]
        assert "SoftPaywall" not in open_fn
        assert "showPaywall" not in open_fn
        revoke_fn = match.split("private func revoke(_ friend")[1].split("@MainActor")[0]
        assert "SoftPaywall" not in revoke_fn
        assert "showPaywall" not in revoke_fn

    def test_api_client_uses_revoke_path(self):
        api = _read("ios/NorthStar/Networking/APIClient.swift")
        assert "friends/\\(friendId)/revoke" in api
        assert "func revokeFriend" in api

    def test_analytics_events(self):
        events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
        assert 'hepanRevokeOpened = "hepan_revoke_opened"' in events
        assert 'hepanRevokeConfirmed = "hepan_revoke_confirmed"' in events
        assert "hepan_share_revoked" not in events
        core = events.split("static let coreFunnel")[1].split("]")[0]
        assert "hepanRevokeOpened" not in core
        assert "hepanRevokeConfirmed" not in core

        service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
        assert "func trackHepanRevokeOpened" in service
        assert "func trackHepanRevokeConfirmed" in service
        # No PII keys in revoke trackers.
        opened_block = service.split("func trackHepanRevokeOpened")[1].split("func ")[0]
        confirmed_block = service.split("func trackHepanRevokeConfirmed")[1].split("func ")[0]
        for block in (opened_block, confirmed_block):
            assert "friend_id" not in block
            assert "username" not in block
            assert "birth" not in block.lower()

    def test_exit_ui_never_shows_birth(self):
        sheet = _code_lines(_read("ios/NorthStar/Views/HepanRevokeConfirmSheet.swift"))
        assert "birth" not in sheet.lower()
        for banned in (
            "birth_date",
            "birthDate",
            "birth_time",
            "birthTime",
            "birth_place",
            "birthPlace",
            "chart_json",
        ):
            assert banned not in sheet

    def test_no_fomo_winback_copy(self):
        model = _read("ios/NorthStar/Models/HepanRevoke.swift")
        sheet = _read("ios/NorthStar/Views/HepanRevokeConfirmSheet.swift")
        match = _read("ios/NorthStar/Views/MatchHomeView.swift")
        for src in (model, sheet, match):
            code = _code_lines(src)
            # Skip ban-list array body in model.
            if "bannedFragments" in code:
                code = code.split("bannedFragments")[0] + code.split("static func containsBanned")[-1]
            for banned in ("失去這段緣分", "緣盡", "合盤天數", "你落後了", "錯過緣分"):
                assert banned not in code

    def test_xctest_present(self):
        assert (IOS_TESTS / "HepanRevokeTests.swift").is_file()
        tests = _read("ios/NorthStarTests/HepanRevokeTests.swift")
        assert "hepan_revoke_opened" in tests
        assert "hepan_revoke_confirmed" in tests
        assert "InviteMuteStore" in tests
