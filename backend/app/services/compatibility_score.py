"""合盤 dual compatibility scoring — NS-35 MVP + NS-36 relationship engine.

NS-35 shipped lightweight day-master + 命宮主星 scores. NS-36 adds
八字 (五行互補 / 天干合 / 地支合沖刑害) and 紫微 (命宮主星配對 /
夫妻宮交叉 / 四化互飛) detail via :mod:`engine.compatibility`.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Literal, Mapping

from engine.compatibility.scoring import (
    CATEGORIES as ENGINE_CATEGORIES,
    CompatibilityChart,
    score_bazi_detailed,
    score_dual_compatibility as engine_score_dual,
    score_ziwei_detailed,
)

RelationshipCategory = Literal["愛情", "友情", "事業夥伴"]
CATEGORIES: tuple[RelationshipCategory, ...] = ("愛情", "友情", "事業夥伴")
assert CATEGORIES == ENGINE_CATEGORIES


@dataclass(frozen=True, slots=True)
class ChartIdentitySnapshot:
    """Dual-chart identity for 合盤 scoring (NS-35 + NS-36 fields)."""

    day_master_element: str = ""
    day_master_stem: str = ""
    ming_gong_stars: tuple[str, ...] = ()
    stems: tuple[str, ...] = ()
    branches: tuple[str, ...] = ()
    spouse_palace_stars: tuple[str, ...] = ()
    year_stem: str = ""
    sihua: dict[str, str] = field(default_factory=dict)

    @classmethod
    def from_mapping(cls, data: Mapping[str, Any]) -> ChartIdentitySnapshot:
        chart = CompatibilityChart.from_mapping(data)
        return cls(
            day_master_element=chart.day_master_element,
            day_master_stem=chart.day_master_stem,
            ming_gong_stars=chart.ming_gong_stars,
            stems=chart.stems,
            branches=chart.branches,
            spouse_palace_stars=chart.spouse_palace_stars,
            year_stem=chart.year_stem,
            sihua=dict(chart.sihua),
        )

    def to_engine_chart(self) -> CompatibilityChart:
        return CompatibilityChart(
            day_master_stem=self.day_master_stem,
            day_master_element=self.day_master_element,
            ming_gong_stars=self.ming_gong_stars,
            stems=self.stems,
            branches=self.branches,
            spouse_palace_stars=self.spouse_palace_stars,
            year_stem=self.year_stem,
            sihua=dict(self.sihua),
        )


def _to_chart(
    value: ChartIdentitySnapshot | Mapping[str, Any] | CompatibilityChart,
) -> CompatibilityChart:
    if isinstance(value, CompatibilityChart):
        return value
    if isinstance(value, ChartIdentitySnapshot):
        return value.to_engine_chart()
    return CompatibilityChart.from_mapping(value)


def score_bazi_pair(
    a: ChartIdentitySnapshot | Mapping[str, Any],
    b: ChartIdentitySnapshot | Mapping[str, Any],
) -> dict[str, Any]:
    """Score 八字 affinity (NS-36 detailed when pillars present)."""
    return score_bazi_detailed(_to_chart(a), _to_chart(b))


def score_ziwei_pair(
    a: ChartIdentitySnapshot | Mapping[str, Any],
    b: ChartIdentitySnapshot | Mapping[str, Any],
) -> dict[str, Any]:
    """Score 紫微 affinity (NS-36 detailed when 夫妻宮 / year stem present)."""
    return score_ziwei_detailed(_to_chart(a), _to_chart(b))


def score_dual_compatibility(
    a: ChartIdentitySnapshot | Mapping[str, Any],
    b: ChartIdentitySnapshot | Mapping[str, Any],
) -> dict[str, Any]:
    """Return dual 合盤 payload with overall + category breakdowns."""
    return engine_score_dual(_to_chart(a), _to_chart(b))


__all__ = [
    "CATEGORIES",
    "ChartIdentitySnapshot",
    "RelationshipCategory",
    "score_bazi_pair",
    "score_dual_compatibility",
    "score_ziwei_pair",
]
