"""Pydantic schemas for AI star/palace interpretation cards (NS-38)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class InterpretationRequest(BaseModel):
    """Request body for POST /ai/interpret."""

    model_config = ConfigDict(extra="forbid")

    target: Literal["star", "palace"]
    star_name_zh: str | None = Field(default=None, description="星曜 name (required for star)")
    palace_name_zh: str = Field(..., min_length=1, description="宮位 name, e.g. 命宮")
    palace_branch_zh: str = Field(..., min_length=1, description="地支, e.g. 午")
    brightness_zh: str | None = Field(default=None, description="亮度 廟/旺/…/陷")
    sihua_kind_zh: str | None = Field(default=None, description="四化 祿/權/科/忌")
    stars_summary: str | None = Field(
        default=None, description="Comma-joined stars for palace cards"
    )
    locale: Literal["zh-TW", "en"] = "zh-TW"


class InterpretationResponse(BaseModel):
    """Bilingual-ready interpretation card."""

    model_config = ConfigDict(extra="forbid")

    target: Literal["star", "palace"]
    text: str = Field(..., description="Primary locale text for the bottom sheet")
    text_zh: str
    text_en: str
    cached: bool
    safety_passed: bool
    prompt_excerpt: str = Field(
        ..., description="Truncated rendered prompt proving context injection"
    )
