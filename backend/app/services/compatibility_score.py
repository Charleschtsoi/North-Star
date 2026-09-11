"""NS-35 MVP dual compatibility scoring (八字 + 紫微).

Produces category scores for 愛情 / 友情 / 事業夥伴. Deeper relationship
tables arrive in NS-36; this module stays deterministic from lightweight
identity snapshots so the 合盤 tab can ship first.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal, Mapping

from engine.calendar.stem_branch import STEM_ELEMENT_ZH, STEMS_ZH

RelationshipCategory = Literal["愛情", "友情", "事業夥伴"]
CATEGORIES: tuple[RelationshipCategory, ...] = ("愛情", "友情", "事業夥伴")

_PRODUCES: dict[str, str] = {
    "木": "火",
    "火": "土",
    "土": "金",
    "金": "水",
    "水": "木",
}
_CONTROLS: dict[str, str] = {
    "木": "土",
    "土": "水",
    "水": "火",
    "火": "金",
    "金": "木",
}

# Symmetric 命宮主星 affinity (繁體星名).
_MING_STAR_AFFINITY: dict[frozenset[str], int] = {
    frozenset({"紫微", "天府"}): 18,
    frozenset({"紫微", "貪狼"}): 10,
    frozenset({"天機", "天梁"}): 16,
    frozenset({"太陽", "太陰"}): 17,
    frozenset({"武曲", "貪狼"}): 12,
    frozenset({"天同", "天梁"}): 15,
    frozenset({"廉貞", "天府"}): 14,
    frozenset({"七殺", "破軍"}): 11,
}


@dataclass(frozen=True, slots=True)
class ChartIdentitySnapshot:
    """Minimum dual-chart identity needed for NS-35 scoring."""

    day_master_element: str
    day_master_stem: str
    ming_gong_stars: tuple[str, ...]

    @classmethod
    def from_mapping(cls, data: Mapping[str, Any]) -> ChartIdentitySnapshot:
        element = str(
            data.get("day_master_element") or data.get("element_zh") or ""
        ).strip()
        stem = str(data.get("day_master_stem") or data.get("stem") or "").strip()
        stars_raw = data.get("ming_gong_stars") or data.get("ming_stars") or []
        if isinstance(stars_raw, str):
            stars = tuple(s for s in stars_raw.replace("·", " ").split() if s)
        else:
            stars = tuple(str(s).strip() for s in stars_raw if str(s).strip())
        if not element and stem and stem in STEMS_ZH:
            element = STEM_ELEMENT_ZH[STEMS_ZH.index(stem)]
        return cls(
            day_master_element=element,
            day_master_stem=stem,
            ming_gong_stars=stars,
        )


def _clamp(score: int, low: int = 0, high: int = 100) -> int:
    return max(low, min(high, score))


def score_bazi_pair(a: ChartIdentitySnapshot, b: ChartIdentitySnapshot) -> dict[str, Any]:
    """Score 八字 affinity from day-master 五行 relationship."""
    ea, eb = a.day_master_element, b.day_master_element
    notes: list[str] = []
    base = 55
    relation = "平"
    if not ea or not eb:
        notes.append("日主五行不足，暫以中性分起算")
        relation = "未知"
    elif ea == eb:
        base = 62
        relation = "同氣"
        notes.append(f"日主同為{ea}，彼此熟悉但也容易較勁")
    elif _PRODUCES.get(ea) == eb:
        base = 78
        relation = "我生對方"
        notes.append(f"{ea}生{eb}，輸出與承接能串起來")
    elif _PRODUCES.get(eb) == ea:
        base = 78
        relation = "對方生我"
        notes.append(f"{eb}生{ea}，滋養感較明顯")
    elif _CONTROLS.get(ea) == eb:
        base = 58
        relation = "我剋對方"
        notes.append(f"{ea}剋{eb}，動力足但要留白")
    elif _CONTROLS.get(eb) == ea:
        base = 58
        relation = "對方剋我"
        notes.append(f"{eb}剋{ea}，摩擦可轉成推進力")
    else:
        notes.append("五行無直接生剋，節奏偏獨立")

    if a.day_master_stem and b.day_master_stem and a.day_master_stem == b.day_master_stem:
        base += 4
        notes.append("日干相同，處事口味接近")

    return {
        "score": _clamp(base),
        "relation": relation,
        "day_master_a": a.day_master_stem or ea or "—",
        "day_master_b": b.day_master_stem or eb or "—",
        "notes": notes,
    }


def score_ziwei_pair(a: ChartIdentitySnapshot, b: ChartIdentitySnapshot) -> dict[str, Any]:
    """Score 紫微 affinity from 命宮主星 pairing."""
    stars_a = a.ming_gong_stars
    stars_b = b.ming_gong_stars
    notes: list[str] = []
    base = 54
    if not stars_a or not stars_b:
        notes.append("命宮主星不足，暫以中性分起算")
    else:
        primary_a, primary_b = stars_a[0], stars_b[0]
        notes.append(f"命宮主星：{primary_a} × {primary_b}")
        boost = _MING_STAR_AFFINITY.get(frozenset({primary_a, primary_b}))
        if boost is not None:
            base = 60 + boost
            notes.append("命宮主星組合有經典互補傾向")
        elif primary_a == primary_b:
            base = 70
            notes.append("同主星同頻，默契高也要避免鏡像摩擦")
        else:
            base = 63
            notes.append("主星氣質不同，合盤看磨合多於命定")
        shared = set(stars_a) & set(stars_b)
        if len(shared) > 1:
            base += 4
            notes.append("命宮星曜有重疊，話題容易對上")

    return {
        "score": _clamp(base),
        "ming_gong_stars_a": list(stars_a),
        "ming_gong_stars_b": list(stars_b),
        "notes": notes,
    }


def _category_scores(bazi: int, ziwei: int) -> dict[str, int]:
    blend = round((bazi * 0.5) + (ziwei * 0.5))
    return {
        "愛情": _clamp(blend + (2 if abs(bazi - ziwei) <= 8 else -2)),
        "友情": _clamp(blend + 3),
        "事業夥伴": _clamp(blend + (1 if bazi >= ziwei else -1)),
    }


def score_dual_compatibility(
    a: ChartIdentitySnapshot | Mapping[str, Any],
    b: ChartIdentitySnapshot | Mapping[str, Any],
) -> dict[str, Any]:
    """Return dual 合盤 payload with overall + category breakdowns."""
    left = a if isinstance(a, ChartIdentitySnapshot) else ChartIdentitySnapshot.from_mapping(a)
    right = b if isinstance(b, ChartIdentitySnapshot) else ChartIdentitySnapshot.from_mapping(b)
    bazi = score_bazi_pair(left, right)
    ziwei = score_ziwei_pair(left, right)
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
    "ChartIdentitySnapshot",
    "RelationshipCategory",
    "score_bazi_pair",
    "score_dual_compatibility",
    "score_ziwei_pair",
]
