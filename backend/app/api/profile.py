"""Profile settings HTTP API (NS-37 / NS-48)."""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.profile import ProfileSettingsResponse, ProfileSettingsUpdateRequest
from app.services.profile_settings import (
    MemoryProfileSettingsRepository,
    get_profile_settings_repo,
)
from engine.ziwei.sihua import ZiWeiSiHuaError

router = APIRouter(prefix="/profile", tags=["profile"])


def _to_response(settings) -> ProfileSettingsResponse:
    return ProfileSettingsResponse(
        locale=settings.locale,
        appearance=settings.appearance,
        sihua_school=settings.sihua_school,  # type: ignore[arg-type]
        sihua_custom_table=settings.sihua_custom_table,
    )


@router.get(
    "/settings",
    response_model=ProfileSettingsResponse,
    summary="Get profile preferences including 四化派別 (NS-48)",
)
def get_settings(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[
        MemoryProfileSettingsRepository, Depends(get_profile_settings_repo)
    ],
) -> ProfileSettingsResponse:
    return _to_response(repo.get(user.id))


@router.patch(
    "/settings",
    response_model=ProfileSettingsResponse,
    summary="Update profile preferences including 四化派別 (NS-48)",
)
def patch_settings(
    body: ProfileSettingsUpdateRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[
        MemoryProfileSettingsRepository, Depends(get_profile_settings_repo)
    ],
) -> ProfileSettingsResponse:
    try:
        # Explicit null for custom table clears it when school leaves custom.
        clear_custom = (
            body.sihua_school is not None
            and body.sihua_school != "custom"
            and body.sihua_custom_table is None
        )
        settings = repo.upsert(
            user.id,
            locale=body.locale,
            appearance=body.appearance,
            sihua_school=body.sihua_school,
            sihua_custom_table=body.sihua_custom_table,
            clear_custom_table=clear_custom,
        )
    except ZiWeiSiHuaError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
    return _to_response(settings)
