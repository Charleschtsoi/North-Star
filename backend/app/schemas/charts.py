"""Pydantic request/response models for chart generation (NS-20 / NS-48)."""

from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, Field


class ChartGenerateRequest(BaseModel):
    """Birth payload for ``POST /charts/generate``."""

    calendar: Literal["solar", "lunar"] = "solar"
    year: int = Field(..., ge=1900, le=2100)
    month: int = Field(..., ge=1, le=12)
    day: int = Field(..., ge=1, le=31)
    hour: int = Field(..., ge=0, le=23)
    minute: int = Field(0, ge=0, le=59)
    gender: Literal["male", "female"]
    latitude: float = Field(..., ge=-90, le=90)
    longitude: float = Field(..., ge=-180, le=180)
    timezone_name: str = Field(..., min_length=1, examples=["Asia/Hong_Kong"])
    is_leap: bool = False
    zi_policy: Literal["unified", "early_zi", "late_zi"] = "unified"
    sihua_school: Literal["zhongzhou", "sanhe", "custom"] = "zhongzhou"
    sihua_custom_table: dict[str, dict[str, str]] | None = Field(
        default=None,
        description=(
            "Required when sihua_school=custom — stem (甲…癸) → "
            "{lu,quan,ke,ji} star names in Traditional Chinese (NS-48)."
        ),
    )
    display_name: str | None = Field(default=None, max_length=80)


class ChartIdentitySummary(BaseModel):
    """雙盤 identity — 日主 + 命宮主星 combo (e.g. 「壬水 · 紫微天府」)."""

    day_master: str = Field(..., description="日主 label, e.g. 壬水")
    ming_gong_stars: list[str] = Field(
        ..., description="命宮主星 names in Traditional Chinese"
    )
    summary: str = Field(
        ..., description="Combined identity string: 「{日主} · {命宮主星}」"
    )
    gender_zh: str | None = None
    wuxing_ju: str | None = Field(
        default=None, description="五行局 name when available"
    )


class ChartGenerateResponse(BaseModel):
    """Unified dual-chart JSON (八字 + 紫微) published via OpenAPI."""

    version: int
    schema_name: str = Field(alias="schema")
    identity: ChartIdentitySummary
    bazi: dict[str, Any]
    ziwei: dict[str, Any]

    model_config = {"populate_by_name": True}


class DingpanAssistResponse(BaseModel):
    """定盤輔助 — current + adjacent 時辰 summaries (NS-23)."""

    version: int
    schema_name: str = Field(alias="schema")
    algorithm: str
    center_shichen_index: int
    center_shichen_branch: str
    variants: list[dict[str, Any]]

    model_config = {"populate_by_name": True}
