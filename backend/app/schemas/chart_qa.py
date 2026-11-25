"""Pydantic schemas for finite Explore 「問問你的盤」 (NS-120)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class ChartQAFactsPayload(BaseModel):
    """Natal facts the answer must cite (八字 and/or 紫微)."""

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


class ChartQACitationPayload(BaseModel):
    """A chart fact referenced in the answer."""

    model_config = ConfigDict(extra="forbid")

    system: Literal["bazi", "ziwei", "dual"]
    label: str
    value: str


class ChartQARequest(BaseModel):
    """Request body for POST /ai/chart-qa."""

    model_config = ConfigDict(extra="forbid")

    question: str = Field(..., min_length=1, max_length=400)
    chart_facts: ChartQAFactsPayload = Field(default_factory=ChartQAFactsPayload)
    locale: Literal["zh-TW", "en"] = "zh-TW"
    entry_id: str = Field(
        ...,
        min_length=1,
        max_length=120,
        description="Stable entry point id (lesson / palace / chip)",
    )
    entry_kind: Literal["explore_lesson", "chart_tap", "term_chip"] = "explore_lesson"
    turn_index: int = Field(
        ...,
        ge=1,
        le=3,
        description="1-based turn within this entry (max 3)",
    )
    context_key: str | None = Field(
        default=None,
        description="Optional glossary / module key for topic telemetry",
    )
    prefer_offline: bool = Field(
        default=False,
        description="Force canned educational fallback (offline / AI unavailable)",
    )


class ChartQAQuotaResponse(BaseModel):
    """Free / premium finite chart Q&A allowance."""

    model_config = ConfigDict(extra="forbid")

    is_premium: bool
    limit: int
    used: int = 0
    remaining: int
    resets_on: str


class ChartQAResponse(BaseModel):
    """Finite chart-grounded answer with citations + session state."""

    model_config = ConfigDict(extra="forbid")

    answer: str
    answer_zh: str
    answer_en: str
    citations: list[ChartQACitationPayload]
    systems_cited: list[Literal["bazi", "ziwei"]]
    grounded: bool
    safety_passed: bool
    offline: bool
    session_done: bool
    turns_remaining: int
    close_message_zh: str | None = None
    close_message_en: str | None = None
    explore_lesson_hint: str | None = None
    topic: str
    word_count: int
    quota: ChartQAQuotaResponse
    entry_id: str
    turn_index: int
