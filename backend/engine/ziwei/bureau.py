"""紫微 — 五行局判定 (NS-14).

Product Spec §5.3 step 4:
determine the five-element bureau (五行局) from the Life Palace
stem-branch so 紫微星 placement and 大限 timing use the correct
局數 (水二 / 木三 / 金四 / 土五 / 火六).

Algorithm (命宮干支納音)
-----------------------
1. Take the birth-year heavenly stem (年干) and the 命宮 earthly branch
   (from NS-13 ``ming_gong_position``).
2. Assign the Life Palace heavenly stem via 五虎遁 — same stem sequence
   used for month pillars starting at 寅.
3. Look up the 納音五行 of that 命宮干支 (shared NS-08 table).
4. Map element → bureau number:

       水 → 水二局 (2)
       木 → 木三局 (3)
       金 → 金四局 (4)
       土 → 土五局 (5)
       火 → 火六局 (6)

Year stem should come from the shared stem-branch layer (Product Spec
§5.2). Jordan Matrix mock ``wuxing_ju: 木三局`` is product narrative and
is not treated as an engine golden when it conflicts with 納音.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any

from engine.calendar.stem_branch import (
    BRANCHES_ZH,
    ELEMENT_COLORS,
    STEMS_ZH,
    GanZhi,
    Nayin,
    nayin_for,
)

ALGORITHM_SOURCE = (
    "命宮干支 via 五虎遁(年干)+命宮地支 → 納音五行 → "
    "水二/木三/金四/土五/火六 (NS-14)"
)

# 寅 = branch index 2 — 五虎遁 anchors here.
_YIN_BRANCH_INDEX = 2

# 五虎遁: year stem index → 寅-palace stem index (甲己丙作首…).
_YEAR_STEM_TO_YIN_STEM: dict[int, int] = {
    0: 2,  # 甲 → 丙寅
    5: 2,  # 己 → 丙寅
    1: 4,  # 乙 → 戊寅
    6: 4,  # 庚 → 戊寅
    2: 6,  # 丙 → 庚寅
    7: 6,  # 辛 → 庚寅
    3: 8,  # 丁 → 壬寅
    8: 8,  # 壬 → 壬寅
    4: 0,  # 戊 → 甲寅
    9: 0,  # 癸 → 甲寅
}

# 納音五行 → 局數 (Product Spec §5.3).
ELEMENT_TO_BUREAU_NUMBER: dict[str, int] = {
    "水": 2,
    "木": 3,
    "金": 4,
    "土": 5,
    "火": 6,
}

BUREAU_NAME_ZH: dict[int, str] = {
    2: "水二局",
    3: "木三局",
    4: "金四局",
    5: "土五局",
    6: "火六局",
}

BUREAU_NAME_EN: dict[int, str] = {
    2: "Water Bureau 2",
    3: "Wood Bureau 3",
    4: "Metal Bureau 4",
    5: "Earth Bureau 5",
    6: "Fire Bureau 6",
}

BUREAU_ELEMENT_ZH: dict[int, str] = {
    2: "水",
    3: "木",
    4: "金",
    5: "土",
    6: "火",
}


class ZiWeiBureauError(ValueError):
    """Invalid year stem / 命宮 branch input for 五行局."""


@dataclass(frozen=True, slots=True)
class WuXingJu:
    """五行局 result for a Life Palace stem-branch.

    Attributes
    ----------
    number:
        Bureau number ``2|3|4|5|6``.
    name_zh:
        Traditional Chinese label (e.g. ``木三局``).
    name_en:
        Short English label.
    element_zh:
        納音五行 character that selected the bureau.
    life_palace_ganzhi:
        命宮干支 used for the 納音 lookup.
    nayin:
        納音 of ``life_palace_ganzhi``.
    year_stem_index:
        Birth-year heavenly stem index that drove 五虎遁.
    ming_gong_position:
        Life Palace earthly-branch index (子=0…亥=11).
    """

    number: int
    name_zh: str
    name_en: str
    element_zh: str
    life_palace_ganzhi: GanZhi
    nayin: Nayin
    year_stem_index: int
    ming_gong_position: int

    @property
    def year_stem(self) -> str:
        """Birth-year 天干 character."""
        return STEMS_ZH[self.year_stem_index]

    @property
    def ming_gong_branch(self) -> str:
        """命宮 地支 character."""
        return BRANCHES_ZH[self.ming_gong_position]


def _coerce_stem_index(year_stem: int | str) -> int:
    if isinstance(year_stem, str):
        if year_stem not in STEMS_ZH:
            raise ZiWeiBureauError(f"Unknown year stem: {year_stem!r}")
        return STEMS_ZH.index(year_stem)
    if not isinstance(year_stem, int) or isinstance(year_stem, bool):
        raise ZiWeiBureauError(f"year_stem must be int 0–9 or 天干 char, got {year_stem!r}")
    if not 0 <= year_stem <= 9:
        raise ZiWeiBureauError(f"year_stem index must be 0–9, got {year_stem}")
    return year_stem


def _coerce_branch_index(ming_gong: int | str) -> int:
    if isinstance(ming_gong, str):
        if ming_gong not in BRANCHES_ZH:
            raise ZiWeiBureauError(f"Unknown 命宮 branch: {ming_gong!r}")
        return BRANCHES_ZH.index(ming_gong)
    if not isinstance(ming_gong, int) or isinstance(ming_gong, bool):
        raise ZiWeiBureauError(
            f"ming_gong_position must be int 0–11 or 地支 char, got {ming_gong!r}"
        )
    if not 0 <= ming_gong <= 11:
        raise ZiWeiBureauError(f"ming_gong_position must be 0–11, got {ming_gong}")
    return ming_gong


def yin_palace_stem_index(year_stem: int | str) -> int:
    """Return the heavenly-stem index on the 寅 palace via 五虎遁."""
    stem_i = _coerce_stem_index(year_stem)
    return _YEAR_STEM_TO_YIN_STEM[stem_i]


def life_palace_stem_index(
    year_stem: int | str,
    ming_gong_position: int | str,
) -> int:
    """Derive 命宮天干 index from year stem + Life Palace branch.

    Stems advance forward from 寅 along the earthly-branch ring.
    """
    yin_stem = yin_palace_stem_index(year_stem)
    branch_i = _coerce_branch_index(ming_gong_position)
    offset = (branch_i - _YIN_BRANCH_INDEX) % 12
    return (yin_stem + offset) % 10


def life_palace_ganzhi(
    year_stem: int | str,
    ming_gong_position: int | str,
) -> GanZhi:
    """Return the 命宮干支 pair used for 五行局 納音."""
    branch_i = _coerce_branch_index(ming_gong_position)
    stem_i = life_palace_stem_index(year_stem, branch_i)
    return GanZhi(stem_index=stem_i, branch_index=branch_i)


def bureau_number_for_element(element_zh: str) -> int:
    """Map a 納音五行 character to bureau number ``2–6``."""
    try:
        return ELEMENT_TO_BUREAU_NUMBER[element_zh]
    except KeyError as exc:
        raise ZiWeiBureauError(f"Unknown 五行 element: {element_zh!r}") from exc


def determine_bureau(
    year_stem: int | str,
    ming_gong_position: int | str,
) -> WuXingJu:
    """Determine 五行局 from Life Palace stem-branch rules.

    Parameters
    ----------
    year_stem:
        Birth-year heavenly stem index ``0–9`` or character (甲…癸).
    ming_gong_position:
        Life Palace earthly-branch index ``0–11`` or character (子…亥),
        matching NS-13 ``ming_gong_position``.
    """
    stem_i = _coerce_stem_index(year_stem)
    branch_i = _coerce_branch_index(ming_gong_position)
    gz = life_palace_ganzhi(stem_i, branch_i)
    nayin = nayin_for(gz)
    number = bureau_number_for_element(nayin.element_zh)
    return WuXingJu(
        number=number,
        name_zh=BUREAU_NAME_ZH[number],
        name_en=BUREAU_NAME_EN[number],
        element_zh=nayin.element_zh,
        life_palace_ganzhi=gz,
        nayin=nayin,
        year_stem_index=stem_i,
        ming_gong_position=branch_i,
    )


def serialize_bureau(bureau: WuXingJu) -> dict[str, Any]:
    """Serialize 五行局 for ``chart_json.ziwei.wuxing_ju`` / API.

    Shape matches the Jordan Matrix doc fields ``name`` + ``number``,
    with extra provenance for debugging and LLM grounding.
    """
    gz = bureau.life_palace_ganzhi
    return {
        "algorithm": ALGORITHM_SOURCE,
        "name": bureau.name_zh,
        "name_zh": bureau.name_zh,
        "name_en": bureau.name_en,
        "number": bureau.number,
        "element_zh": bureau.element_zh,
        "element": dict(ELEMENT_COLORS[bureau.element_zh]),
        "year_stem": bureau.year_stem,
        "year_stem_index": bureau.year_stem_index,
        "ming_gong_position": bureau.ming_gong_position,
        "ming_gong_branch": bureau.ming_gong_branch,
        "life_palace_ganzhi": {
            "label": gz.label,
            "stem": gz.stem,
            "stem_index": gz.stem_index,
            "branch": gz.branch,
            "branch_index": gz.branch_index,
            "sexagenary_index": gz.sexagenary_index,
        },
        "nayin": {
            "name_zh": bureau.nayin.name_zh,
            "element_zh": bureau.nayin.element_zh,
            "sexagenary_index": bureau.nayin.sexagenary_index,
            "element": bureau.nayin.element_meta,
        },
    }


def bureau_catalog() -> list[dict[str, Any]]:
    """Return the five canonical 五行局 entries (Traditional Chinese)."""
    return [
        {
            "number": n,
            "name_zh": BUREAU_NAME_ZH[n],
            "name_en": BUREAU_NAME_EN[n],
            "element_zh": BUREAU_ELEMENT_ZH[n],
        }
        for n in (2, 3, 4, 5, 6)
    ]
