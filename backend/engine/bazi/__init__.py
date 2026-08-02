"""八字 (BaZi / Four Pillars) engine package.

NS-09: 四柱排盤 core. NS-10: 十神 / 五行力量 / 日主強弱. Later: 大運.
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
    "Gender",
    "analyze_element_strength",
    "analyze_ten_gods",
    "cast_bazi_chart",
    "classify_day_master_strength",
    "score_day_master_strength",
    "score_five_elements",
    "serialize_bazi_chart",
    "ten_god_for_stem",
    "ten_gods_for_all_stems",
]
