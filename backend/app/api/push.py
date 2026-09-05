"""Push notification HTTP API — APNs device registration + preferences (NS-34)."""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.push import (
    DeviceRegistrationRequest,
    DeviceRegistrationResponse,
    PushPreferencesRequest,
    PushPreferencesResponse,
)
from app.services.push_dispatch import MemoryPushDeviceRepository, normalize_timezone

router = APIRouter(prefix="/push", tags=["push"])

_MEMORY_DEVICES = MemoryPushDeviceRepository()


def get_push_device_repo() -> MemoryPushDeviceRepository:
    """Return the in-memory device repo (SQL persistence can replace later)."""
    return _MEMORY_DEVICES


def reset_push_device_repo() -> None:
    """Clear in-memory devices (unit tests)."""
    _MEMORY_DEVICES.clear()


@router.put(
    "/device",
    response_model=DeviceRegistrationResponse,
    summary="Register APNs device token",
)
def register_device(
    body: DeviceRegistrationRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> DeviceRegistrationResponse:
    """Upsert the caller's APNs token + timezone for ~08:00 local delivery."""
    target = repo.upsert(
        user_id=user.id,
        apns_token=body.apns_token.strip(),
        timezone=normalize_timezone(body.timezone),
        environment=body.environment,
        daily_push_enabled=body.daily_push_enabled,
    )
    return DeviceRegistrationResponse(
        ok=True,
        daily_push_enabled=target.daily_push_enabled,
        timezone=target.timezone,
    )


@router.get(
    "/preferences",
    response_model=PushPreferencesResponse,
    summary="Get daily push preferences",
)
def get_preferences(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> PushPreferencesResponse:
    target = repo.get_preferences(user.id)
    if target is None:
        return PushPreferencesResponse(
            daily_push_enabled=False,
            timezone=None,
            has_device_token=False,
        )
    return PushPreferencesResponse(
        daily_push_enabled=target.daily_push_enabled,
        timezone=target.timezone,
        has_device_token=True,
    )


@router.patch(
    "/preferences",
    response_model=PushPreferencesResponse,
    summary="Update daily push opt-in",
)
def patch_preferences(
    body: PushPreferencesRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[MemoryPushDeviceRepository, Depends(get_push_device_repo)],
) -> PushPreferencesResponse:
    target = repo.set_preferences(
        user_id=user.id,
        daily_push_enabled=body.daily_push_enabled,
    )
    if target is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No APNs device registered — call PUT /push/device first",
        )
    return PushPreferencesResponse(
        daily_push_enabled=target.daily_push_enabled,
        timezone=target.timezone,
        has_device_token=True,
    )
