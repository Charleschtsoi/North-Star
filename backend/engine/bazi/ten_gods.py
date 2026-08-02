"""八字 — 十神 (Ten Gods) relative to 日主 (NS-10).

Product Spec §2.1: identify the 10 Gods relationship across stems.

Rules (documented)
------------------
Given Day Master stem *D* and another stem *X*:

1. Compare **五行** generation / control cycles (Traditional Chinese):
   - Same element → peer group (比劫)
   - *D* produces *X* → output group (食傷)
   - *D* controls *X* → wealth group (財才)
   - *X* controls *D* → power group (官殺)
   - *X* produces *D* → resource group (印綬)

2. Within each group, **陰陽 polarity** selects the exact 十神:
   - Same polarity (both 陽 or both 陰) → 比肩 / 食神 / 偏財 / 七殺 / 偏印
   - Opposite polarity → 劫財 / 傷官 / 正財 / 正官 / 正印

Day Master vs itself is always **比肩**.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Mapping

from engine.calendar.stem_branch import (
    ELEMENT_COLORS,
    STEM_ELEMENT_ZH,
    STEMS_ZH,
    FourPillars,
)

ALGORITHM_SOURCE = (
    "十神 from 日主 stem: 五行 generation/control + 陰陽 polarity "
    "(比劫/食傷/財才/官殺/印綬)"
)

# 甲丙戊庚壬 = 陽 (even index 0,2,4,6,8); 乙丁己辛癸 = 陰.
_YANG_STEM_INDEXES = frozenset({0, 2, 4, 6, 8})

ELEMENTS_ZH: tuple[str, ...] = ("木", "火", "土", "金", "水")

# Production cycle: 木→火→土→金→水→木
_PRODUCES: dict[str, str] = {
    "木": "火",
    "火": "土",
    "土": "金",
    "金": "水",
    "水": "木",
}

# Control cycle: 木→土→水→火→金→木
_CONTROLS: dict[str, str] = {
    "木": "土",
    "土": "水",
    "水": "火",
    "火": "金",
    "金": "木",
}

TEN_GODS_ZH: tuple[str, ...] = (
    "比肩",
    "劫財",
    "食神",
    "傷官",
    "偏財",
    "正財",
    "七殺",
    "正官",
    "偏印",
    "正印",
)

TEN_GOD_META: dict[str, dict[str, str]] = {
    "比肩": {"key": "bi_jian", "group_zh": "比劫", "group_en": "peer"},
    "劫財": {"key": "jie_cai", "group_zh": "比劫", "group_en": "peer"},
    "食神": {"key": "shi_shen", "group_zh": "食傷", "group_en": "output"},
    "傷官": {"key": "shang_guan", "group_zh": "食傷", "group_en": "output"},
    "偏財": {"key": "pian_cai", "group_zh": "財才", "group_en": "wealth"},
    "正財": {"key": "zheng_cai", "group_zh": "財才", "group_en": "wealth"},
    "七殺": {"key": "qi_sha", "group_zh": "官殺", "group_en": "power"},
    "正官": {"key": "zheng_guan", "group_zh": "官殺", "group_en": "power"},
    "偏印": {"key": "pian_yin", "group_zh": "印綬", "group_en": "resource"},
    "正印": {"key": "zheng_yin", "group_zh": "印綬", "group_en": "resource"},
}

PILLAR_KEYS: tuple[str, ...] = ("year", "month", "day", "hour")


class TenGodsError(ValueError):
    """Invalid stem or day master for 十神 lookup."""


@dataclass(frozen=True, slots=True)
class TenGodLabel:
    """One 十神 label for a stem relative to 日主."""

    stem: str
    name_zh: str
    key: str
    group_zh: str
    group_en: str
    element_zh: str
    same_polarity: bool

    def to_dict(self) -> dict[str, Any]:
        meta = ELEMENT_COLORS[self.element_zh]
        return {
            "stem": self.stem,
            "name_zh": self.name_zh,
            "key": self.key,
            "group_zh": self.group_zh,
            "group_en": self.group_en,
            "element_zh": self.element_zh,
            "element": dict(meta),
            "same_polarity": self.same_polarity,
        }


@dataclass(frozen=True, slots=True)
class TenGodsAnalysis:
    """十神 map for all stems + per-pillar stem labels."""

    day_master: str
    by_stem: dict[str, TenGodLabel]
    pillars: dict[str, TenGodLabel]

    def to_dict(self) -> dict[str, Any]:
        return {
            "algorithm": ALGORITHM_SOURCE,
            "day_master": self.day_master,
            "by_stem": {k: v.to_dict() for k, v in self.by_stem.items()},
            "pillars": {k: v.to_dict() for k, v in self.pillars.items()},
        }


def _stem_index(stem: str) -> int:
    if stem not in STEMS_ZH:
        raise TenGodsError(f"Unknown heavenly stem: {stem!r}")
    return STEMS_ZH.index(stem)


def stem_is_yang(stem: str) -> bool:
    """Return True if the stem is 陽 (甲丙戊庚壬)."""
    return _stem_index(stem) in _YANG_STEM_INDEXES


def stem_element(stem: str) -> str:
    """五行 of a heavenly stem."""
    return STEM_ELEMENT_ZH[_stem_index(stem)]


def ten_god_for_stem(day_master: str, stem: str) -> TenGodLabel:
    """Compute the 十神 of ``stem`` relative to ``day_master``.

    Parameters
    ----------
    day_master:
        日主 heavenly stem (天干).
    stem:
        Another heavenly stem to classify.
    """
    dm_idx = _stem_index(day_master)
    st_idx = _stem_index(stem)
    dm_el = STEM_ELEMENT_ZH[dm_idx]
    st_el = STEM_ELEMENT_ZH[st_idx]
    same_polarity = (dm_idx in _YANG_STEM_INDEXES) == (
        st_idx in _YANG_STEM_INDEXES
    )

    if st_el == dm_el:
        name = "比肩" if same_polarity else "劫財"
    elif _PRODUCES[dm_el] == st_el:
        name = "食神" if same_polarity else "傷官"
    elif _CONTROLS[dm_el] == st_el:
        name = "偏財" if same_polarity else "正財"
    elif _CONTROLS[st_el] == dm_el:
        name = "七殺" if same_polarity else "正官"
    elif _PRODUCES[st_el] == dm_el:
        name = "偏印" if same_polarity else "正印"
    else:  # pragma: no cover — five-element cycles always match one case
        raise TenGodsError(
            f"Cannot classify 十神 for day_master={day_master} stem={stem}"
        )

    meta = TEN_GOD_META[name]
    return TenGodLabel(
        stem=stem,
        name_zh=name,
        key=meta["key"],
        group_zh=meta["group_zh"],
        group_en=meta["group_en"],
        element_zh=st_el,
        same_polarity=same_polarity,
    )


def ten_gods_for_all_stems(day_master: str) -> dict[str, TenGodLabel]:
    """Map every heavenly stem (甲…癸) to its 十神 vs 日主."""
    _stem_index(day_master)  # validate
    return {stem: ten_god_for_stem(day_master, stem) for stem in STEMS_ZH}


def analyze_ten_gods(pillars: FourPillars) -> TenGodsAnalysis:
    """Label year/month/day/hour stems with 十神 relative to 日主."""
    day_master = pillars.day.ganzhi.stem
    by_stem = ten_gods_for_all_stems(day_master)
    pillar_labels = {
        "year": by_stem[pillars.year.ganzhi.stem],
        "month": by_stem[pillars.month.ganzhi.stem],
        "day": by_stem[pillars.day.ganzhi.stem],
        "hour": by_stem[pillars.hour.ganzhi.stem],
    }
    return TenGodsAnalysis(
        day_master=day_master,
        by_stem=by_stem,
        pillars=pillar_labels,
    )


def serialize_ten_gods(analysis: TenGodsAnalysis) -> Mapping[str, Any]:
    """JSON-friendly 十神 payload for ``chart_json.bazi``."""
    return analysis.to_dict()
