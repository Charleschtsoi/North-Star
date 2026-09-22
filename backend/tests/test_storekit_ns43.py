"""NS-43 — StoreKit 2 subscription ($7.99/mo · $59.99/yr) + server validation.

Acceptance criteria:
  AC1: StoreKit 2 monthly + yearly SKUs at locked prices
  AC2: Server-side receipt / Transaction validation; update premium_until
  AC3: Restore purchases (client + verify path)
  AC4: Localized pricing for TW/HK/SG storefronts
  AC5: Paywall UI matches 水墨 design system
"""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import UUID

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.services.entitlements import (
    YEARLY_PRICE_DISPLAY,
    YEARLY_PRICE_USD,
    get_entitlement_repo,
    reset_entitlement_repo,
)
from app.services.friendships import reset_friendship_repo
from app.services.storekit import (
    LOCALIZED_PRICES,
    MONTHLY_PRICE_DISPLAY,
    MONTHLY_PRICE_USD,
    PRODUCT_MONTHLY,
    PRODUCT_YEARLY,
    StoreKitValidationError,
    encode_mock_jws,
    localized_price,
    verify_transaction,
    verify_transaction_payload,
)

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


def _login(client: TestClient, sub: str = "ns43-user") -> tuple[str, UUID]:
    resp = client.post(
        "/auth/apple",
        json={"identity_token": f"mock.{sub}.{sub}@privaterelay.appleid.com"},
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    return body["access_token"], UUID(body["user"]["id"])


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _future_ms(days: int = 30) -> int:
    return int((datetime.now(timezone.utc) + timedelta(days=days)).timestamp() * 1000)


# --- AC1: locked SKUs + prices ---


class TestLockedSkusAndPrices:
    def test_product_ids_and_usd_prices(self):
        assert PRODUCT_MONTHLY == "app.beichen.premium.monthly"
        assert PRODUCT_YEARLY == "app.beichen.premium.yearly"
        assert MONTHLY_PRICE_USD == "7.99"
        assert MONTHLY_PRICE_DISPLAY == "$7.99/mo"
        assert YEARLY_PRICE_USD == "59.99"
        assert YEARLY_PRICE_DISPLAY == "$59.99/yr"

    def test_entitlement_snapshot_exposes_yearly(self, client: TestClient):
        token, _ = _login(client)
        body = client.get("/entitlements", headers=_auth(token)).json()
        assert body["monthly_price_usd"] == "7.99"
        assert body["yearly_price_usd"] == "59.99"
        assert body["yearly_price_display"] == "$59.99/yr"
        assert body["product_monthly"] == PRODUCT_MONTHLY
        assert body["product_yearly"] == PRODUCT_YEARLY


# --- AC2: server-side validation updates premium_until ---


class TestStoreKitVerify:
    def test_verify_structured_monthly_grants_premium(self, client: TestClient):
        token, user_id = _login(client, sub="ns43-monthly")
        expires = datetime.now(timezone.utc) + timedelta(days=30)
        resp = client.post(
            "/entitlements/verify",
            headers=_auth(token),
            json={
                "transaction": {
                    "productId": PRODUCT_MONTHLY,
                    "transactionId": "txn-m-1",
                    "originalTransactionId": "orig-m-1",
                    "expiresDate": expires.strftime("%Y-%m-%dT%H:%M:%SZ"),
                    "environment": "Sandbox",
                }
            },
        )
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["product_id"] == PRODUCT_MONTHLY
        assert body["subscription_plan"] == "monthly"
        assert body["entitlement"]["is_premium"] is True
        assert body["entitlement"]["plan"] == "premium"
        assert body["entitlement"]["premium_until"] is not None
        assert get_entitlement_repo().get_premium_until(user_id) is not None

    def test_verify_jws_yearly(self, client: TestClient):
        token, _ = _login(client, sub="ns43-yearly")
        jws = encode_mock_jws(
            {
                "productId": PRODUCT_YEARLY,
                "transactionId": "txn-y-1",
                "originalTransactionId": "orig-y-1",
                "expiresDate": _future_ms(365),
                "environment": "Xcode",
            }
        )
        resp = client.post(
            "/entitlements/verify",
            headers=_auth(token),
            json={"signed_transaction": jws},
        )
        assert resp.status_code == 200, resp.text
        body = resp.json()
        assert body["subscription_plan"] == "yearly"
        assert body["entitlement"]["is_premium"] is True

    def test_rejects_unknown_product(self, client: TestClient):
        token, _ = _login(client, sub="ns43-bad-sku")
        resp = client.post(
            "/entitlements/verify",
            headers=_auth(token),
            json={
                "transaction": {
                    "productId": "com.other.sku",
                    "transactionId": "x",
                    "expiresDate": _future_ms(10),
                }
            },
        )
        assert resp.status_code == 400

    def test_rejects_expired(self):
        past = datetime.now(timezone.utc) - timedelta(days=1)
        with pytest.raises(StoreKitValidationError):
            verify_transaction_payload(
                {
                    "product_id": PRODUCT_MONTHLY,
                    "transaction_id": "expired",
                    "expires_date": past,
                }
            )

    def test_requires_auth(self, client: TestClient):
        assert (
            client.post(
                "/entitlements/verify",
                json={"transaction": {"productId": PRODUCT_MONTHLY}},
            ).status_code
            == 401
        )


# --- AC3: restore path = re-verify latest entitlement ---


class TestRestorePath:
    def test_restore_reverify_keeps_premium(self, client: TestClient):
        token, _ = _login(client, sub="ns43-restore")
        payload = {
            "productId": PRODUCT_MONTHLY,
            "transactionId": "txn-restore-1",
            "originalTransactionId": "orig-restore-1",
            "expiresDate": _future_ms(20),
            "environment": "Sandbox",
        }
        first = client.post(
            "/entitlements/verify",
            headers=_auth(token),
            json={"transaction": payload},
        )
        assert first.status_code == 200
        # Restore = client resubmits current entitlements to /verify
        second = client.post(
            "/entitlements/verify",
            headers=_auth(token),
            json={"transaction": payload},
        )
        assert second.status_code == 200
        assert second.json()["entitlement"]["is_premium"] is True


# --- AC4: TW / HK / SG localized pricing ---


class TestLocalizedPricing:
    def test_storefront_table_covers_tw_hk_sg(self):
        for sf in ("TW", "HK", "SG", "US"):
            assert sf in LOCALIZED_PRICES
            m = localized_price(sf, "monthly")
            y = localized_price(sf, "yearly")
            assert m["currency"] and m["display"]
            assert y["currency"] and y["display"]

    def test_pricing_endpoint(self, client: TestClient):
        for sf in ("TW", "HK", "SG"):
            resp = client.get(f"/entitlements/pricing/{sf}")
            assert resp.status_code == 200, resp.text
            body = resp.json()
            assert body["storefront"] == sf
            assert "display" in body["monthly"]
            assert "display" in body["yearly"]
        assert client.get("/entitlements/pricing/XX").status_code == 404

    def test_tw_display_uses_ntd_style(self):
        assert "NT$" in localized_price("TW", "monthly")["display"]
        assert "HK$" in localized_price("HK", "monthly")["display"]
        assert "S$" in localized_price("SG", "monthly")["display"]


# --- AC5: 水墨 paywall + iOS StoreKit wiring smoke ---


class TestIOSStoreKitContracts:
    def test_subscription_catalog_locked_skus(self):
        catalog = (IOS / "Models" / "SubscriptionCatalog.swift").read_text(
            encoding="utf-8"
        )
        assert PRODUCT_MONTHLY in catalog
        assert PRODUCT_YEARLY in catalog
        assert "7.99" in catalog
        assert "59.99" in catalog
        assert "TW" in catalog and "HK" in catalog and "SG" in catalog

    def test_storekit_manager_purchase_and_restore(self):
        mgr = (IOS / "Services" / "StoreKitSubscriptionManager.swift").read_text(
            encoding="utf-8"
        )
        assert "StoreKit" in mgr
        assert "restorePurchases" in mgr or "AppStore.sync" in mgr
        assert "Product.purchase" in mgr or "purchase(" in mgr
        assert "/entitlements/verify" in mgr or "verifyStoreKit" in mgr

    def test_paywall_shui_mo_tokens_and_skus(self):
        paywall = (IOS / "Views" / "SoftPaywallView.swift").read_text(encoding="utf-8")
        assert "InkWashBackground" in paywall
        assert "northStarGold" in paywall or "NorthStarGold" in paywall
        assert "restore" in paywall.lower() or "恢復購買" in paywall
        assert "年" in paywall or "yearly" in paywall.lower() or "59.99" in paywall

    def test_storekit_config_file(self):
        storekit = IOS / "Config" / "NorthStar.storekit"
        assert storekit.is_file()
        text = storekit.read_text(encoding="utf-8")
        assert PRODUCT_MONTHLY in text
        assert PRODUCT_YEARLY in text
        assert "7.99" in text
        assert "59.99" in text

    def test_unit_tests_exist(self):
        tests = (IOS_TESTS / "StoreKitSubscriptionTests.swift").read_text(
            encoding="utf-8"
        )
        assert "NS-43" in tests or "StoreKit" in tests
        assert "7.99" in tests
        assert "恢復" in tests or "restore" in tests.lower()

    def test_verify_helper_roundtrip(self):
        verified = verify_transaction(
            transaction={
                "product_id": PRODUCT_YEARLY,
                "transaction_id": "t1",
                "expires_date": _future_ms(100),
            }
        )
        assert verified.plan == "yearly"
        assert verified.premium_until > datetime.now(timezone.utc)
