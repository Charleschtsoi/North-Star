"""NS-42 — Freemium entitlements + $7.99/mo soft paywall.

Acceptance criteria:
  AC1: Free — basic dual 本命盤 (八字 + 紫微), daily card, 1 friend, summaries
  AC2: Premium gates — full timelines, unlimited friends, deep AI, 四化 overlays, cross-analysis
  AC3: Soft paywall UI showing $7.99/mo (billing ships in NS-43)
  AC4: Entitlement flag synced to backend premium_until
  AC5: Dual-system 本命盤 remains free (launch must-have)
"""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import UUID

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.services.entitlements import (
    FREE_FEATURES,
    FREE_FRIEND_LIMIT,
    MONTHLY_PRICE_DISPLAY,
    MONTHLY_PRICE_USD,
    PREMIUM_FEATURES,
    assert_features_cover_acceptance,
    build_snapshot,
    feature_allowed,
    get_entitlement_repo,
    is_premium_active,
    reset_entitlement_repo,
)
from app.services.friendships import get_friendship_repo, reset_friendship_repo

REPO_ROOT = Path(__file__).resolve().parents[2]
IOS = REPO_ROOT / "ios" / "NorthStar"
IOS_TESTS = REPO_ROOT / "ios" / "NorthStarTests"


@pytest.fixture(autouse=True)
def _reset_repos():
    reset_entitlement_repo()
    reset_friendship_repo()
    yield
    reset_entitlement_repo()
    reset_friendship_repo()


@pytest.fixture
def client() -> TestClient:
    return TestClient(create_app())


def _login(client: TestClient, sub: str = "ns42-user") -> tuple[str, UUID]:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.{sub}@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    return body["access_token"], UUID(body["user"]["id"])


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


class TestEntitlementMatrix:
    def test_acceptance_feature_catalog(self):
        assert_features_cover_acceptance()
        assert FREE_FRIEND_LIMIT == 1
        assert MONTHLY_PRICE_USD == "7.99"
        assert MONTHLY_PRICE_DISPLAY == "$7.99/mo"

    def test_free_includes_dual_natal_daily_friend_summaries(self):
        for feat in (
            "natal_bazi",
            "natal_ziwei",
            "daily_card",
            "friend_compare_1",
            "summaries",
        ):
            assert feat in FREE_FEATURES
            assert feature_allowed(feat, is_premium=False)

    def test_premium_gates_listed_features(self):
        for feat in (
            "full_timelines",
            "unlimited_friends",
            "deep_ai",
            "sihua_overlays",
            "cross_analysis",
            "gonggan_sihua",
        ):
            assert feat in PREMIUM_FEATURES
            assert not feature_allowed(feat, is_premium=False)
            assert feature_allowed(feat, is_premium=True)

    def test_premium_until_in_future_unlocks(self):
        until = datetime.now(timezone.utc) + timedelta(days=10)
        assert is_premium_active(until)
        snap = build_snapshot(until)
        assert snap.is_premium is True
        assert snap.plan == "premium"
        assert "full_timelines" in snap.unlocked_features

    def test_expired_premium_until_is_free(self):
        until = datetime.now(timezone.utc) - timedelta(hours=1)
        assert not is_premium_active(until)
        snap = build_snapshot(until)
        assert snap.is_premium is False
        assert snap.plan == "free"
        assert "deep_ai" not in snap.unlocked_features


class TestEntitlementsAPI:
    def test_default_snapshot_is_free(self, client: TestClient):
        token, _ = _login(client)
        resp = client.get("/entitlements", headers=_auth(token))
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["is_premium"] is False
        assert body["plan"] == "free"
        assert body["premium_until"] is None
        assert body["monthly_price_usd"] == "7.99"
        assert body["monthly_price_display"] == "$7.99/mo"
        assert body["free_friend_limit"] == 1
        assert "natal_bazi" in body["free_features"]
        assert "natal_ziwei" in body["free_features"]
        assert "full_timelines" in body["premium_features"]
        assert "sihua_overlays" in body["premium_features"]
        assert "cross_analysis" in body["premium_features"]

    def test_sync_premium_until_and_clear(self, client: TestClient):
        token, user_id = _login(client, sub="ns42-sync")
        until = (datetime.now(timezone.utc) + timedelta(days=30)).strftime(
            "%Y-%m-%dT%H:%M:%SZ"
        )
        synced = client.put(
            "/entitlements/sync",
            headers=_auth(token),
            json={"premium_until": until, "source": "client_stub"},
        )
        assert synced.status_code == 200, synced.text
        body = synced.json()
        assert body["is_premium"] is True
        assert body["plan"] == "premium"
        assert body["premium_until"] is not None

        # Claim username so friendship premium flag can stick.
        friends = get_friendship_repo()
        friends.claim_username(user_id, "ns42sync", display_name="NS42")
        get_entitlement_repo().sync_friendship_premium(user_id)
        assert friends.get_profile(user_id).is_premium is True

        cleared = client.put(
            "/entitlements/sync",
            headers=_auth(token),
            json={"premium_until": None, "source": "client_stub"},
        )
        assert cleared.status_code == 200
        assert cleared.json()["is_premium"] is False
        assert cleared.json()["plan"] == "free"
        assert get_entitlement_repo().get_premium_until(user_id) is None

    def test_feature_gate_endpoint(self, client: TestClient):
        token, _ = _login(client, sub="ns42-gate")
        free_gate = client.get(
            "/entitlements/gate",
            headers=_auth(token),
            params={"feature": "natal_bazi"},
        )
        assert free_gate.status_code == 200
        assert free_gate.json()["allowed"] is True

        locked = client.get(
            "/entitlements/gate",
            headers=_auth(token),
            params={"feature": "deep_ai"},
        )
        assert locked.status_code == 200
        assert locked.json()["allowed"] is False
        assert locked.json()["monthly_price_display"] == "$7.99/mo"

    def test_requires_auth(self, client: TestClient):
        assert client.get("/entitlements").status_code == 401
        assert (
            client.put(
                "/entitlements/sync", json={"premium_until": None}
            ).status_code
            == 401
        )


class TestEntitlementsIOSContracts:
    def test_soft_paywall_shows_price(self):
        paywall = (IOS / "Views" / "SoftPaywallView.swift").read_text(encoding="utf-8")
        assert "7.99" in paywall
        assert "SoftPaywallView" in paywall

    def test_entitlement_store_syncs_premium_until(self):
        store = (IOS / "Services" / "EntitlementStore.swift").read_text(encoding="utf-8")
        assert "premiumUntil" in store
        assert "EntitlementStore" in store
        assert "isPremium" in store

    def test_dto_decodes_monthly_price(self):
        dto = (IOS / "Models" / "EntitlementDTOs.swift").read_text(encoding="utf-8")
        assert "monthlyPriceDisplay" in dto
        assert "premiumUntil" in dto

    def test_profile_surfaces_paywall_entry(self):
        profile = (IOS / "Views" / "ProfileView.swift").read_text(encoding="utf-8")
        assert "SoftPaywallView" in profile

    def test_timeline_gate_keeps_natal_free(self):
        bazi = (IOS / "Views" / "BaZiInteractiveChartView.swift").read_text(
            encoding="utf-8"
        )
        assert "四柱" in bazi or "fourPillars" in bazi
        assert "SoftPaywallView" in bazi or "isPremium" in bazi

    def test_match_home_mentions_friend_limit_or_paywall(self):
        match = (IOS / "Views" / "MatchHomeView.swift").read_text(encoding="utf-8")
        assert "SoftPaywallView" in match or "一位朋友" in match or "isPremium" in match

    def test_unit_tests_exist(self):
        tests = (IOS_TESTS / "EntitlementTests.swift").read_text(encoding="utf-8")
        assert "7.99" in tests
        assert "Entitlement" in tests
