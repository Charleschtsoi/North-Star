"""紫微 relationship tables for 合盤 (NS-36).

Covers 命宮主星配對, 夫妻宮交叉, and basic 四化互飛.
"""

from __future__ import annotations

from typing import Any, Mapping

from engine.ziwei.sihua import SIHUA_KIND_ZH, compute_sihua

MING_STAR_AFFINITY_ZH: dict[frozenset[str], int] = {
    frozenset({"紫微", "天府"}): 18,
    frozenset({"紫微", "貪狼"}): 10,
    frozenset({"天機", "天梁"}): 16,
    frozenset({"太陽", "太陰"}): 17,
    frozenset({"武曲", "貪狼"}): 12,
    frozenset({"天同", "天梁"}): 15,
    frozenset({"廉貞", "天府"}): 14,
    frozenset({"七殺", "破軍"}): 11,
}

SIHUA_MUTUAL_WEIGHTS: dict[str, int] = {
    "lu": 8,
    "quan": 6,
    "ke": 5,
    "ji": -6,
}


def analyze_ming_star_pairing(
    stars_a: tuple[str, ...] | list[str],
    stars_b: tuple[str, ...] | list[str],
) -> dict[str, Any]:
    """Score / describe 命宮主星配對."""
    notes: list[str] = []
    primary_a = stars_a[0] if stars_a else ""
    primary_b = stars_b[0] if stars_b else ""
    if not primary_a or not primary_b:
        notes.append("命宮主星不足，暫以中性配對起算")
        return {
            "primary_a": primary_a or "—",
            "primary_b": primary_b or "—",
            "affinity": None,
            "delta": 0,
            "shared_stars": [],
            "notes": notes,
        }

    notes.append(f"命宮主星：{primary_a} × {primary_b}")
    boost = MING_STAR_AFFINITY_ZH.get(frozenset({primary_a, primary_b}))
    if boost is not None:
        delta = boost
        notes.append("命宮主星組合有經典互補傾向")
    elif primary_a == primary_b:
        delta = 10
        notes.append("同主星同頻，默契高也要避免鏡像摩擦")
    else:
        delta = 3
        notes.append("主星氣質不同，合盤看磨合多於命定")

    shared = set(stars_a) & set(stars_b)
    if len(shared) > 1:
        delta += 4
        notes.append("命宮星曜有重疊，話題容易對上")

    return {
        "primary_a": primary_a,
        "primary_b": primary_b,
        "affinity": boost,
        "delta": delta,
        "shared_stars": sorted(shared),
        "notes": notes,
    }


def analyze_spouse_palace_cross(
    *,
    ming_a: tuple[str, ...] | list[str],
    spouse_a: tuple[str, ...] | list[str],
    ming_b: tuple[str, ...] | list[str],
    spouse_b: tuple[str, ...] | list[str],
) -> dict[str, Any]:
    """夫妻宮交叉: each person's 夫妻宮 vs the other's 命宮."""
    notes: list[str] = []
    overlaps: list[dict[str, Any]] = []
    delta = 0

    if not spouse_a and not spouse_b:
        notes.append("夫妻宮星曜不足，交叉分析略過")
        return {"overlaps": overlaps, "delta": 0, "notes": notes}

    cross_ab = sorted(set(spouse_a) & set(ming_b))
    if cross_ab:
        delta += 6 + 2 * (len(cross_ab) - 1)
        notes.append(f"甲方夫妻宮見乙方命宮星：{'、'.join(cross_ab)}")
        overlaps.append({"direction": "a_spouse_to_b_ming", "stars": cross_ab})

    cross_ba = sorted(set(spouse_b) & set(ming_a))
    if cross_ba:
        delta += 6 + 2 * (len(cross_ba) - 1)
        notes.append(f"乙方夫妻宮見甲方命宮星：{'、'.join(cross_ba)}")
        overlaps.append({"direction": "b_spouse_to_a_ming", "stars": cross_ba})

    spouse_shared = sorted(set(spouse_a) & set(spouse_b))
    if spouse_shared:
        delta += 3
        notes.append(f"雙方夫妻宮同見：{'、'.join(spouse_shared)}")
        overlaps.append({"direction": "spouse_shared", "stars": spouse_shared})

    if not overlaps:
        notes.append("夫妻宮與對方命宮無直接星曜交叉，關係節奏較獨立")

    return {"overlaps": overlaps, "delta": delta, "notes": notes}


def _sihua_map_for_year_stem(year_stem: str) -> dict[str, dict[str, str]]:
    if not year_stem:
        return {}
    chart = compute_sihua(year_stem)
    return {
        t.kind: {"star": t.star_name_zh, "kind_zh": SIHUA_KIND_ZH[t.kind]}
        for t in chart.transforms
    }


def analyze_sihua_mutual(
    *,
    year_stem_a: str,
    year_stem_b: str,
    target_stars_a: tuple[str, ...] | list[str],
    target_stars_b: tuple[str, ...] | list[str],
    sihua_a: Mapping[str, str] | None = None,
    sihua_b: Mapping[str, str] | None = None,
) -> dict[str, Any]:
    """Basic 四化互飛 into the other person's 命/夫妻 star set."""
    notes: list[str] = []
    flights: list[dict[str, Any]] = []
    delta = 0

    def _resolve(
        year_stem: str, override: Mapping[str, str] | None
    ) -> dict[str, dict[str, str]]:
        if override:
            kind_by_zh = {v: k for k, v in SIHUA_KIND_ZH.items()}
            resolved: dict[str, dict[str, str]] = {}
            for key, star in override.items():
                kind = key if key in SIHUA_KIND_ZH else kind_by_zh.get(str(key), "")
                if not kind or not star:
                    continue
                resolved[kind] = {"star": str(star), "kind_zh": SIHUA_KIND_ZH[kind]}
            return resolved
        try:
            return _sihua_map_for_year_stem(year_stem)
        except Exception:
            return {}

    map_a = _resolve(year_stem_a, sihua_a)
    map_b = _resolve(year_stem_b, sihua_b)
    targets_a = set(target_stars_a)
    targets_b = set(target_stars_b)

    if not map_a and not map_b:
        notes.append("四化資料不足，互飛分析略過")
        return {"flights": flights, "delta": 0, "notes": notes}

    for kind, meta in map_a.items():
        star = meta["star"]
        if star in targets_b:
            weight = SIHUA_MUTUAL_WEIGHTS.get(kind, 0)
            delta += weight
            flight = {
                "from": "a",
                "to": "b",
                "kind": kind,
                "kind_zh": meta["kind_zh"],
                "star": star,
                "target": "命/夫妻",
                "delta": weight,
                "label_zh": f"甲方{meta['kind_zh']}{star}飛入乙方命/夫妻",
            }
            flights.append(flight)
            notes.append(flight["label_zh"])

    for kind, meta in map_b.items():
        star = meta["star"]
        if star in targets_a:
            weight = SIHUA_MUTUAL_WEIGHTS.get(kind, 0)
            delta += weight
            flight = {
                "from": "b",
                "to": "a",
                "kind": kind,
                "kind_zh": meta["kind_zh"],
                "star": star,
                "target": "命/夫妻",
                "delta": weight,
                "label_zh": f"乙方{meta['kind_zh']}{star}飛入甲方命/夫妻",
            }
            flights.append(flight)
            notes.append(flight["label_zh"])

    if not flights:
        notes.append("四化未直接飛入對方命/夫妻宮，互飛影響偏弱")

    return {"flights": flights, "delta": delta, "notes": notes}


def analyze_ziwei_relations(
    *,
    ming_a: tuple[str, ...] | list[str],
    ming_b: tuple[str, ...] | list[str],
    spouse_a: tuple[str, ...] | list[str],
    spouse_b: tuple[str, ...] | list[str],
    year_stem_a: str = "",
    year_stem_b: str = "",
    sihua_a: Mapping[str, str] | None = None,
    sihua_b: Mapping[str, str] | None = None,
) -> dict[str, Any]:
    """Full 紫微 relationship bundle for NS-36."""
    ming = analyze_ming_star_pairing(ming_a, ming_b)
    spouse = analyze_spouse_palace_cross(
        ming_a=ming_a,
        spouse_a=spouse_a,
        ming_b=ming_b,
        spouse_b=spouse_b,
    )
    targets_a = list(dict.fromkeys([*ming_a, *spouse_a]))
    targets_b = list(dict.fromkeys([*ming_b, *spouse_b]))
    sihua = analyze_sihua_mutual(
        year_stem_a=year_stem_a,
        year_stem_b=year_stem_b,
        target_stars_a=targets_a,
        target_stars_b=targets_b,
        sihua_a=sihua_a,
        sihua_b=sihua_b,
    )
    return {
        "ming_pairing": ming,
        "spouse_cross": spouse,
        "sihua_mutual": sihua,
        "notes": [*ming["notes"], *spouse["notes"], *sihua["notes"]],
    }


__all__ = [
    "MING_STAR_AFFINITY_ZH",
    "SIHUA_MUTUAL_WEIGHTS",
    "analyze_ming_star_pairing",
    "analyze_sihua_mutual",
    "analyze_spouse_palace_cross",
    "analyze_ziwei_relations",
]
