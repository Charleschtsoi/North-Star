"""Pydantic schemas for 命理學堂 glossary (NS-47)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field


SystemKind = Literal["bazi", "ziwei", "guide"]


class GlossaryCategoryDTO(BaseModel):
    """One Explore glossary section (e.g. 十神, 十四主星)."""

    id: str
    title_zh: str
    title_en: str
    system: SystemKind
    summary_zh: str
    summary_en: str
    entry_key: str


class GlossaryGuideDTO(BaseModel):
    """八字 vs 紫微 comparison guide card."""

    id: str
    title_zh: str
    title_en: str
    summary_zh: str
    summary_en: str
    entry_key: str


class GlossaryEntryDTO(BaseModel):
    """Full glossary entry loaded from Markdown on the backend."""

    key: str
    title_zh: str
    body_md: str
    system: SystemKind
    category_id: str | None = None
    source: str = Field(
        default="markdown",
        description="Content source — MD files are editable without app release.",
    )


class GlossaryCatalogResponse(BaseModel):
    """Catalog for Explore 命理學堂 home."""

    version: int
    editable_without_release: bool = True
    categories: list[GlossaryCategoryDTO]
    guides: list[GlossaryGuideDTO]
    entry_count: int


class GlossaryResolveResponse(BaseModel):
    """Resolve a chart-tap term (星/宮/十神…) to a glossary entry key."""

    term: str
    entry_key: str | None
    found: bool
    system_hint: str | None = None
