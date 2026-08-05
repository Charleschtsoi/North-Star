"""紫微斗數 engine package.

Submodules
----------
- ``palaces`` — 命宮 / 身宮 positioning and 十二宮 layout (NS-13)
- ``bureau`` — 五行局判定 from Life Palace stem-branch (NS-14)
"""

from engine.ziwei.bureau import (
    WuXingJu,
    determine_bureau,
    life_palace_ganzhi,
    serialize_bureau,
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
    "PALACE_NAMES_ZH",
    "PalaceLayout",
    "PalaceSlot",
    "WuXingJu",
    "determine_bureau",
    "life_palace_ganzhi",
    "locate_body_palace",
    "locate_life_palace",
    "layout_palaces",
    "serialize_bureau",
    "serialize_palace_layout",
]
