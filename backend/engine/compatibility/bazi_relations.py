"""八字 relationship tables for 合盤 (NS-36).

Covers 五行互補, 天干五合, and 地支 六合 / 六沖 / 三刑 / 六害.
"""

from __future__ import annotations

from typing import Any

from engine.calendar.stem_branch import BRANCHES_ZH, STEM_ELEMENT_ZH, STEMS_ZH

PRODUCES_ZH: dict[str, str] = {
    "木": "火",
    "火": "土",
    "土": "金",
    "金": "水",
    "水": "木",
}
CONTROLS_ZH: dict[str, str] = {
    "木": "土",
    "土": "水",
    "水": "火",
    "火": "金",
    "金": "木",
}

STEM_COMBINATIONS_ZH: dict[frozenset[str], str] = {
    frozenset({"甲", "己"}): "土",
    frozenset({"乙", "庚"}): "金",
    frozenset({"丙", "辛"}): "水",
    frozenset({"丁", "壬"}): "木",
    frozenset({"戊", "癸"}): "火",
}

BRANCH_SIX_HARMONY_ZH: dict[frozenset[str], str] = {
    frozenset({"子", "丑"}): "土",
    frozenset({"寅", "亥"}): "木",
    frozenset({"卯", "戌"}): "火",
    frozenset({"辰", "酉"}): "金",
    frozenset({"巳", "申"}): "水",
    frozenset({"午", "未"}): "土",
}

BRANCH_CLASH_PAIRS_ZH: frozenset[frozenset[str]] = frozenset(
    {
        frozenset({"子", "午"}),
        frozenset({"丑", "未"}),
        frozenset({"寅", "申"}),
        frozenset({"卯", "酉"}),
        frozenset({"辰", "戌"}),
        frozenset({"巳", "亥"}),
    }
)

BRANCH_HARM_PAIRS_ZH: frozenset[frozenset[str]] = frozenset(
    {
        frozenset({"子", "未"}),
        frozenset({"丑", "午"}),
        frozenset({"寅", "巳"}),
        frozenset({"卯", "辰"}),
        frozenset({"申", "亥"}),
        frozenset({"酉", "戌"}),
    }
)

BRANCH_PUNISHMENT_GROUPS_ZH: tuple[frozenset[str], ...] = (
    frozenset({"寅", "巳", "申"}),
    frozenset({"丑", "戌", "未"}),
    frozenset({"子", "卯"}),
)
BRANCH_SELF_PUNISHMENT_ZH: frozenset[str] = frozenset({"辰", "午", "酉", "亥"})


def element_of_stem(stem: str) -> str:
    """Return 五行 for a 天干, or empty string if unknown."""
    if stem in STEMS_ZH:
        return STEM_ELEMENT_ZH[STEMS_ZH.index(stem)]
    return ""


def analyze_wuxing_complement(element_a: str, element_b: str) -> dict[str, Any]:
    """Describe 五行互補 / 生剋 between two day-master elements."""
    ea, eb = element_a.strip(), element_b.strip()
    notes: list[str] = []
    if not ea or not eb:
        return {
            "relation": "未知",
            "complementary": False,
            "delta": 0,
            "notes": ["日主五行不足，無法判斷互補"],
        }
    if ea == eb:
        notes.append(f"日主同為{ea}，同氣相惜也易較勁")
        return {"relation": "同氣", "complementary": False, "delta": 4, "notes": notes}
    if PRODUCES_ZH.get(ea) == eb:
        notes.append(f"{ea}生{eb}，輸出與承接形成互補")
        return {"relation": "我生對方", "complementary": True, "delta": 14, "notes": notes}
    if PRODUCES_ZH.get(eb) == ea:
        notes.append(f"{eb}生{ea}，滋養互補較明顯")
        return {"relation": "對方生我", "complementary": True, "delta": 14, "notes": notes}
    if CONTROLS_ZH.get(ea) == eb:
        notes.append(f"{ea}剋{eb}，動力足但要留白")
        return {"relation": "我剋對方", "complementary": False, "delta": 0, "notes": notes}
    if CONTROLS_ZH.get(eb) == ea:
        notes.append(f"{eb}剋{ea}，摩擦可轉推進力")
        return {"relation": "對方剋我", "complementary": False, "delta": 0, "notes": notes}
    notes.append("五行無直接生剋，節奏偏獨立")
    return {"relation": "平", "complementary": False, "delta": 2, "notes": notes}


def find_stem_combinations(
    stems_a: tuple[str, ...] | list[str],
    stems_b: tuple[str, ...] | list[str],
) -> list[dict[str, str]]:
    """Find 天干五合 pairs across two charts (A stem × B stem)."""
    hits: list[dict[str, str]] = []
    seen: set[frozenset[str]] = set()
    for sa in stems_a:
        for sb in stems_b:
            key = frozenset({sa, sb})
            if key in STEM_COMBINATIONS_ZH and key not in seen:
                seen.add(key)
                elem = STEM_COMBINATIONS_ZH[key]
                hits.append(
                    {
                        "type": "天干合",
                        "pair": f"{sa}{sb}",
                        "transforms_to": elem,
                        "label_zh": f"{sa}{sb}合化{elem}",
                    }
                )
    return hits


def _branch_pair_hits(
    branches_a: tuple[str, ...] | list[str],
    branches_b: tuple[str, ...] | list[str],
    table: frozenset[frozenset[str]],
    rel_type: str,
    label_fn,
) -> list[dict[str, str]]:
    hits: list[dict[str, str]] = []
    seen: set[frozenset[str]] = set()
    for ba in branches_a:
        for bb in branches_b:
            key = frozenset({ba, bb})
            if key in table and key not in seen:
                seen.add(key)
                hits.append(
                    {
                        "type": rel_type,
                        "pair": f"{ba}{bb}",
                        "label_zh": label_fn(ba, bb),
                    }
                )
    return hits


def find_branch_harmonies(
    branches_a: tuple[str, ...] | list[str],
    branches_b: tuple[str, ...] | list[str],
) -> list[dict[str, str]]:
    """Find 地支六合 across two charts."""
    hits: list[dict[str, str]] = []
    seen: set[frozenset[str]] = set()
    for ba in branches_a:
        for bb in branches_b:
            key = frozenset({ba, bb})
            if key in BRANCH_SIX_HARMONY_ZH and key not in seen:
                seen.add(key)
                elem = BRANCH_SIX_HARMONY_ZH[key]
                hits.append(
                    {
                        "type": "地支合",
                        "pair": f"{ba}{bb}",
                        "transforms_to": elem,
                        "label_zh": f"{ba}{bb}六合化{elem}",
                    }
                )
    return hits


def find_branch_clashes(
    branches_a: tuple[str, ...] | list[str],
    branches_b: tuple[str, ...] | list[str],
) -> list[dict[str, str]]:
    """Find 地支六沖 across two charts."""
    return _branch_pair_hits(
        branches_a,
        branches_b,
        BRANCH_CLASH_PAIRS_ZH,
        "地支沖",
        lambda a, b: f"{a}{b}相沖",
    )


def find_branch_harms(
    branches_a: tuple[str, ...] | list[str],
    branches_b: tuple[str, ...] | list[str],
) -> list[dict[str, str]]:
    """Find 地支六害 across two charts."""
    return _branch_pair_hits(
        branches_a,
        branches_b,
        BRANCH_HARM_PAIRS_ZH,
        "地支害",
        lambda a, b: f"{a}{b}相害",
    )


def find_branch_punishments(
    branches_a: tuple[str, ...] | list[str],
    branches_b: tuple[str, ...] | list[str],
) -> list[dict[str, str]]:
    """Find basic 地支刑 across two charts (三刑 + 自刑)."""
    hits: list[dict[str, str]] = []
    seen: set[str] = set()
    set_a, set_b = set(branches_a), set(branches_b)
    combined = set_a | set_b

    for group in BRANCH_PUNISHMENT_GROUPS_ZH:
        if not (group & set_a) or not (group & set_b):
            continue
        # Size-2 (子卯): both present. Size-3 (寅巳申 / 丑戌未): all three present.
        required = 2 if len(group) == 2 else 3
        if len(group & combined) < required:
            continue
        label = "".join(sorted(group, key=BRANCHES_ZH.index))
        if label in seen:
            continue
        seen.add(label)
        hits.append({"type": "地支刑", "pair": label, "label_zh": f"{label}相刑"})

    for branch in BRANCH_SELF_PUNISHMENT_ZH:
        if branch in set_a and branch in set_b:
            key = f"自刑{branch}"
            if key not in seen:
                seen.add(key)
                hits.append(
                    {
                        "type": "地支刑",
                        "pair": f"{branch}{branch}",
                        "label_zh": f"{branch}{branch}自刑",
                    }
                )
    return hits


def analyze_bazi_relations(
    *,
    element_a: str,
    element_b: str,
    stems_a: tuple[str, ...] | list[str],
    stems_b: tuple[str, ...] | list[str],
    branches_a: tuple[str, ...] | list[str],
    branches_b: tuple[str, ...] | list[str],
) -> dict[str, Any]:
    """Full 八字 relationship bundle for NS-36 acceptance criteria."""
    wuxing = analyze_wuxing_complement(element_a, element_b)
    stem_he = find_stem_combinations(stems_a, stems_b)
    branch_he = find_branch_harmonies(branches_a, branches_b)
    branch_chong = find_branch_clashes(branches_a, branches_b)
    branch_xing = find_branch_punishments(branches_a, branches_b)
    branch_hai = find_branch_harms(branches_a, branches_b)

    notes = list(wuxing["notes"])
    for hit in (*stem_he, *branch_he, *branch_chong, *branch_xing, *branch_hai):
        notes.append(hit["label_zh"])

    return {
        "wuxing": wuxing,
        "stem_combinations": stem_he,
        "branch_harmonies": branch_he,
        "branch_clashes": branch_chong,
        "branch_punishments": branch_xing,
        "branch_harms": branch_hai,
        "notes": notes,
    }


__all__ = [
    "BRANCH_CLASH_PAIRS_ZH",
    "BRANCH_HARM_PAIRS_ZH",
    "BRANCH_SELF_PUNISHMENT_ZH",
    "BRANCH_SIX_HARMONY_ZH",
    "CONTROLS_ZH",
    "PRODUCES_ZH",
    "STEM_COMBINATIONS_ZH",
    "analyze_bazi_relations",
    "analyze_wuxing_complement",
    "element_of_stem",
    "find_branch_clashes",
    "find_branch_harmonies",
    "find_branch_harms",
    "find_branch_punishments",
    "find_stem_combinations",
]
