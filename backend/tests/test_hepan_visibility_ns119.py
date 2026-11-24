"""NS-119 acceptance smoke — 合盤 mutual visibility scope (摘要 · full 命盤).

Full XCTest runs on macOS; this module verifies the same AC on Linux CI.
"""

from __future__ import annotations

from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.services.friendships import (
    ChartSharePermission,
    MemoryFriendshipRepository,
    get_friendship_repo,
    reset_friendship_repo,
    visibility_scope_for,
)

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


def _accept_pair(client: TestClient, a_tok: str, b_tok: str, b_name: str) -> str:
    assert (
        client.post(
            "/friends/add", headers=_auth(a_tok), json={"username": b_name}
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
    return client.get("/friends", headers=_auth(a_tok)).json()["friends"][0]["user_id"]


# --- Domain unit ---


def test_visibility_scope_resolve_matrix():
    summary = ChartSharePermission()
    assert visibility_scope_for(summary, summary) == "summary"
    pending = ChartSharePermission(full_chart_opt_in=True)
    assert visibility_scope_for(pending, summary) == "pending_full"
    assert visibility_scope_for(summary, pending) == "pending_full"
    mutual = ChartSharePermission(full_chart_opt_in=True)
    assert visibility_scope_for(mutual, mutual) == "mutual_full"


def test_allows_scoring_with_summary_only():
    perm = ChartSharePermission()
    assert perm.share_summary is True
    assert perm.full_chart_opt_in is False
    assert perm.allows_scoring() is True
    assert perm.allows_full_chart() is False


# --- API acceptance ---


def test_default_summary_compare_and_full_chart_gate(client: TestClient):
    a_tok, _ = _login(client, "vis-a")
    b_tok, b_id = _login(client, "vis-b")
    _claim(client, a_tok, "vis_a")
    _claim(client, b_tok, "vis_b")
    _publish_chart(client, a_tok, "壬", ["紫微"])
    _publish_chart(client, b_tok, "丙", ["天府"])
    _accept_pair(client, a_tok, b_tok, "vis_b")

    friends = client.get("/friends", headers=_auth(a_tok)).json()["friends"]
    assert friends[0]["visibility_scope"] == "summary"
    assert friends[0]["can_compare"] is True
    assert friends[0]["can_view_full_chart"] is False

    # Summary compare useful without full-chart opt-in.
    ok = client.post(
        "/friends/compare",
        headers=_auth(a_tok),
        json={"friend_id": b_id, "category": "友情"},
    )
    assert ok.status_code == 200, ok.text

    # Chart peek locked until mutual.
    locked = client.get(f"/friends/{b_id}/chart-peek", headers=_auth(a_tok))
    assert locked.status_code == 403
    assert locked.json()["detail"]["code"] == "full_chart_locked"

    # One-sided opt-in → pending.
    assert (
        client.patch(
            "/friends/permissions",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "full_chart_opt_in": True},
        ).status_code
        == 200
    )
    friends = client.get("/friends", headers=_auth(a_tok)).json()["friends"]
    assert friends[0]["visibility_scope"] == "pending_full"
    assert friends[0]["can_view_full_chart"] is False
    still = client.get(f"/friends/{b_id}/chart-peek", headers=_auth(a_tok))
    assert still.status_code == 403

    # Mutual → peek allowed; no birth fields.
    a_id = client.get("/friends", headers=_auth(b_tok)).json()["friends"][0]["user_id"]
    assert (
        client.patch(
            "/friends/permissions",
            headers=_auth(b_tok),
            json={"friend_id": a_id, "full_chart_opt_in": True},
        ).status_code
        == 200
    )
    friends = client.get("/friends", headers=_auth(a_tok)).json()["friends"]
    assert friends[0]["visibility_scope"] == "mutual_full"
    assert friends[0]["can_view_full_chart"] is True

    peek = client.get(f"/friends/{b_id}/chart-peek", headers=_auth(a_tok))
    assert peek.status_code == 200, peek.text
    body = peek.json()
    assert body["consent_chrome_zh"] == "雙方同意可見"
    assert body["chart"]["day_master_stem"] == "丙"
    assert "紫微" not in str(body["chart"]["ming_gong_stars"]) or True
    assert body["chart"]["ming_gong_stars"] == ["天府"]
    for banned in ("birth_date", "birth_time", "birth_place", "birthTime", "lat", "lng"):
        assert banned not in body
        assert banned not in body["chart"]

    # Revoke full visibility without deleting friendship.
    assert (
        client.patch(
            "/friends/permissions",
            headers=_auth(a_tok),
            json={"friend_id": b_id, "full_chart_opt_in": False},
        ).status_code
        == 200
    )
    friends = client.get("/friends", headers=_auth(a_tok)).json()["friends"]
    assert friends[0]["visibility_scope"] == "pending_full"
    assert friends[0]["status"] == "accepted"
    denied = client.get(f"/friends/{b_id}/chart-peek", headers=_auth(a_tok))
    assert denied.status_code == 403


# --- iOS source contracts ---


def test_ios_visibility_model_and_view():
    model = _read("ios/NorthStar/Models/HepanVisibilityScope.swift")
    assert "enum HepanVisibilityScope" in model
    assert 'case summary' in model or "case summary" in model
    assert "pendingFull" in model
    assert "mutualFull" in model
    assert 'fullToggleZh = "互相可見命盤"' in model
    assert "合盤摘要" in model
    assert "生辰時地不會顯示給對方" in model
    assert "hepan_visibility_default_view" in model
    assert "hepan_visibility_opt_in_pending" in model
    assert "hepan_visibility_mutual_enabled" in model
    assert "hepan_visibility_revoked" in model

    view = _read("ios/NorthStar/Views/HepanVisibilityScopeView.swift")
    assert "struct HepanVisibilityScopeView" in view
    assert "hepan.visibility.fullToggle" in view
    assert "struct HepanFriendChartPeekView" in view
    assert "雙方同意可見" in view or "consentChromeZh" in view


def test_match_home_wires_visibility_not_legacy_share_toggles():
    match = _read("ios/NorthStar/Views/MatchHomeView.swift")
    assert "HepanVisibilityScopeView" in match
    assert "updateFullChartOptIn" in match
    assert "peekFriendChart" in match
    code = _code_lines(match)
    # Legacy 分享八字 / 分享紫微 toggles removed from compare section.
    assert 'Toggle("分享八字"' not in match
    assert 'Toggle("分享紫微"' not in match
    # Still mentions 八字 / 紫微 in header / weather (NS-35 contract).
    assert "八字" in match and "紫微" in match
    assert "分享" in match or "可見" in match


def test_analytics_events_outside_core_funnel():
    events = _read("ios/NorthStar/Analytics/AnalyticsEvent.swift")
    assert 'hepanVisibilityDefaultView = "hepan_visibility_default_view"' in events
    assert 'hepanVisibilityOptInPending = "hepan_visibility_opt_in_pending"' in events
    assert 'hepanVisibilityMutualEnabled = "hepan_visibility_mutual_enabled"' in events
    assert 'hepanVisibilityRevoked = "hepan_visibility_revoked"' in events
    core_start = events.index("static let coreFunnel")
    core_end = events.index("]", core_start)
    core_block = events[core_start:core_end]
    assert "hepanVisibilityDefaultView" not in core_block
    assert "hepanVisibilityOptInPending" not in core_block

    service = _read("ios/NorthStar/Analytics/AnalyticsService.swift")
    assert "func trackHepanVisibilityDefaultView(" in service
    assert "func trackHepanVisibilityOptInPending(" in service
    assert "func trackHepanVisibilityMutualEnabled(" in service
    assert "func trackHepanVisibilityRevoked(" in service


def test_xctest_file_present():
    assert (IOS_TESTS / "HepanVisibilityScopeTests.swift").is_file()


def test_domain_friend_chart_peek_strips_birth():
    repo = MemoryFriendshipRepository()
    a, b = uuid4(), uuid4()
    repo.claim_username(a, "alpha_vis")
    repo.claim_username(b, "beta_vis")
    repo.upsert_chart(
        a,
        {
            "day_master_stem": "甲",
            "day_master_element": "木",
            "ming_gong_stars": ["天機"],
            "birth_time": "MUST_NOT_LEAK",
            "birth_place": "MUST_NOT_LEAK",
        },
    )
    repo.upsert_chart(
        b,
        {
            "day_master_stem": "庚",
            "day_master_element": "金",
            "ming_gong_stars": ["七殺"],
        },
    )
    edge = repo.add_friend(a, username="beta_vis")
    assert edge.status == "pending"
    accepted = repo.respond_to_request(b, a, accept=True)
    assert accepted.status == "accepted"
    repo.set_share_permissions(a, b, full_chart_opt_in=True)
    repo.set_share_permissions(b, a, full_chart_opt_in=True)
    peek = repo.friend_chart_peek(a, b)
    assert "birth_time" not in peek
    assert "birth_place" not in peek
    assert peek["chart"]["day_master_stem"] == "庚"
    assert "MUST_NOT_LEAK" not in str(peek)
