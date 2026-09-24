"""Pydantic schemas for 雙盤 cross-analysis AI reports (NS-45)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

ThemeKey = Literal["財運", "事業", "感情", "健康"]
Polarity = Literal["supportive", "challenging", "neutral"]


class ThemeSignalPayload(BaseModel):
    """Optional client-supplied per-theme dual signals."""

    model_config = ConfigDict(extra="forbid")

    theme: ThemeKey
    bazi_signal: str = Field(..., min_length=1, max_length=200)
    ziwei_signal: str = Field(..., min_length=1, max_length=200)
    bazi_polarity: Polarity | None = None
    ziwei_polarity: Polarity | None = None


class CrossAnalysisRequest(BaseModel):
    """Request body for POST /ai/cross-analysis."""

    model_config = ConfigDict(extra="forbid")

    day_master: str | None = Field(default=None, description="日主, e.g. 壬水")
    pillars_summary: str | None = None
    shishen_summary: str | None = None
    day_master_strength: str | None = None
    wuxing_balance: str | None = None
    ming_gong_stars: str | None = None
    cai_bo: str | None = Field(default=None, description="財帛宮 stars / 四化")
    guan_lu: str | None = Field(default=None, description="官祿宮 stars / 四化")
    fu_qi: str | None = Field(default=None, description="夫妻宮 stars / 四化")
    ji_e: str | None = Field(default=None, description="疾厄宮 stars / 四化")
    dual_identity: str | None = None
    themes: list[ThemeSignalPayload] | None = Field(
        default=None,
        description="Optional explicit theme signals; server fills defaults",
    )
    locale: Literal["zh-TW", "en"] = "zh-TW"


class ThemeReportPayload(BaseModel):
    """One of 財運/事業/感情/健康 in the report."""

    model_config = ConfigDict(extra="forbid")

    theme: ThemeKey
    unified_zh: str
    unified_en: str
    diverged: bool
    bazi_perspective_zh: str
    bazi_perspective_en: str
    ziwei_perspective_zh: str
    ziwei_perspective_en: str
    shared_highlights: list[str]
    bazi_signal: str
    ziwei_signal: str
    bazi_polarity: Polarity
    ziwei_polarity: Polarity


class CrossAnalysisResponse(BaseModel):
    """Premium 雙盤 cross-analysis report."""

    model_config = ConfigDict(extra="forbid")

    dual_identity: str
    summary: str
    themes: list[ThemeReportPayload]
    shared_theme_labels: list[str]
    diverged_themes: list[ThemeKey]
    systems_cited: list[Literal["bazi", "ziwei"]]
    rag_chunk_ids: list[str]
    safety_passed: bool
    grounded: bool
    prompt_excerpt: str
