"""紫微斗數 engine package.

Submodules
----------
- ``palaces`` — 命宮 / 身宮 positioning and 十二宮 layout (NS-13)
"""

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
    "locate_body_palace",
    "locate_life_palace",
    "layout_palaces",
    "serialize_palace_layout",
]
