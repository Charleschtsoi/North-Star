"""Entitlements HTTP API — freemium gates + premium_until sync (NS-42)."""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Query

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.entitlements import (
    EntitlementGateResponse,
    EntitlementResponse,
    EntitlementSyncRequest,
)
from app.services.entitlements import (
    CURRENCY,
    MONTHLY_PRICE_DISPLAY,
    MemoryEntitlementRepository,
    feature_allowed,
    get_entitlement_repo,
)

router = APIRouter(prefix="/entitlements", tags=["entitlements"])


def _to_response(repo: MemoryEntitlementRepository, user_id) -> EntitlementResponse:
    snap = repo.snapshot(user_id)
    return EntitlementResponse(
        is_premium=snap.is_premium,
        premium_until=snap.premium_until,
        plan=snap.plan,
        monthly_price_usd=snap.monthly_price_usd,
        monthly_price_display=snap.monthly_price_display,
        currency=CURRENCY,
        free_features=list(snap.free_features),
        premium_features=list(snap.premium_features),
        unlocked_features=list(snap.unlocked_features),
        free_friend_limit=snap.free_friend_limit,
    )


@router.get(
    "",
    response_model=EntitlementResponse,
    summary="Current freemium entitlement snapshot",
)
def get_entitlements(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryEntitlementRepository, Depends(get_entitlement_repo)],
) -> EntitlementResponse:
    return _to_response(repo, user.id)


@router.put(
    "/sync",
    response_model=EntitlementResponse,
    summary="Sync entitlement flag to premium_until (StoreKit arrives in NS-43)",
)
def sync_entitlements(
    body: EntitlementSyncRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryEntitlementRepository, Depends(get_entitlement_repo)],
) -> EntitlementResponse:
    repo.set_premium_until(user.id, body.premium_until)
    repo.sync_friendship_premium(user.id)
    return _to_response(repo, user.id)


@router.get(
    "/gate",
    response_model=EntitlementGateResponse,
    summary="Check whether a named feature is unlocked",
)
def check_feature_gate(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryEntitlementRepository, Depends(get_entitlement_repo)],
    feature: Annotated[str, Query(min_length=2, max_length=64)],
) -> EntitlementGateResponse:
    snap = repo.snapshot(user.id)
    return EntitlementGateResponse(
        feature=feature,
        allowed=feature_allowed(feature, is_premium=snap.is_premium),
        is_premium=snap.is_premium,
        monthly_price_display=MONTHLY_PRICE_DISPLAY,
    )
