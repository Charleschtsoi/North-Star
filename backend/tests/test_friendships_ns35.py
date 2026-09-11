"""NS-35 — 合盤 add friend + dual compatibility (1 friend MVP).

Acceptance criteria:
  AC1: Add friend via username or QR (contacts optional)
  AC2: Free: 1 friend comparison
  AC3: Dual score: 八字 + 紫微
  AC4: Categories: 愛情/友情/事業夥伴
  AC5: Permission model for sharing chart data
"""

from __future__ import annotations

from pathlib import Path
from uuid import UUID

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.services.compatibility_score import (
    CATEGORIES,
    ChartIdentitySnapshot,
    score_dual_compatibility,
)
from app.services.friendships import (
    FREE_FRIEND_COMPARISON_LIMIT,
    QR_PREFIX,
    MemoryFriendshipRepository,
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
        json={
            "chart": {
                "day_master_stem": stem,
                "ming_gong_stars": stars,
            }
        },
    )
    assert resp.status_code == 200, resp.text


def _accept_pending(client: TestClient, addressee_token: str) -> None:
    pending = client.get("/friends", headers=_auth(addressee_token)).json()[
        "pending_incoming"
    ]
    assert pending, "expected pending request"
    accept = client.post(
        "/friends/respond",
        headers=_auth(addressee_token),
        json={"requester_id": pending[0]["requester_id"], "accept": True},
    )
    assert accept.status_code == 200, accept.text
    assert accept.json()["status"] == "accepted"


# --- AC3 / AC4: Dual score + categories ---------------------------------


class TestDualCompatibilityScoring:
    def test_categories_are_traditional_chinese(self):
        assert CATEGORIES == ("愛情", "友情", "事業夥伴")

    def test_dual_scores_include_bazi_and_ziwei(self):
        payload = score_dual_compatibility(
            ChartIdentitySnapshot.from_mapping(
                {"day_master_stem": "壬", "ming_gong_stars": ["紫微", "天府"]}
            ),
            ChartIdentitySnapshot.from_mapping(
                {"day_master_stem": "丙", "ming_gong_stars": ["貪狼"]}
            ),
        )
        assert 0 <= payload["bazi_score"] <= 100
        assert 0 <= payload["ziwei_score"] <= 100
        assert 0 <= payload["overall_score"] <= 100
        assert set(payload["categories"]) == set(CATEGORIES)
        assert "八字" in payload["summary_zh"] and "紫微" in payload["summary_zh"]


# --- AC1: username + QR -------------------------------------------------


class TestAddFriendUsernameOrQR:
    def test_add_via_username(self, client: TestClient):
        a_tok, _ = _login(client, "alice-u")
        b_tok, _ = _login(client, "bob-u")
        _claim(client, a_tok, "alice_u")
        _claim(client, b_tok, "bob_u")
        add = client.post(
            "/friends/add",
            headers=_auth(a_tok),
            json={"username": "bob_u"},
        )
        assert add.status_code == 200, add.text
        assert add.json()["method"] == "username"
        assert add.json()["status"] == "pending"

    def test_add_via_qr_payload(self, client: TestClient):
        a_tok, _ = _login(client, "alice-qr")
        b_tok, _ = _login(client, "bob-qr")
        _claim(client, a_tok, "alice_qr")
        bob = _claim(client, b_tok, "bob_qr")
        assert bob["qr_payload"].startswith(QR_PREFIX)
        add = client.post(
            "/friends/add",
            headers=_auth(a_tok),
            json={"qr_payload": bob["qr_payload"]},
        )
        assert add.status_code == 200, add.text
        assert add.json()["method"] == "qr"

    def test_requires_auth(self, client: TestClient):
        assert client.get("/friends").status_code == 401
        assert client.post("/friends/add", json={"username": "x"}).status_code == 401


# --- AC2: Free 1 friend -------------------------------------------------


class TestFreeFriendLimit:
    def test_second_accepted_friend_blocked_for_free(self, client: TestClient):
        assert FREE_FRIEND_COMPARISON_LIMIT == 1
        a_tok, _ = _login(client, "free-a")
        b_tok, _ = _login(client, "free-b")
        c_tok, _ = _login(client, "free-c")
        _claim(client, a_tok, "free_a")
        _claim(client, b_tok, "free_b")
        _claim(client, c_tok, "free_c")

        # A ↔ B accepted
        assert (
            client.post(
                "/friends/add", headers=_auth(a_tok), json={"username": "free_b"}
            ).status_code
            == 200
        )
        pending = client.get("/friends", headers=_auth(b_tok)).json()["pending_incoming"]
        assert (
            client.post(
                "/friends/respond",
                headers=_auth(b_tok),
                json={"requester_id": pending[0]["requester_id"], "accept": True},
            ).status_code
            == 200
        )

        # A cannot add C (free limit)
        blocked = client.post(
            "/friends/add", headers=_auth(a_tok), json={"username": "free_c"}
        )
        assert blocked.status_code == 402, blocked.text
        assert blocked.json()["detail"]["code"] == "free_limit"

    def test_premium_can_add_second_friend(self, client: TestClient):
        repo = get_friendship_repo()
        a_tok, a_id = _login(client, "prem-a")
        b_tok, _ = _login(client, "prem-b")
        c_tok, _ = _login(client, "prem-c")
        _claim(client, a_tok, "prem_a")
        _claim(client, b_tok, "prem_b")
        _claim(client, c_tok, "prem_c")
        repo.set_premium(UUID(a_id), True)

        assert (
            client.post(
                "/friends/add", headers=_auth(a_tok), json={"username": "prem_b"}
            ).status_code
            == 200
        )
        pending = client.get("/friends", headers=_auth(b_tok)).json()["pending_incoming"]
        assert (
            client.post(
                "/friends/respond",
                headers=_auth(b_tok),
                json={"requester_id": pending[0]["requester_id"], "accept": True},
            ).status_code
            == 200
        )
        second = client.post(
            "/friends/add", headers=_auth(a_tok), json={"username": "prem_c"}
        )
        assert second.status_code == 200, second.text


# --- AC5: Permission model ---------------------------------------------


class TestChartSharePermissions:
    def test_compare_requires_mutual_permissions(self, client: TestClient):
        a_tok, _ = _login(client, "perm-a")
        b_tok, b_id = _login(client, "perm-b")
        _claim(client, a_tok, "perm_a")
        _claim(client, b_tok, "perm_b")
        _publish_chart(client, a_tok, "壬", ["紫微"])
        _publish_chart(client, b_tok, "丙", ["天府"])

        assert (
            client.post(
                "/friends/add", headers=_auth(a_tok), json={"username": "perm_b"}
            ).status_code
            == 200
        )
        pending = client.get("/friends", headers=_auth(b_tok)).json()["pending_incoming"]
        assert (
            client.post(
                "/friends/respond",
                headers=_auth(b_tok),
                json={"requester_id": pending[0]["requester_id"], "accept": True},
            ).status_code
            == 200
        )

        denied = client.post(
            "/friends/compare",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "category": "友情"},
        )
        assert denied.status_code == 403, denied.text
        assert denied.json()["detail"]["code"] == "permission_denied"

        # Grant one side only — still denied.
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
        still = client.post(
            "/friends/compare",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "category": "友情"},
        )
        assert still.status_code == 403

        # Mutual grant unlocks dual score.
        friends_b = client.get("/friends", headers=_auth(b_tok)).json()["friends"]
        a_user_id = friends_b[0]["user_id"]
        assert (
            client.patch(
                "/friends/permissions",
                headers=_auth(b_tok),
                json={
                    "friend_id": a_user_id,
                    "share_summary": True,
                    "share_bazi": True,
                    "share_ziwei": False,
                },
            ).status_code
            == 200
        )
        ok = client.post(
            "/friends/compare",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "category": "事業夥伴"},
        )
        assert ok.status_code == 200, ok.text
        body = ok.json()
        assert body["category"] == "事業夥伴"
        assert "bazi_score" in body and "ziwei_score" in body
        assert set(body["categories"]) == {"愛情", "友情", "事業夥伴"}


class TestCompareAPICategories:
    def test_all_three_categories(self, client: TestClient):
        a_tok, _ = _login(client, "cat-a")
        b_tok, b_id = _login(client, "cat-b")
        _claim(client, a_tok, "cat_a")
        _claim(client, b_tok, "cat_b")
        _publish_chart(client, a_tok, "甲", ["天機", "天梁"])
        _publish_chart(client, b_tok, "己", ["天梁"])

        client.post("/friends/add", headers=_auth(a_tok), json={"username": "cat_b"})
        pending = client.get("/friends", headers=_auth(b_tok)).json()["pending_incoming"]
        client.post(
            "/friends/respond",
            headers=_auth(b_tok),
            json={"requester_id": pending[0]["requester_id"], "accept": True},
        )
        a_id = client.get("/friends", headers=_auth(b_tok)).json()["friends"][0]["user_id"]
        client.patch(
            "/friends/permissions",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "share_bazi": True, "share_ziwei": True},
        )
        client.patch(
            "/friends/permissions",
            headers=_auth(b_tok),
            json={"friend_id": a_id, "share_bazi": True, "share_ziwei": True},
        )

        for category in CATEGORIES:
            resp = client.post(
                "/friends/compare",
                headers=_auth(a_tok),
                json={"friend_id": b_id, "category": category},
            )
            assert resp.status_code == 200, resp.text
            assert resp.json()["category"] == category
            assert resp.json()["category_score"] == resp.json()["categories"][category]


# --- Domain unit: QR resolves username form ----------------------------


class TestFriendshipDomain:
    def test_add_via_qr_token_domain(self):
        repo = MemoryFriendshipRepository()
        from uuid import uuid4

        a, b = uuid4(), uuid4()
        repo.claim_username(a, "night_owl")
        repo.claim_username(b, "dawn_bird")
        qr = repo.qr_payload_for(b)
        edge = repo.add_friend(a, qr_payload=qr)
        assert edge.method == "qr"
        assert edge.addressee_id == b


# --- iOS source contracts ----------------------------------------------


class TestMatchHomeIOSContracts:
    def test_match_home_view_exists_and_covers_acceptance(self):
        match = (IOS / "Views" / "MatchHomeView.swift").read_text(encoding="utf-8")
        dtos = (IOS / "Models" / "FriendshipDTOs.swift").read_text(encoding="utf-8")
        assert "合盤" in match
        assert "使用者名稱" in match or "username" in match.lower()
        assert "QR" in match
        assert "分享" in match
        assert "八字" in match and "紫微" in match
        assert "愛情" in dtos and "友情" in dtos and "事業夥伴" in dtos
        assert "HepanCategory" in match

    def test_main_tab_wires_match_home(self):
        main = (IOS / "Views" / "MainTabView.swift").read_text(encoding="utf-8")
        assert "MatchHomeView()" in main

    def test_api_client_has_friend_endpoints(self):
        api = (IOS / "Networking" / "APIClient.swift").read_text(encoding="utf-8")
        assert "friends/username" in api
        assert "claimFriendUsername" in api
        assert "compareFriend" in api

    def test_xctest_file_present(self):
        assert (IOS_TESTS / "MatchHomeTests.swift").is_file()
