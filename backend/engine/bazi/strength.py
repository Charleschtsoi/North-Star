"""八字 — 五行力量 + 日主強弱 (NS-10).

Product Spec §2.1: 五行比例圖 and 日主強弱 classification.

Documented scoring rules
------------------------
**五行 ratio (visualization)**

1. Score each of the four stems at weight ``1.0``.
2. Score each branch via classic **藏干** (hidden stems):
   - 1 hidden stem → weight ``1.0``
   - 2 hidden stems → ``0.7`` / ``0.3`` (本氣 / 中氣)
   - 3 hidden stems → ``0.60`` / ``0.30`` / ``0.10`` (本氣 / 中氣 / 餘氣)
3. Sum raw scores per 五行, then normalize to ratios that sum to ``1.0``.

**日主強弱 (得令 / 得地 / 得勢)**

Seasonal command uses month-branch 旺相休囚死:

| Month branches | 旺 | 相 | 休 | 囚 | 死 |
| 寅卯 | 木 | 火 | 水 | 金 | 土 |
| 巳午 | 火 | 土 | 木 | 水 | 金 |
| 申酉 | 金 | 水 | 土 | 火 | 木 |
| 亥子 | 水 | 木 | 金 | 土 | 火 |
| 辰戌丑未 | 土 | 金 | 火 | 木 | 水 |

Points:

- 得令 (season): 旺=+3, 相=+1.5, 休=0, 囚=−1, 死=−2
- 得地 (roots): for each branch whose 藏干 contains the Day Master stem
  element, add the matching 藏干 weight × 2.0 (same stem +0.5 bonus)
- 得勢 (helpers): each non-day stem that is 比劫 (+1.0) or 印綬 (+0.8)

Total score → classification (Traditional Chinese primary):

- ``total >= 4.5`` → 身強 (strong)
- ``2.0 <= total < 4.5`` → 偏強 (somewhat_strong)
- ``0.0 <= total < 2.0`` → 中和 (balanced)
- ``−2.0 < total < 0.0`` → 偏弱 (somewhat_weak)
- ``total <= −2.0`` → 身弱 (weak)

A Day Master in seasonal 死 with no 得地/得勢 therefore scores ``−2.0`` → 身弱.

These thresholds are engine-documented defaults for MVP visualization /
LLM load-balancer language; later 格局 stories may refine them.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Mapping

from engine.bazi.ten_gods import TEN_GOD_META, ten_god_for_stem
from engine.calendar.stem_branch import (
    ELEMENT_COLORS,
    STEM_ELEMENT_ZH,
    STEMS_ZH,
    FourPillars,
)

ALGORITHM_SOURCE = (
    "五行: stem weight 1.0 + 藏干 branch weights; "
    "日主強弱: 得令(旺相休囚死) + 得地(藏干根) + 得勢(比劫/印綬)"
)

ELEMENTS_ZH: tuple[str, ...] = ("木", "火", "土", "金", "水")
ELEMENT_KEYS: dict[str, str] = {
    "木": "wood",
    "火": "fire",
    "土": "earth",
    "金": "metal",
    "水": "water",
}

# Classic 藏干 order: 本氣, 中氣, 餘氣 (Traditional Chinese stems).
BRANCH_HIDDEN_STEMS: dict[str, tuple[str, ...]] = {
    "子": ("癸",),
    "丑": ("己", "癸", "辛"),
    "寅": ("甲", "丙", "戊"),
    "卯": ("乙",),
    "辰": ("戊", "乙", "癸"),
    "巳": ("丙", "庚", "戊"),
    "午": ("丁", "己"),
    "未": ("己", "丁", "乙"),
    "申": ("庚", "壬", "戊"),
    "酉": ("辛",),
    "戌": ("戊", "辛", "丁"),
    "亥": ("壬", "甲"),
}

_HIDDEN_WEIGHTS: dict[int, tuple[float, ...]] = {
    1: (1.0,),
    2: (0.7, 0.3),
    3: (0.60, 0.30, 0.10),
}

# Month branch → (旺, 相, 休, 囚, 死) element order.
_SEASON_TABLE: dict[str, tuple[str, str, str, str, str]] = {
    "寅": ("木", "火", "水", "金", "土"),
    "卯": ("木", "火", "水", "金", "土"),
    "巳": ("火", "土", "木", "水", "金"),
    "午": ("火", "土", "木", "水", "金"),
    "申": ("金", "水", "土", "火", "木"),
    "酉": ("金", "水", "土", "火", "木"),
    "亥": ("水", "木", "金", "土", "火"),
    "子": ("水", "木", "金", "土", "火"),
    "辰": ("土", "金", "火", "木", "水"),
    "戌": ("土", "金", "火", "木", "水"),
    "丑": ("土", "金", "火", "木", "水"),
    "未": ("土", "金", "火", "木", "水"),
}

_SEASON_POINTS: dict[str, float] = {
    "旺": 3.0,
    "相": 1.5,
    "休": 0.0,
    "囚": -1.0,
    "死": -2.0,
}

_SEASON_RANK: tuple[str, ...] = ("旺", "相", "休", "囚", "死")

STRENGTH_LABELS: dict[str, dict[str, str]] = {
    "身強": {"key": "strong", "name_zh": "身強", "name_en": "strong"},
    "偏強": {
        "key": "somewhat_strong",
        "name_zh": "偏強",
        "name_en": "somewhat_strong",
    },
    "中和": {"key": "balanced", "name_zh": "中和", "name_en": "balanced"},
    "偏弱": {
        "key": "somewhat_weak",
        "name_zh": "偏弱",
        "name_en": "somewhat_weak",
    },
    "身弱": {"key": "weak", "name_zh": "身弱", "name_en": "weak"},
}


class StrengthError(ValueError):
    """Invalid pillar data for 五行 / 日主強弱 scoring."""


@dataclass(frozen=True, slots=True)
class FiveElementScores:
    """Raw and normalized 五行 scores for visualization."""

    raw: dict[str, float]
    ratios: dict[str, float]
    total_raw: float

    def to_dict(self) -> dict[str, Any]:
        by_element: dict[str, Any] = {}
        for el in ELEMENTS_ZH:
            meta = ELEMENT_COLORS[el]
            by_element[ELEMENT_KEYS[el]] = {
                "element_zh": el,
                "raw": round(self.raw[el], 6),
                "ratio": round(self.ratios[el], 6),
                "element": dict(meta),
            }
        return {
            "raw": {ELEMENT_KEYS[el]: round(self.raw[el], 6) for el in ELEMENTS_ZH},
            "ratios": {
                ELEMENT_KEYS[el]: round(self.ratios[el], 6) for el in ELEMENTS_ZH
            },
            "ratios_zh": {el: round(self.ratios[el], 6) for el in ELEMENTS_ZH},
            "total_raw": round(self.total_raw, 6),
            "by_element": by_element,
        }


@dataclass(frozen=True, slots=True)
class DayMasterStrength:
    """日主強弱 classification with rule breakdown."""

    day_master: str
    element_zh: str
    season_phase_zh: str
    de_ling: float
    de_di: float
    de_shi: float
    total: float
    label_zh: str
    label_key: str
    rules_zh: str

    def to_dict(self) -> dict[str, Any]:
        meta = STRENGTH_LABELS[self.label_zh]
        return {
            "day_master": self.day_master,
            "element_zh": self.element_zh,
            "season_phase_zh": self.season_phase_zh,
            "scores": {
                "de_ling": round(self.de_ling, 6),
                "de_di": round(self.de_di, 6),
                "de_shi": round(self.de_shi, 6),
                "total": round(self.total, 6),
            },
            "label_zh": self.label_zh,
            "label_key": self.label_key,
            "label_en": meta["name_en"],
            "rules_zh": self.rules_zh,
        }


@dataclass(frozen=True, slots=True)
class ElementStrengthAnalysis:
    """Combined 五行力量 + 日主強弱 for a 四柱 chart."""

    five_elements: FiveElementScores
    day_master_strength: DayMasterStrength

    def to_dict(self) -> dict[str, Any]:
        return {
            "algorithm": ALGORITHM_SOURCE,
            "five_elements": self.five_elements.to_dict(),
            "day_master_strength": self.day_master_strength.to_dict(),
        }


def hidden_stems_for_branch(branch: str) -> tuple[tuple[str, float], ...]:
    """Return ``(stem, weight)`` pairs for a 地支 藏干."""
    if branch not in BRANCH_HIDDEN_STEMS:
        raise StrengthError(f"Unknown earthly branch: {branch!r}")
    stems = BRANCH_HIDDEN_STEMS[branch]
    weights = _HIDDEN_WEIGHTS[len(stems)]
    return tuple(zip(stems, weights, strict=True))


def score_five_elements(pillars: FourPillars) -> FiveElementScores:
    """Compute raw + ratio 五行 scores from stems and 藏干."""
    raw = {el: 0.0 for el in ELEMENTS_ZH}

    for pillar in pillars.pillars():
        stem = pillar.ganzhi.stem
        raw[STEM_ELEMENT_ZH[STEMS_ZH.index(stem)]] += 1.0
        for hid_stem, weight in hidden_stems_for_branch(pillar.ganzhi.branch):
            raw[STEM_ELEMENT_ZH[STEMS_ZH.index(hid_stem)]] += weight

    total = sum(raw.values())
    if total <= 0:  # pragma: no cover — four pillars always score > 0
        raise StrengthError("五行 total score must be positive")
    ratios = {el: raw[el] / total for el in ELEMENTS_ZH}
    return FiveElementScores(raw=raw, ratios=ratios, total_raw=total)


def season_phase_for_element(month_branch: str, element_zh: str) -> str:
    """Return 旺/相/休/囚/死 for an element in the month branch season."""
    if month_branch not in _SEASON_TABLE:
        raise StrengthError(f"Unknown month branch: {month_branch!r}")
    if element_zh not in ELEMENTS_ZH:
        raise StrengthError(f"Unknown element: {element_zh!r}")
    order = _SEASON_TABLE[month_branch]
    return _SEASON_RANK[order.index(element_zh)]


def classify_day_master_strength(total: float) -> str:
    """Map numeric total to 身強/偏強/中和/偏弱/身弱."""
    if total >= 4.5:
        return "身強"
    if total >= 2.0:
        return "偏強"
    if total >= 0.0:
        return "中和"
    if total > -2.0:
        return "偏弱"
    return "身弱"


def score_day_master_strength(pillars: FourPillars) -> DayMasterStrength:
    """Classify 日主強弱 with 得令 / 得地 / 得勢 breakdown."""
    day_master = pillars.day.ganzhi.stem
    dm_element = STEM_ELEMENT_ZH[STEMS_ZH.index(day_master)]
    month_branch = pillars.month.ganzhi.branch

    phase = season_phase_for_element(month_branch, dm_element)
    de_ling = _SEASON_POINTS[phase]

    de_di = 0.0
    for pillar in pillars.pillars():
        for hid_stem, weight in hidden_stems_for_branch(pillar.ganzhi.branch):
            hid_el = STEM_ELEMENT_ZH[STEMS_ZH.index(hid_stem)]
            if hid_el != dm_element:
                continue
            de_di += weight * 2.0
            if hid_stem == day_master:
                de_di += 0.5

    de_shi = 0.0
    for kind, pillar in (
        ("year", pillars.year),
        ("month", pillars.month),
        ("hour", pillars.hour),
    ):
        del kind  # unused — kept for readable structure
        label = ten_god_for_stem(day_master, pillar.ganzhi.stem)
        group = TEN_GOD_META[label.name_zh]["group_zh"]
        if group == "比劫":
            de_shi += 1.0
        elif group == "印綬":
            de_shi += 0.8

    total = de_ling + de_di + de_shi
    label_zh = classify_day_master_strength(total)
    rules = (
        "得令: 月支旺相休囚死 (旺+3/相+1.5/休0/囚-1/死-2); "
        "得地: 地支藏干同五行×2 (+同干+0.5); "
        "得勢: 年月時干 比劫+1 / 印綬+0.8; "
        "閾值: ≥4.5身強 / ≥2偏強 / ≥0中和 / >-2偏弱 / ≤-2身弱"
    )
    return DayMasterStrength(
        day_master=day_master,
        element_zh=dm_element,
        season_phase_zh=phase,
        de_ling=de_ling,
        de_di=de_di,
        de_shi=de_shi,
        total=total,
        label_zh=label_zh,
        label_key=STRENGTH_LABELS[label_zh]["key"],
        rules_zh=rules,
    )


def analyze_element_strength(pillars: FourPillars) -> ElementStrengthAnalysis:
    """Run 五行力量 + 日主強弱 for a 四柱 chart."""
    return ElementStrengthAnalysis(
        five_elements=score_five_elements(pillars),
        day_master_strength=score_day_master_strength(pillars),
    )


def serialize_element_strength(
    analysis: ElementStrengthAnalysis,
) -> Mapping[str, Any]:
    """JSON-friendly 五行 / 日主強弱 payload."""
    return analysis.to_dict()


def branch_catalog() -> dict[str, list[str]]:
    """Expose 藏干 table (Traditional Chinese) for docs / tests."""
    return {b: list(stems) for b, stems in BRANCH_HIDDEN_STEMS.items()}
