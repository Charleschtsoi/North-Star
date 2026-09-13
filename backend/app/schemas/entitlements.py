"""Pydantic schemas for freemium entitlements (NS-42)."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, Field


class EntitlementResponse(BaseModel):
    """Current free/premium entitlement snapshot for the signed-in user."""

    is_premium: bool = Field(description="True when premium_until is in the future.")
    premium_until: datetime | None = Field(
        default=None,
        description="UTC expiry mirrored from users.premium_until (billing sync in NS-43).",
    )
    plan: str = Field(description="free | premium")
    monthly_price_usd: str = Field(description="Locked list price, e.g. 7.99")
    monthly_price_display: str = Field(description="Soft-paywall copy, e.g. $7.99/mo")
    currency: str = "USD"
    free_features: list[str]
    premium_features: list[str]
    unlocked_features: list[str]
    free_friend_limit: int = 1


class EntitlementSyncRequest(BaseModel):
    """Client → server entitlement sync (StoreKit receipt validation arrives in NS-43).

    Until billing ships, the client may push a ``premium_until`` timestamp so
    the soft-paywall state stays consistent across devices / reinstalls.
    """

    premium_until: datetime | None = Field(
        default=None,
        description="UTC instant when premium access expires; null clears premium.",
    )
    source: str = Field(
        default="client_stub",
        description="client_stub | storekit (NS-43) | admin",
    )


class EntitlementGateResponse(BaseModel):
    """Result of checking a single feature flag."""

    feature: str
    allowed: bool
    is_premium: bool
    monthly_price_display: str
