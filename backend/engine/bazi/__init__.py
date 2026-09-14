"""八字 (BaZi / Four Pillars) engine package.

NS-09: 四柱排盤 core. NS-10: 十神 / 五行力量 / 日主強弱. NS-11: 大運 / 流年 / 流月.
"""

from engine.bazi.chart import (
    BAZI_CHART_SCHEMA_VERSION,
    BaziChart,
    BaziChartError,
    BirthInput,
    CalendarKind,
    Gender,
    cast_bazi_chart,
    serialize_bazi_chart,
)
from engine.bazi.dayun import (
    ALGORITHM_SOURCE as DAYUN_ALGORITHM,
    DayunDecade,
    DayunError,
    DayunTimeline,
    LiunianYear,
    LiuyueMonth,
    build_dayun_from_chart_dict,
    build_dayun_timeline,
    dayun_direction,
    flag_current_periods,
    liunian_for_decade,
    liuyue_for_year,
    serialize_dayun_timeline,
)
from engine.bazi.strength import (
    analyze_element_strength,
    classify_day_master_strength,
    score_day_master_strength,
    score_five_elements,
)
from engine.bazi.ten_gods import (
    analyze_ten_gods,
    ten_god_for_stem,
    ten_gods_for_all_stems,
)

__all__ = [
    "BAZI_CHART_SCHEMA_VERSION",
    "BaziChart",
    "BaziChartError",
    "BirthInput",
    "CalendarKind",
    "DAYUN_ALGORITHM",
    "DayunDecade",
    "DayunError",
    "DayunTimeline",
    "Gender",
    "LiunianYear",
    "LiuyueMonth",
    "analyze_element_strength",
    "analyze_ten_gods",
    "build_dayun_from_chart_dict",
    "build_dayun_timeline",
    "cast_bazi_chart",
    "classify_day_master_strength",
    "dayun_direction",
    "flag_current_periods",
    "liunian_for_decade",
    "liuyue_for_year",
    "score_day_master_strength",
    "score_five_elements",
    "serialize_bazi_chart",
    "serialize_dayun_timeline",
    "ten_god_for_stem",
    "ten_gods_for_all_stems",
]
