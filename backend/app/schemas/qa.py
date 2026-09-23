"""Pydantic schemas for Explore conversational AI Q&A (NS-44)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class ChartFactsPayload(BaseModel):
    """Dual-system natal facts the answer must cite (八字 and/or 紫微)."""

    model_config = ConfigDict(extra="forbid")

    day_master: str | None = Field(default=None, description="日主, e.g. 壬水")
    pillars_summary: str | None = Field(
        default=None, description="八字四柱 summary string"
    )
    shishen: str | None = Field(default=None, description="十神 focus")
    ming_gong_stars: str | None = Field(
        default=None, description="命宮主星 joined, e.g. 紫微天府"
    )
    palace_focus: str | None = Field(default=None, description="Focus 宮位")
    star_focus: str | None = Field(default=None, description="Focus 星曜")
    dual_identity: str | None = Field(
        default=None, description="雙盤 identity e.g. 壬水 · 紫微天府"
    )


class CitationPayload(BaseModel):
    """A chart fact referenced in the answer."""

    model_config = ConfigDict(extra="forbid")

    system: Literal["bazi", "ziwei", "dual"]
    label: str
    value: str


class QARequest(BaseModel):
    """Request body for POST /ai/qa."""

    model_config = ConfigDict(extra="forbid")

    question: str = Field(..., min_length=1, max_length=500)
    chart_facts: ChartFactsPayload = Field(default_factory=ChartFactsPayload)
    locale: Literal["zh-TW", "en"] = "zh-TW"
    conversation_id: str | None = Field(
        default=None, description="Optional client session id"
    )


class QAQuotaResponse(BaseModel):
    """Free / premium Q&A allowance."""

    model_config = ConfigDict(extra="forbid")

    is_premium: bool
    limit: int | None = None
    used: int = 0
    remaining: int | None = None
    resets_on: str


class QAResponse(BaseModel):
    """Conversational answer with chart citations + safety/RAG metadata."""

    model_config = ConfigDict(extra="forbid")

    answer: str
    answer_zh: str
    answer_en: str
    citations: list[CitationPayload]
    systems_cited: list[Literal["bazi", "ziwei"]]
    rag_chunk_ids: list[str]
    safety_passed: bool
    grounded: bool
    quota: QAQuotaResponse
    prompt_excerpt: str
    conversation_id: str | None = None
