"""Freemium entitlements — free vs premium feature gates (NS-42).

Maps product Spec §6 / NS-42 acceptance criteria onto a single
``premium_until`` timestamp. StoreKit 2 billing (NS-43) writes this
field via ``POST /entitlements/verify``. Dual 本命盤 (八字 + 紫微) stays free.
"""

from __future__ import annotations

import threading
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Iterable
from uuid import UUID

# timedelta used by grant_premium_days

# Locked product prices (Product Spec §6 / NS-42 + NS-43 StoreKit SKUs).
MONTHLY_PRICE_USD = "7.99"
MONTHLY_PRICE_DISPLAY = f"${MONTHLY_PRICE_USD}/mo"
YEARLY_PRICE_USD = "59.99"
YEARLY_PRICE_DISPLAY = f"${YEARLY_PRICE_USD}/yr"
CURRENCY = "USD"
PRODUCT_MONTHLY = "app.beichen.premium.monthly"
PRODUCT_YEARLY = "app.beichen.premium.yearly"

# Free tier — always available (launch must-have dual natal).
FREE_FEATURES: tuple[str, ...] = (
    "natal_bazi",  # 八字本命盤
    "natal_ziwei",  # 紫微本命盤
    "daily_card",  # 每日卡片
    "friend_compare_1",  # 1 friend 合盤
    "summaries",  # 摘要 / identity card
)

# Premium gates (soft-paywalled).
PREMIUM_FEATURES: tuple[str, ...] = (
    "full_timelines",  # 大運 / 大限 / 流年 full drill-down
    "unlimited_friends",  # >1 friend comparisons
    "deep_ai",  # deep AI Q&A / long-form
    "sihua_overlays",  # 大限/流年 四化 overlays (生年四化 stays free)
    "cross_analysis",  # 八字 × 紫微 cross-analysis
    "gonggan_sihua",  # 宮干四化 advanced overlay (NS-49)
)

FREE_FRIEND_LIMIT = 1


@dataclass(frozen=True, slots=True)
class EntitlementSnapshot:
    """Resolved entitlement state for one user."""

    is_premium: bool
    premium_until: datetime | None
    plan: str  # "free" | "premium"
    monthly_price_usd: str
    monthly_price_display: str
    yearly_price_usd: str
    yearly_price_display: str
    free_features: tuple[str, ...]
    premium_features: tuple[str, ...]
    unlocked_features: tuple[str, ...]
    free_friend_limit: int
    product_monthly: str = PRODUCT_MONTHLY
    product_yearly: str = PRODUCT_YEARLY


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def is_premium_active(premium_until: datetime | None, *, now: datetime | None = None) -> bool:
    """Return True when ``premium_until`` is in the future (timezone-aware)."""
    if premium_until is None:
        return False
    current = now or _utcnow()
    until = premium_until
    if until.tzinfo is None:
        until = until.replace(tzinfo=timezone.utc)
    if current.tzinfo is None:
        current = current.replace(tzinfo=timezone.utc)
    return until > current


def unlocked_features_for(is_premium: bool) -> tuple[str, ...]:
    if is_premium:
        return FREE_FEATURES + PREMIUM_FEATURES
    return FREE_FEATURES


def feature_allowed(feature: str, *, is_premium: bool) -> bool:
    """Check a single feature flag against the free/premium matrix."""
    if feature in FREE_FEATURES:
        return True
    if feature in PREMIUM_FEATURES:
        return is_premium
    return False


def build_snapshot(
    premium_until: datetime | None,
    *,
    now: datetime | None = None,
) -> EntitlementSnapshot:
    premium = is_premium_active(premium_until, now=now)
    return EntitlementSnapshot(
        is_premium=premium,
        premium_until=premium_until,
        plan="premium" if premium else "free",
        monthly_price_usd=MONTHLY_PRICE_USD,
        monthly_price_display=MONTHLY_PRICE_DISPLAY,
        yearly_price_usd=YEARLY_PRICE_USD,
        yearly_price_display=YEARLY_PRICE_DISPLAY,
        free_features=FREE_FEATURES,
        premium_features=PREMIUM_FEATURES,
        unlocked_features=unlocked_features_for(premium),
        free_friend_limit=FREE_FRIEND_LIMIT,
        product_monthly=PRODUCT_MONTHLY,
        product_yearly=PRODUCT_YEARLY,
    )


class MemoryEntitlementRepository:
    """Thread-safe ``user_id → premium_until`` map (mirrors DB column).

    SQLAlchemy ``User.premium_until`` is the durable field; this memory
    store keeps API tests and local runs independent of Postgres.
    """

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._until: dict[UUID, datetime | None] = {}

    def clear(self) -> None:
        with self._lock:
            self._until.clear()

    def get_premium_until(self, user_id: UUID) -> datetime | None:
        with self._lock:
            return self._until.get(user_id)

    def set_premium_until(
        self, user_id: UUID, premium_until: datetime | None
    ) -> datetime | None:
        with self._lock:
            if premium_until is not None and premium_until.tzinfo is None:
                premium_until = premium_until.replace(tzinfo=timezone.utc)
            self._until[user_id] = premium_until
            return premium_until

    def grant_premium_days(self, user_id: UUID, days: int = 30) -> datetime:
        """Dev / pre-StoreKit helper — grant premium for ``days`` from now."""
        until = _utcnow() + timedelta(days=max(1, days))
        self.set_premium_until(user_id, until)
        return until

    def snapshot(self, user_id: UUID, *, now: datetime | None = None) -> EntitlementSnapshot:
        return build_snapshot(self.get_premium_until(user_id), now=now)

    def sync_friendship_premium(self, user_id: UUID) -> bool:
        """Push entitlement into the friendships free-limit gate.

        No-ops when the user has not claimed a 合盤 username yet.
        """
        from app.services.friendships import FriendshipError, get_friendship_repo

        snap = self.snapshot(user_id)
        repo = get_friendship_repo()
        if not hasattr(repo, "set_premium"):
            return snap.is_premium
        try:
            repo.set_premium(user_id, snap.is_premium)
        except FriendshipError:
            # Username not claimed yet — entitlement still stored on this repo.
            pass
        return snap.is_premium


_REPO = MemoryEntitlementRepository()


def get_entitlement_repo() -> MemoryEntitlementRepository:
    return _REPO


def reset_entitlement_repo() -> None:
    _REPO.clear()


def assert_features_cover_acceptance(features: Iterable[str] | None = None) -> None:
    """Sanity helper for tests — every gated AC feature is named."""
    required = set(FREE_FEATURES) | set(PREMIUM_FEATURES)
    if features is not None:
        assert set(features) == required
    assert "natal_bazi" in FREE_FEATURES and "natal_ziwei" in FREE_FEATURES
    assert "full_timelines" in PREMIUM_FEATURES
    assert "unlimited_friends" in PREMIUM_FEATURES
    assert "deep_ai" in PREMIUM_FEATURES
    assert "sihua_overlays" in PREMIUM_FEATURES
    assert "cross_analysis" in PREMIUM_FEATURES
    assert "gonggan_sihua" in PREMIUM_FEATURES


__all__ = [
    "CURRENCY",
    "FREE_FEATURES",
    "FREE_FRIEND_LIMIT",
    "MONTHLY_PRICE_DISPLAY",
    "MONTHLY_PRICE_USD",
    "PREMIUM_FEATURES",
    "PRODUCT_MONTHLY",
    "PRODUCT_YEARLY",
    "YEARLY_PRICE_DISPLAY",
    "YEARLY_PRICE_USD",
    "EntitlementSnapshot",
    "MemoryEntitlementRepository",
    "assert_features_cover_acceptance",
    "build_snapshot",
    "feature_allowed",
    "get_entitlement_repo",
    "is_premium_active",
    "reset_entitlement_repo",
    "unlocked_features_for",
]
