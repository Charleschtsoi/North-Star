"""紫微斗數 engine package.

Submodules
----------
- ``palaces`` — 命宮 / 身宮 positioning and 十二宮 layout (NS-13)
- ``bureau`` — 五行局判定 from Life Palace stem-branch (NS-14)
- ``major_stars`` — 十四主星 placement from 五行局 + lunar day (NS-15)
"""

from engine.ziwei.bureau import (
    WuXingJu,
    determine_bureau,
    life_palace_ganzhi,
    serialize_bureau,
)
from engine.ziwei.major_stars import (
    MAJOR_STARS_ZH,
    MajorStarChart,
    StarPlacement,
    locate_tianfu,
    locate_ziwei,
    place_major_stars,
    serialize_major_stars,
)
from engine.ziwei.palaces import (
    PALACE_NAMES_ZH,
    PalaceLayout,
    PalaceSlot,
    locate_body_palace,
    locate_life_palace,
    layout_palaces,
    serialize_palace_layout,
)

__all__ = [
    "MAJOR_STARS_ZH",
    "PALACE_NAMES_ZH",
    "MajorStarChart",
    "PalaceLayout",
    "PalaceSlot",
    "StarPlacement",
    "WuXingJu",
    "determine_bureau",
    "life_palace_ganzhi",
    "locate_body_palace",
    "locate_life_palace",
    "locate_tianfu",
    "locate_ziwei",
    "layout_palaces",
    "place_major_stars",
    "serialize_bureau",
    "serialize_major_stars",
    "serialize_palace_layout",
]
