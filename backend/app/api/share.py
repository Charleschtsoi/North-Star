"""Share-card HTTP API (NS-46) — dark IG Stories cards → S3.

POST /share/cards — generate + store PNG (9:16), return CDN URL.
GET  /share/assets/{path} — serve local-fallback assets in dev.
"""

from __future__ import annotations

from pathlib import Path
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.responses import FileResponse, Response

from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.config import get_settings
from app.schemas.share import ShareCardRequest, ShareCardResponse
from app.services.share_card import (
    ShareCardCompositionError,
    ShareCardPIIError,
    build_payload,
    generate_and_store_share_card,
)

router = APIRouter(prefix="/share", tags=["share"])


@router.post(
    "/cards",
    response_model=ShareCardResponse,
    summary="Generate dark IG Stories share card (S3)",
    description=(
        "Renders a 9:16 dark 水墨 share card and uploads to the share-assets "
        "bucket (S3) or local fallback. Only chosen display_name may appear "
        "as personal identity — no birth date, city, email, or phone."
    ),
)
def post_share_card(
    body: ShareCardRequest,
    user: Annotated[AuthUser, Depends(require_user)],
) -> ShareCardResponse:
    """Create a shareable Stories card for the authenticated user."""
    try:
        payload = build_payload(
            display_name=body.display_name,
            headline=body.headline,
            body=body.body,
            identity_line=body.identity_line,
            card_kind=body.card_kind,
            weather_label=body.weather_label or None,
            forbidden_extra=body.extra,
        )
    except ShareCardPIIError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={"code": "share_card_pii_rejected", "message": str(exc)},
        ) from exc
    except ShareCardCompositionError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={"code": "share_card_composition_rejected", "message": str(exc)},
        ) from exc

    result = generate_and_store_share_card(
        payload,
        user_key=str(user.id),
    )
    return ShareCardResponse(**result.to_dict())


@router.get(
    "/assets/{asset_path:path}",
    summary="Serve locally stored share-card assets (dev fallback)",
    include_in_schema=False,
)
def get_local_share_asset(asset_path: str) -> Response:
    """Read PNG from local share-assets dir when S3 is not configured."""
    settings = get_settings()
    local_dir = (getattr(settings, "share_local_dir", "") or "").strip()
    if not local_dir:
        # Default mirrors get_share_storage()
        import os

        local_dir = str(Path(os.getenv("TMPDIR", "/tmp")) / "northstar-share-assets")

    root = Path(local_dir).resolve()
    target = (root / asset_path).resolve()
    if not str(target).startswith(str(root)) or not target.is_file():
        raise HTTPException(status_code=404, detail="Asset not found")
    return FileResponse(target, media_type="image/png")
