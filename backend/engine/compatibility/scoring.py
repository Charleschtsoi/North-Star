"""合盤 dual scoring engine (NS-36).

Combines 八字 relationship tables + 紫微 palace/sihua analysis into an
overall score with 愛情 / 友情 / 事業夥伴 category breakdowns.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Literal, Mapping

from engine.compatibility.bazi_relations import (
    analyze_bazi_relations,
    element_of_stem,
)
from engine.compatibility.ziwei_relations import analyze_ziwei_relations

RelationshipCategory = Literal["愛情", "友情", "事業夥伴"]
CATEGORIES: tuple[RelationshipCategory, ...] = ("愛情", "友情", "事業夥伴")

_BAZI_BASE = 55
_ZIWEI_BASE = 54


def _clamp(score: int, low: int = 0, high: int = 100) -> int:
    return max(low, min(high, score))


def _as_tuple(value: Any) -> tuple[str, ...]:
    if value is None:
        return ()
    if isinstance(value, str):
        return tuple(s for s in value.replace("·", " ").replace(",", " ").split() if s)
    return tuple(str(s).strip() for s in value if str(s).strip())


@dataclass(frozen=True, slots=True)
class CompatibilityChart:
    """Chart facts needed for NS-36 dual 合盤 scoring.

    Lightweight NS-35 fields remain required; pillars / 夫妻宮 / year stem
    unlock the deeper relationship tables.
    """

    day_master_stem: str = ""
    day_master_element: str = ""
    ming_gong_stars: tuple[str, ...] = ()
    stems: tuple[str, ...] = ()
    branches: tuple[str, ...] = ()
    spouse_palace_stars: tuple[str, ...] = ()
    year_stem: str = ""
    sihua: dict[str, str] = field(default_factory=dict)

    @classmethod
    def from_mapping(cls, data: Mapping[str, Any]) -> CompatibilityChart:
        stem = str(
            data.get("day_master_stem")
            or data.get("day_master")
            or data.get("stem")
            or ""
        ).strip()
        element = str(
            data.get("day_master_element")
            or data.get("element_zh")
            or data.get("element")
            or ""
        ).strip()
        if not element and stem:
            element = element_of_stem(stem)

        stems = _as_tuple(data.get("stems") or data.get("heavenly_stems"))
        branches = _as_tuple(data.get("branches") or data.get("earthly_branches"))

        pillars = data.get("pillars") or data.get("four_pillars")
        if pillars and (not stems or not branches):
            stem_list: list[str] = list(stems)
            branch_list: list[str] = list(branches)
            for pillar in pillars:
                text = str(pillar).strip()
                if len(text) >= 2:
                    if not stems:
                        stem_list.append(text[0])
                    if not branches:
                        branch_list.append(text[1])
            stems = tuple(stem_list) or stems
            branches = tuple(branch_list) or branches

        if not stems and stem:
            stems = (stem,)

        year_stem = str(
            data.get("year_stem") or data.get("birth_year_stem") or ""
        ).strip()
        if not year_stem and stems:
            year_stem = stems[0]

        sihua_raw = data.get("sihua") or data.get("four_transformations") or {}
        sihua: dict[str, str] = {}
        if isinstance(sihua_raw, Mapping):
            sihua = {
                str(k): str(v)
                for k, v in sihua_raw.items()
                if str(k).strip() and str(v).strip()
            }

        return cls(
            day_master_stem=stem,
            day_master_element=element,
            ming_gong_stars=_as_tuple(
                data.get("ming_gong_stars") or data.get("ming_stars")
            ),
            stems=stems,
            branches=branches,
            spouse_palace_stars=_as_tuple(
                data.get("spouse_palace_stars")
                or data.get("couple_palace_stars")
                or data.get("fuqi_stars")
            ),
            year_stem=year_stem,
            sihua=sihua,
        )


def score_bazi_detailed(a: CompatibilityChart, b: CompatibilityChart) -> dict[str, Any]:
    """八字 score with 五行互補 + 干支合沖刑害 breakdown."""
    stems_a = a.stems or ((a.day_master_stem,) if a.day_master_stem else ())
    stems_b = b.stems or ((b.day_master_stem,) if b.day_master_stem else ())
    relations = analyze_bazi_relations(
        element_a=a.day_master_element,
        element_b=b.day_master_element,
        stems_a=stems_a,
        stems_b=stems_b,
        branches_a=a.branches,
        branches_b=b.branches,
    )
    wuxing = relations["wuxing"]
    score = _BAZI_BASE + int(wuxing["delta"])
    score += 5 * len(relations["stem_combinations"])
    score += 5 * len(relations["branch_harmonies"])
    score -= 4 * len(relations["branch_clashes"])
    score -= 3 * len(relations["branch_punishments"])
    score -= 3 * len(relations["branch_harms"])
    notes = list(relations["notes"])
    if a.day_master_stem and a.day_master_stem == b.day_master_stem:
        score += 4
        notes.append("日干相同，處事口味接近")

    return {
        "score": _clamp(score),
        "relation": wuxing["relation"],
        "day_master_a": a.day_master_stem or a.day_master_element or "—",
        "day_master_b": b.day_master_stem or b.day_master_element or "—",
        "wuxing_complement": wuxing,
        "stem_combinations": relations["stem_combinations"],
        "branch_harmonies": relations["branch_harmonies"],
        "branch_clashes": relations["branch_clashes"],
        "branch_punishments": relations["branch_punishments"],
        "branch_harms": relations["branch_harms"],
        "notes": notes,
    }


def score_ziwei_detailed(a: CompatibilityChart, b: CompatibilityChart) -> dict[str, Any]:
    """紫微 score with 命宮配對 + 夫妻交叉 + 四化互飛."""
    relations = analyze_ziwei_relations(
        ming_a=a.ming_gong_stars,
        ming_b=b.ming_gong_stars,
        spouse_a=a.spouse_palace_stars,
        spouse_b=b.spouse_palace_stars,
        year_stem_a=a.year_stem,
        year_stem_b=b.year_stem,
        sihua_a=a.sihua or None,
        sihua_b=b.sihua or None,
    )
    ming = relations["ming_pairing"]
    score = _ZIWEI_BASE + int(ming["delta"])
    score += int(relations["spouse_cross"]["delta"])
    score += int(relations["sihua_mutual"]["delta"])
    return {
        "score": _clamp(score),
        "ming_gong_stars_a": list(a.ming_gong_stars),
        "ming_gong_stars_b": list(b.ming_gong_stars),
        "ming_pairing": ming,
        "spouse_cross": relations["spouse_cross"],
        "sihua_mutual": relations["sihua_mutual"],
        "notes": relations["notes"],
    }


def _category_scores(bazi: int, ziwei: int) -> dict[str, int]:
    blend = round((bazi * 0.5) + (ziwei * 0.5))
    return {
        "愛情": _clamp(blend + (2 if abs(bazi - ziwei) <= 8 else -2)),
        "友情": _clamp(blend + 3),
        "事業夥伴": _clamp(blend + (1 if bazi >= ziwei else -1)),
    }


def score_dual_compatibility(
    a: CompatibilityChart | Mapping[str, Any],
    b: CompatibilityChart | Mapping[str, Any],
) -> dict[str, Any]:
    """Return dual 合盤 payload with overall + category breakdowns."""
    left = a if isinstance(a, CompatibilityChart) else CompatibilityChart.from_mapping(a)
    right = b if isinstance(b, CompatibilityChart) else CompatibilityChart.from_mapping(b)
    bazi = score_bazi_detailed(left, right)
    ziwei = score_ziwei_detailed(left, right)
    categories = _category_scores(int(bazi["score"]), int(ziwei["score"]))
    overall = _clamp(round((int(bazi["score"]) + int(ziwei["score"])) / 2))
    return {
        "overall_score": overall,
        "bazi_score": int(bazi["score"]),
        "ziwei_score": int(ziwei["score"]),
        "bazi": bazi,
        "ziwei": ziwei,
        "categories": categories,
        "category_labels": list(CATEGORIES),
        "summary_zh": f"八字 {bazi['score']} · 紫微 {ziwei['score']} — 整體 {overall}",
    }


__all__ = [
    "CATEGORIES",
    "CompatibilityChart",
    "RelationshipCategory",
    "score_bazi_detailed",
    "score_dual_compatibility",
    "score_ziwei_detailed",
]
