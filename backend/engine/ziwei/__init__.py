"""紫微斗數 engine package.

Submodules
----------
- ``palaces`` — 命宮 / 身宮 positioning and 十二宮 layout (NS-13)
- ``bureau`` — 五行局判定 from Life Palace stem-branch (NS-14)
- ``major_stars`` — 十四主星 placement from 五行局 + lunar day (NS-15)
- ``auxiliary_stars`` — 輔星 / 煞星 placement (NS-16)
- ``sihua`` — 四化飛星 (中州派 birth-year 祿權科忌) (NS-17)
"""

from engine.ziwei.auxiliary_stars import (
    AUXILIARY_STARS_ZH,
    MALEFIC_STARS_ZH,
    MVP_STARS_ZH,
    PHASE2_MISC_STARS_ZH,
    AuxStarPlacement,
    AuxiliaryStarChart,
    place_auxiliary_stars,
    serialize_auxiliary_stars,
    star_set_catalog,
)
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
from engine.ziwei.sihua import (
    DEFAULT_SCHOOL,
    SiHuaChart,
    SiHuaTransform,
    compute_sihua,
    school_catalog,
    serialize_sihua,
    tag_stars_with_sihua,
    zhongzhou_table,
)
from engine.ziwei.chart import (
    ZiWeiChart,
    ZiWeiChartError,
    cast_ziwei_chart,
    serialize_ziwei_chart,
)

__all__ = [
    "AUXILIARY_STARS_ZH",
    "DEFAULT_SCHOOL",
    "MAJOR_STARS_ZH",
    "MALEFIC_STARS_ZH",
    "MVP_STARS_ZH",
    "PALACE_NAMES_ZH",
    "PHASE2_MISC_STARS_ZH",
    "AuxStarPlacement",
    "AuxiliaryStarChart",
    "MajorStarChart",
    "PalaceLayout",
    "PalaceSlot",
    "SiHuaChart",
    "SiHuaTransform",
    "StarPlacement",
    "WuXingJu",
    "ZiWeiChart",
    "ZiWeiChartError",
    "cast_ziwei_chart",
    "compute_sihua",
    "determine_bureau",
    "life_palace_ganzhi",
    "locate_body_palace",
    "locate_life_palace",
    "locate_tianfu",
    "locate_ziwei",
    "layout_palaces",
    "place_auxiliary_stars",
    "place_major_stars",
    "school_catalog",
    "serialize_auxiliary_stars",
    "serialize_bureau",
    "serialize_major_stars",
    "serialize_palace_layout",
    "serialize_sihua",
    "serialize_ziwei_chart",
    "star_set_catalog",
    "tag_stars_with_sihua",
    "zhongzhou_table",
]
