"""命理學堂 glossary HTTP API (NS-47)."""

from __future__ import annotations

from fastapi import APIRouter, HTTPException, Query, status

from app.schemas.glossary import (
    GlossaryCatalogResponse,
    GlossaryEntryDTO,
    GlossaryResolveResponse,
)
from app.services import glossary as glossary_service

router = APIRouter(prefix="/glossary", tags=["glossary"])


@router.get(
    "",
    response_model=GlossaryCatalogResponse,
    summary="命理學堂 catalog",
    description="Categories (干支/十神/…) plus 八字 vs 紫微 comparison guide.",
)
def get_catalog() -> GlossaryCatalogResponse:
    return glossary_service.build_catalog()


@router.get(
    "/entries/{entry_key:path}",
    response_model=GlossaryEntryDTO,
    summary="Glossary entry by key",
)
def get_entry(entry_key: str) -> GlossaryEntryDTO:
    """Return Markdown body for a stable glossary key."""
    entry = glossary_service.get_entry(entry_key)
    if entry is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"glossary entry not found: {entry_key}",
        )
    return entry


@router.get(
    "/resolve",
    response_model=GlossaryResolveResponse,
    summary="Resolve chart-tap term to glossary key",
)
def resolve_term(
    term: str = Query(..., min_length=1, description="Chart label, e.g. 紫微 / 命宮 / 正財"),
    system: str | None = Query(
        None,
        description="Optional system hint: bazi | ziwei",
    ),
) -> GlossaryResolveResponse:
    """Used by chart tap sheets to deep-link into 命理學堂."""
    return glossary_service.resolve_term(term, system_hint=system)
