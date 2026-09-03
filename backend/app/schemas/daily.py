"""Pydantic models for daily fortune API (NS-32)."""

from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, Field


class DailyFortuneRequest(BaseModel):
    """Birth payload + optional target date for daily transit."""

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
    transit_date: str | None = Field(
        default=None,
        description="Optional ISO date (YYYY-MM-DD); defaults to today Beijing time.",
        examples=["2026-09-03"],
    )


class DailyCategoryScore(BaseModel):
    """One of the four unified fortune categories."""

    id: str
    name_zh: str
    score: int = Field(..., ge=0, le=100)


class BaziTransitInfo(BaseModel):
    """八字 流日 十神 interaction."""

    ten_god: str
    ten_god_group: str


class ZiWeiTransitInfo(BaseModel):
    """紫微 流日宮 overlay."""

    liuri_palace: str
    liuri_palace_branch_index: int
    liuri_palace_stars: list[dict[str, Any]]


class DailyFortuneResponse(BaseModel):
    """Unified daily fortune merging 八字流日 + 紫微流日."""

    version: int
    schema_name: str = Field(alias="schema")
    algorithm: str
    transit_date: str
    day_ganzhi: dict[str, Any]
    day_master: str
    bazi_transit: BaziTransitInfo
    ziwei_transit: ZiWeiTransitInfo
    categories: list[DailyCategoryScore]
    yi: list[str]
    ji: list[str]
    one_liner: str

    model_config = {"populate_by_name": True}
