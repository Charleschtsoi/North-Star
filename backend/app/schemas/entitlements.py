"""Pydantic schemas for freemium entitlements (NS-42) + StoreKit verify (NS-43)."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field, model_validator


class EntitlementResponse(BaseModel):
    """Current free/premium entitlement snapshot for the signed-in user."""

    is_premium: bool = Field(description="True when premium_until is in the future.")
    premium_until: datetime | None = Field(
        default=None,
        description="UTC expiry mirrored from users.premium_until (StoreKit NS-43).",
    )
    plan: str = Field(description="free | premium")
    monthly_price_usd: str = Field(description="Locked list price, e.g. 7.99")
    monthly_price_display: str = Field(description="Soft-paywall copy, e.g. $7.99/mo")
    yearly_price_usd: str = Field(default="59.99", description="Locked yearly list price")
    yearly_price_display: str = Field(
        default="$59.99/yr", description="Yearly paywall copy"
    )
    currency: str = "USD"
    free_features: list[str]
    premium_features: list[str]
    unlocked_features: list[str]
    free_friend_limit: int = 1
    product_monthly: str | None = Field(
        default="app.beichen.premium.monthly",
        description="StoreKit 2 monthly product id",
    )
    product_yearly: str | None = Field(
        default="app.beichen.premium.yearly",
        description="StoreKit 2 yearly product id",
    )


class EntitlementSyncRequest(BaseModel):
    """Client → server entitlement sync.

    Prefer ``POST /entitlements/verify`` (StoreKit 2) for production grants.
    ``client_stub`` remains for pre-billing / offline soft-paywall tests.
    """

    premium_until: datetime | None = Field(
        default=None,
        description="UTC instant when premium access expires; null clears premium.",
    )
    source: str = Field(
        default="client_stub",
        description="client_stub | storekit | admin",
    )


class EntitlementGateResponse(BaseModel):
    """Result of checking a single feature flag."""

    feature: str
    allowed: bool
    is_premium: bool
    monthly_price_display: str


class StoreKitVerifyRequest(BaseModel):
    """StoreKit 2 transaction verification payload (NS-43).

    Send either a compact JWS ``signed_transaction`` (preferred) or a
    structured ``transaction`` object (Sandbox / unit tests).
    """

    signed_transaction: str | None = Field(
        default=None,
        description="StoreKit 2 Transaction JWS (compact serialization).",
    )
    transaction: dict[str, Any] | None = Field(
        default=None,
        description="Decoded transaction fields (productId, expiresDate, …).",
    )

    @model_validator(mode="after")
    def _require_one_payload(self) -> StoreKitVerifyRequest:
        if not self.signed_transaction and self.transaction is None:
            raise ValueError("signed_transaction or transaction is required")
        return self


class StoreKitVerifyResponse(BaseModel):
    """Entitlement snapshot after a successful StoreKit verification."""

    entitlement: EntitlementResponse
    product_id: str
    transaction_id: str
    original_transaction_id: str
    environment: str
    subscription_plan: str = Field(description="monthly | yearly")


class LocalizedPricingResponse(BaseModel):
    """Locked regional price anchors for TW / HK / SG / US (NS-43)."""

    storefront: str
    monthly: dict[str, str]
    yearly: dict[str, str]
