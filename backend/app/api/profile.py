"""Profile settings HTTP API (NS-37)."""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.profile import ProfileSettingsResponse, ProfileSettingsUpdateRequest
from app.services.profile_settings import (
    MemoryProfileSettingsRepository,
    get_profile_settings_repo,
)

router = APIRouter(prefix="/profile", tags=["profile"])


@router.get(
    "/settings",
    response_model=ProfileSettingsResponse,
    summary="Get profile locale + appearance preferences",
)
def get_settings(
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[
        MemoryProfileSettingsRepository, Depends(get_profile_settings_repo)
    ],
) -> ProfileSettingsResponse:
    settings = repo.get(user.id)
    return ProfileSettingsResponse(locale=settings.locale, appearance=settings.appearance)


@router.patch(
    "/settings",
    response_model=ProfileSettingsResponse,
    summary="Update profile locale + appearance preferences",
)
def patch_settings(
    body: ProfileSettingsUpdateRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    repo: Annotated[
        MemoryProfileSettingsRepository, Depends(get_profile_settings_repo)
    ],
) -> ProfileSettingsResponse:
    settings = repo.upsert(
        user.id,
        locale=body.locale,
        appearance=body.appearance,
    )
    return ProfileSettingsResponse(locale=settings.locale, appearance=settings.appearance)
