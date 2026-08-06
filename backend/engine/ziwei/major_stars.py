"""紫微 — 十四主星 placement (NS-15).

Product Spec §5.3 steps 5–6 / Tech Spec ``star_placer``:
locate 紫微 from 五行局 + lunar day, then arrange the Emperor series
(紫微系) and Treasury series (天府系) across the twelve earthly-branch
cells.

Algorithm
---------
1. **安紫微:** Classical 「局數除日數」 rule (Wikipedia / 安星訣):

       k = ceil(lunar_day / bureau_number)
       X = k * bureau_number - lunar_day
       N = k - X  if X odd else k + X
       if N <= 0: N += 12
       紫微 = count N steps from 寅 (inclusive)

2. **紫微系 (逆行):** 紫微 → 天機 (−1) → skip → 太陽 (−3) → 武曲 (−4)
   → 天同 (−5) → skip 2 → 廉貞 (−8)

3. **天府:** Mirror of 紫微 across the 寅–申 axis:
   ``tian_fu = (4 - zi_wei) % 12`` with 子=0.

4. **天府系 (順行):** 天府 → 太陰 (+1) → 貪狼 (+2) → 巨門 (+3)
   → 天相 (+4) → 天梁 (+5) → 七殺 (+6) → skip 3 → 破軍 (+10)

Branch indices match the shared stem-branch layer (``子=0`` … ``亥=11``).
``zi_wei_position`` is the earthly-branch index of 紫微 (charts table).
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Mapping

from engine.calendar.stem_branch import BRANCHES_ZH

ALGORITHM_SOURCE = (
    "安紫微: ceil(日/局)→奇偶差數自寅定位; "
    "紫微系逆布; 天府=(4-紫微)%12; 天府系順布 (NS-15)"
)

# 寅 = branch index 2 — 安紫微 counts from here.
_YIN_BRANCH_INDEX = 2

# Canonical 14 major stars (Traditional Chinese), Emperor then Treasury.
MAJOR_STARS_ZH: tuple[str, ...] = (
    "紫微",
    "天機",
    "太陽",
    "武曲",
    "天同",
    "廉貞",
    "天府",
    "太陰",
    "貪狼",
    "巨門",
    "天相",
    "天梁",
    "七殺",
    "破軍",
)

ZIWEI_SERIES_ZH: tuple[str, ...] = (
    "紫微",
    "天機",
    "太陽",
    "武曲",
    "天同",
    "廉貞",
)

TIANFU_SERIES_ZH: tuple[str, ...] = (
    "天府",
    "太陰",
    "貪狼",
    "巨門",
    "天相",
    "天梁",
    "七殺",
    "破軍",
)

# Stable snake_case IDs for JSON / LLM grounding.
MAJOR_STAR_IDS: dict[str, str] = {
    "紫微": "zi_wei",
    "天機": "tian_ji",
    "太陽": "tai_yang",
    "武曲": "wu_qu",
    "天同": "tian_tong",
    "廉貞": "lian_zhen",
    "天府": "tian_fu",
    "太陰": "tai_yin",
    "貪狼": "tan_lang",
    "巨門": "ju_men",
    "天相": "tian_xiang",
    "天梁": "tian_liang",
    "七殺": "qi_sha",
    "破軍": "po_jun",
}

# Offsets from 紫微 (逆) / 天府 (順) for each series star.
_ZIWEI_SERIES_OFFSETS: dict[str, int] = {
    "紫微": 0,
    "天機": -1,
    "太陽": -3,
    "武曲": -4,
    "天同": -5,
    "廉貞": -8,
}

_TIANFU_SERIES_OFFSETS: dict[str, int] = {
    "天府": 0,
    "太陰": 1,
    "貪狼": 2,
    "巨門": 3,
    "天相": 4,
    "天梁": 5,
    "七殺": 6,
    "破軍": 10,
}


class ZiWeiMajorStarError(ValueError):
    """Invalid bureau / lunar-day input for 十四主星 placement."""


@dataclass(frozen=True, slots=True)
class StarPlacement:
    """One major star on an earthly-branch cell.

    Attributes
    ----------
    name_zh:
        Traditional Chinese star name (e.g. ``紫微``).
    star_id:
        Stable snake_case identifier.
    series:
        ``ziwei`` (紫微系) or ``tianfu`` (天府系).
    branch_index:
        Earthly-branch cell ``0–11`` (子…亥).
    branch:
        Earthly-branch character (地支).
    """

    name_zh: str
    star_id: str
    series: str
    branch_index: int
    branch: str


@dataclass(frozen=True, slots=True)
class MajorStarChart:
    """Complete 十四主星 layout for one 五行局 + lunar day.

    Attributes
    ----------
    bureau_number:
        五行局 number ``2|3|4|5|6``.
    lunar_day:
        Lunar birth day ``1–30``.
    zi_wei_position:
        Earthly-branch index of 紫微.
    tian_fu_position:
        Earthly-branch index of 天府.
    stars:
        Mapping of Chinese star name → ``StarPlacement``.
    """

    bureau_number: int
    lunar_day: int
    zi_wei_position: int
    tian_fu_position: int
    stars: Mapping[str, StarPlacement]

    @property
    def zi_wei_branch(self) -> str:
        """紫微 地支 character."""
        return BRANCHES_ZH[self.zi_wei_position]

    @property
    def tian_fu_branch(self) -> str:
        """天府 地支 character."""
        return BRANCHES_ZH[self.tian_fu_position]


def _coerce_bureau_number(bureau_number: int) -> int:
    if not isinstance(bureau_number, int) or isinstance(bureau_number, bool):
        raise ZiWeiMajorStarError(
            f"bureau_number must be int 2–6, got {bureau_number!r}"
        )
    if bureau_number not in (2, 3, 4, 5, 6):
        raise ZiWeiMajorStarError(
            f"bureau_number must be one of 2,3,4,5,6, got {bureau_number}"
        )
    return bureau_number


def _coerce_lunar_day(lunar_day: int) -> int:
    if not isinstance(lunar_day, int) or isinstance(lunar_day, bool):
        raise ZiWeiMajorStarError(
            f"lunar_day must be int 1–30, got {lunar_day!r}"
        )
    if not 1 <= lunar_day <= 30:
        raise ZiWeiMajorStarError(f"lunar_day must be 1–30, got {lunar_day}")
    return lunar_day


def locate_ziwei(bureau_number: int, lunar_day: int) -> int:
    """Return the earthly-branch index (子=0…亥=11) of 紫微.

    Uses the classical 局數 / 生日 odd-even difference formula starting
    at 寅.
    """
    ju = _coerce_bureau_number(bureau_number)
    day = _coerce_lunar_day(lunar_day)
    # k = ceil(day / ju)
    k = (day + ju - 1) // ju
    diff = k * ju - day
    if diff % 2 == 1:
        steps = k - diff
    else:
        steps = k + diff
    if steps <= 0:
        steps += 12
    return (_YIN_BRANCH_INDEX + steps - 1) % 12


def locate_tianfu(zi_wei_position: int) -> int:
    """Return 天府 branch index mirrored from 紫微 across 寅–申.

    ``tian_fu = (4 - zi_wei) % 12`` with 子=0 (紫微寅↔天府寅, 卯↔丑, …).
    """
    if not isinstance(zi_wei_position, int) or isinstance(zi_wei_position, bool):
        raise ZiWeiMajorStarError(
            f"zi_wei_position must be int 0–11, got {zi_wei_position!r}"
        )
    if not 0 <= zi_wei_position <= 11:
        raise ZiWeiMajorStarError(
            f"zi_wei_position must be 0–11, got {zi_wei_position}"
        )
    return (4 - zi_wei_position) % 12


def _placement(name_zh: str, series: str, branch_index: int) -> StarPlacement:
    return StarPlacement(
        name_zh=name_zh,
        star_id=MAJOR_STAR_IDS[name_zh],
        series=series,
        branch_index=branch_index,
        branch=BRANCHES_ZH[branch_index],
    )


def place_ziwei_series(zi_wei_position: int) -> dict[str, StarPlacement]:
    """Place 紫微系 stars reverse from the 紫微 anchor."""
    if not 0 <= zi_wei_position <= 11:
        raise ZiWeiMajorStarError(
            f"zi_wei_position must be 0–11, got {zi_wei_position}"
        )
    out: dict[str, StarPlacement] = {}
    for name, offset in _ZIWEI_SERIES_OFFSETS.items():
        idx = (zi_wei_position + offset) % 12
        out[name] = _placement(name, "ziwei", idx)
    return out


def place_tianfu_series(tian_fu_position: int) -> dict[str, StarPlacement]:
    """Place 天府系 stars forward from the 天府 anchor."""
    if not 0 <= tian_fu_position <= 11:
        raise ZiWeiMajorStarError(
            f"tian_fu_position must be 0–11, got {tian_fu_position}"
        )
    out: dict[str, StarPlacement] = {}
    for name, offset in _TIANFU_SERIES_OFFSETS.items():
        idx = (tian_fu_position + offset) % 12
        out[name] = _placement(name, "tianfu", idx)
    return out


def place_major_stars(bureau_number: int, lunar_day: int) -> MajorStarChart:
    """Place all 14 major stars for a 五行局 + lunar day.

    Parameters
    ----------
    bureau_number:
        五行局 number from NS-14 ``WuXingJu.number`` (``2–6``).
    lunar_day:
        Lunar calendar birth day ``1–30`` (after 真太陽時 / 農曆 conversion).
    """
    ju = _coerce_bureau_number(bureau_number)
    day = _coerce_lunar_day(lunar_day)
    ziwei = locate_ziwei(ju, day)
    tianfu = locate_tianfu(ziwei)
    stars: dict[str, StarPlacement] = {}
    stars.update(place_ziwei_series(ziwei))
    stars.update(place_tianfu_series(tianfu))
    # Preserve canonical order in the mapping for deterministic iteration.
    ordered = {name: stars[name] for name in MAJOR_STARS_ZH}
    return MajorStarChart(
        bureau_number=ju,
        lunar_day=day,
        zi_wei_position=ziwei,
        tian_fu_position=tianfu,
        stars=ordered,
    )


def stars_by_branch(chart: MajorStarChart) -> dict[int, list[str]]:
    """Group major-star names by earthly-branch index (空宮 → empty list)."""
    grouped: dict[int, list[str]] = {i: [] for i in range(12)}
    for name in MAJOR_STARS_ZH:
        grouped[chart.stars[name].branch_index].append(name)
    return grouped


def serialize_major_stars(chart: MajorStarChart) -> dict[str, Any]:
    """Serialize 十四主星 for ``chart_json.ziwei`` / API.

    Includes ``zi_wei_position`` (charts column) and per-palace star lists
    keyed by branch index for grid rendering.
    """
    by_branch = stars_by_branch(chart)
    return {
        "algorithm": ALGORITHM_SOURCE,
        "bureau_number": chart.bureau_number,
        "lunar_day": chart.lunar_day,
        "zi_wei_position": chart.zi_wei_position,
        "zi_wei_branch": chart.zi_wei_branch,
        "tian_fu_position": chart.tian_fu_position,
        "tian_fu_branch": chart.tian_fu_branch,
        "major_stars": [
            {
                "id": chart.stars[name].star_id,
                "name": name,
                "name_zh": name,
                "series": chart.stars[name].series,
                "branch_index": chart.stars[name].branch_index,
                "branch": chart.stars[name].branch,
                "class": "major",
            }
            for name in MAJOR_STARS_ZH
        ],
        "by_branch": {
            str(i): list(names) for i, names in by_branch.items()
        },
    }


def major_stars_catalog() -> list[dict[str, Any]]:
    """Return the fourteen major stars with series membership."""
    catalog: list[dict[str, Any]] = []
    for name in ZIWEI_SERIES_ZH:
        catalog.append(
            {
                "id": MAJOR_STAR_IDS[name],
                "name_zh": name,
                "series": "ziwei",
                "series_zh": "紫微系",
            }
        )
    for name in TIANFU_SERIES_ZH:
        catalog.append(
            {
                "id": MAJOR_STAR_IDS[name],
                "name_zh": name,
                "series": "tianfu",
                "series_zh": "天府系",
            }
        )
    return catalog
