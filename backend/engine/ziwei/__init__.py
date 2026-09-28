"""紫微斗數 engine package.

Submodules
----------
- ``palaces`` — 命宮 / 身宮 positioning and 十二宮 layout (NS-13)
- ``bureau`` — 五行局判定 from Life Palace stem-branch (NS-14)
- ``major_stars`` — 十四主星 placement from 五行局 + lunar day (NS-15)
- ``auxiliary_stars`` — 輔星 / 煞星 placement (NS-16)
- ``sihua`` — 四化飛星 (中州派 birth-year 祿權科忌) (NS-17)
- ``palace_sihua`` — 宮干四化 self + inward overlay (NS-49)
- ``brightness`` — 星曜亮度 lookup (廟旺得利平不陷) (NS-18)
- ``transits`` — 大限 / 流年 / 流月 / 流日 overlays (NS-19)
- ``chart`` — full 紫微 chart cast for dual-chart API
- ``dingpan`` — 定盤輔助 adjacent 時辰 comparison (NS-23)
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
from engine.ziwei.brightness import (
    BRIGHTNESS_LEVELS,
    BrightnessChart,
    StarBrightness,
    annotate_major_stars,
    brightness_levels_catalog,
    brightness_table,
    lookup_brightness,
    serialize_brightness,
    tag_stars_with_brightness,
)
from engine.ziwei.bureau import (
    WuXingJu,
    determine_bureau,
    life_palace_ganzhi,
    serialize_bureau,
)
from engine.ziwei.chart import (
    ZiWeiChart,
    ZiWeiChartError,
    cast_ziwei_chart,
    serialize_ziwei_chart,
)
# dingpan imports dual lazily; load after chart to keep package init acyclic.
from engine.ziwei.dingpan import (
    DingpanError,
    DingpanVariant,
    adjacent_shichen_indices,
    compare_adjacent_shichen,
    representative_hour_for_shichen,
    serialize_dingpan,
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
from engine.ziwei.palace_sihua import (
    PalaceSiHuaChart,
    compute_palace_sihua,
    opposite_branch_index,
    serialize_palace_sihua,
)
from engine.ziwei.sihua import (
    DEFAULT_SCHOOL,
    SiHuaChart,
    SiHuaTransform,
    compute_sihua,
    default_custom_table,
    normalize_custom_table,
    sanhe_table,
    school_catalog,
    serialize_sihua,
    tag_stars_with_sihua,
    zhongzhou_table,
)
from engine.ziwei.transits import (
    DaxianDecade,
    TransitOverlay,
    ZiWeiTransitError,
    ZiWeiTransitTimeline,
    build_daxian_timeline,
    build_transits_from_chart,
    daxian_direction,
    flag_current_periods,
    liunian_for_decade,
    liuri_for_date,
    liuyue_for_year,
    overlay_for_daxian,
    overlay_for_period,
    rotate_palaces_from_life_branch,
    serialize_timeline,
)

__all__ = [
    "AUXILIARY_STARS_ZH",
    "BRIGHTNESS_LEVELS",
    "DEFAULT_SCHOOL",
    "MAJOR_STARS_ZH",
    "MALEFIC_STARS_ZH",
    "MVP_STARS_ZH",
    "PALACE_NAMES_ZH",
    "PHASE2_MISC_STARS_ZH",
    "AuxStarPlacement",
    "AuxiliaryStarChart",
    "BrightnessChart",
    "DaxianDecade",
    "DingpanError",
    "DingpanVariant",
    "MajorStarChart",
    "PalaceLayout",
    "PalaceSiHuaChart",
    "PalaceSlot",
    "SiHuaChart",
    "SiHuaTransform",
    "StarBrightness",
    "StarPlacement",
    "TransitOverlay",
    "WuXingJu",
    "ZiWeiChart",
    "ZiWeiChartError",
    "ZiWeiTransitError",
    "ZiWeiTransitTimeline",
    "adjacent_shichen_indices",
    "annotate_major_stars",
    "brightness_levels_catalog",
    "brightness_table",
    "build_daxian_timeline",
    "build_transits_from_chart",
    "cast_ziwei_chart",
    "compare_adjacent_shichen",
    "compute_palace_sihua",
    "compute_sihua",
    "daxian_direction",
    "determine_bureau",
    "flag_current_periods",
    "life_palace_ganzhi",
    "liunian_for_decade",
    "liuri_for_date",
    "liuyue_for_year",
    "locate_body_palace",
    "locate_life_palace",
    "locate_tianfu",
    "locate_ziwei",
    "layout_palaces",
    "lookup_brightness",
    "opposite_branch_index",
    "overlay_for_daxian",
    "overlay_for_period",
    "place_auxiliary_stars",
    "place_major_stars",
    "representative_hour_for_shichen",
    "rotate_palaces_from_life_branch",
    "default_custom_table",
    "normalize_custom_table",
    "sanhe_table",
    "school_catalog",
    "serialize_auxiliary_stars",
    "serialize_brightness",
    "serialize_bureau",
    "serialize_dingpan",
    "serialize_major_stars",
    "serialize_palace_layout",
    "serialize_palace_sihua",
    "serialize_sihua",
    "serialize_timeline",
    "serialize_ziwei_chart",
    "star_set_catalog",
    "tag_stars_with_brightness",
    "tag_stars_with_sihua",
    "zhongzhou_table",
]
