"""Entitlements HTTP API — freemium gates + StoreKit 2 verify (NS-42 / NS-43)."""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.entitlements import (
    EntitlementGateResponse,
    EntitlementResponse,
    EntitlementSyncRequest,
    LocalizedPricingResponse,
    StoreKitVerifyRequest,
    StoreKitVerifyResponse,
)
from app.services.entitlements import (
    CURRENCY,
    MONTHLY_PRICE_DISPLAY,
    MemoryEntitlementRepository,
    feature_allowed,
    get_entitlement_repo,
)
from app.services.storekit import (
    LOCALIZED_PRICES,
    StoreKitValidationError,
    localized_price,
    verify_transaction,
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
        yearly_price_usd=snap.yearly_price_usd,
        yearly_price_display=snap.yearly_price_display,
        currency=CURRENCY,
        free_features=list(snap.free_features),
        premium_features=list(snap.premium_features),
        unlocked_features=list(snap.unlocked_features),
        free_friend_limit=snap.free_friend_limit,
        product_monthly=snap.product_monthly,
        product_yearly=snap.product_yearly,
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
    summary="Sync entitlement flag to premium_until (legacy / stub; prefer /verify)",
)
def sync_entitlements(
    body: EntitlementSyncRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryEntitlementRepository, Depends(get_entitlement_repo)],
) -> EntitlementResponse:
    repo.set_premium_until(user.id, body.premium_until)
    repo.sync_friendship_premium(user.id)
    return _to_response(repo, user.id)


@router.post(
    "/verify",
    response_model=StoreKitVerifyResponse,
    summary="Validate StoreKit 2 transaction and update premium_until (NS-43)",
)
def verify_storekit_transaction(
    body: StoreKitVerifyRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryEntitlementRepository, Depends(get_entitlement_repo)],
) -> StoreKitVerifyResponse:
    try:
        verified = verify_transaction(
            signed_transaction=body.signed_transaction,
            transaction=body.transaction,
        )
    except StoreKitValidationError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc

    repo.set_premium_until(user.id, verified.premium_until)
    repo.sync_friendship_premium(user.id)
    return StoreKitVerifyResponse(
        entitlement=_to_response(repo, user.id),
        product_id=verified.product_id,
        transaction_id=verified.transaction_id,
        original_transaction_id=verified.original_transaction_id,
        environment=verified.environment,
        subscription_plan=verified.plan,
    )


@router.get(
    "/pricing/{storefront}",
    response_model=LocalizedPricingResponse,
    summary="Localized locked pricing for TW/HK/SG/US storefronts (NS-43)",
)
def get_localized_pricing(storefront: str) -> LocalizedPricingResponse:
    key = storefront.upper()
    if key not in LOCALIZED_PRICES:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"unsupported storefront: {storefront}",
        )
    return LocalizedPricingResponse(
        storefront=key,
        monthly=localized_price(key, "monthly"),
        yearly=localized_price(key, "yearly"),
    )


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
