"""Pydantic models for the BaZi elemental matrix payload (NS-54).

Product-doc mock keys: ``day_master``, ``five_elements``, ``imbalance``.
Suitable for validating ``charts.chart_json.bazi`` matrix fields and the
standalone ``bazi_matrix`` JSON contract before SwiftUI / LLM consumers.
"""

from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field


class DayMasterModel(BaseModel):
    """日主 — Day Master stem + 五行 element."""

    model_config = ConfigDict(extra="forbid")

    stem: str = Field(..., min_length=1, max_length=1, description="天干, e.g. 乙")
    element_zh: str = Field(..., description="五行 in Traditional Chinese")
    element_en: str = Field(..., description="Element key word, e.g. wood")
    element_key: str = Field(
        ...,
        description="English snake_case key: wood|fire|earth|metal|water",
    )
    label_zh: str = Field(..., description="Combined label, e.g. 乙木")


class ElementFlagModel(BaseModel):
    """One Heavy / Needs imbalance entry."""

    model_config = ConfigDict(extra="forbid")

    element_zh: str
    element_en: str
    element_key: str
    ratio: float = Field(..., ge=0.0, le=1.0)
    kind: Literal["heavy", "needs"]
    flag_en: str = Field(..., description="e.g. Heavy Fire / Needs Water")
    flag_zh: str = Field(..., description="e.g. 火偏旺 / 需水")


class ImbalanceThresholdsModel(BaseModel):
    """Documented ratio thresholds for imbalance classification."""

    model_config = ConfigDict(extra="forbid")

    ideal_ratio: float = 0.20
    heavy_ratio: float = 0.28
    needs_ratio: float = 0.12


class ImbalanceModel(BaseModel):
    """Elemental imbalance flags for the NS-55 load-balancer agent."""

    model_config = ConfigDict(extra="forbid")

    is_imbalanced: bool
    heavy: list[ElementFlagModel] = Field(default_factory=list)
    needs: list[ElementFlagModel] = Field(default_factory=list)
    flags: list[str] = Field(
        default_factory=list,
        description="English flags: Heavy Fire, Needs Water, …",
    )
    flags_zh: list[str] = Field(default_factory=list)
    thresholds: ImbalanceThresholdsModel
    rules_zh: str = ""


class FiveElementsModel(BaseModel):
    """五行 weights — product mock flat ratios + detailed breakdown."""

    model_config = ConfigDict(extra="allow")

    wood: float = Field(..., ge=0.0, le=1.0)
    fire: float = Field(..., ge=0.0, le=1.0)
    earth: float = Field(..., ge=0.0, le=1.0)
    metal: float = Field(..., ge=0.0, le=1.0)
    water: float = Field(..., ge=0.0, le=1.0)
    ratios: dict[str, float] | None = None
    ratios_zh: dict[str, float] | None = None
    raw: dict[str, float] | None = None
    total_raw: float | None = None
    by_element: dict[str, Any] | None = None


class PillarStemBranchModel(BaseModel):
    """Minimal 干支 pillar slice used by the matrix mock."""

    model_config = ConfigDict(extra="allow")

    stem: str | None = None
    branch: str | None = None
    label: str | None = None


class BaziMatrixModel(BaseModel):
    """Strictly typed product-doc BaZi elemental matrix JSON (NS-54)."""

    model_config = ConfigDict(extra="allow", populate_by_name=True)

    version: int = 1
    schema_name: str = Field(
        default="bazi_matrix",
        alias="schema",
        description="Constant schema id for the matrix payload",
    )
    algorithm: str = ""
    day_master: DayMasterModel
    pillars: dict[str, Any] = Field(
        ...,
        description="Four pillars year/month/day/hour with 天干地支",
    )
    labels: dict[str, str] | None = None
    five_elements: FiveElementsModel
    imbalance: ImbalanceModel
    true_solar: dict[str, Any] | None = None


class ChartJsonBaziMatrixFields(BaseModel):
    """Required matrix keys when embedded under ``charts.chart_json.bazi``."""

    model_config = ConfigDict(extra="allow")

    day_master: dict[str, Any]
    five_elements: FiveElementsModel
    imbalance: ImbalanceModel
