"""Daily transit engine — 八字流日 + 紫微流日 unified fortune (NS-32).

Computes today's 干支 (day pillar) vs the natal 八字 chart and maps
today's earthly branch to the natal 紫微 twelve-palace ring to find
which palace is activated (流日宮).

The unified fortune merges both systems into four category scores
(事業/財運/感情/健康) plus 宜忌 and an AI-ready one-liner seed.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from typing import Any

from engine.bazi.chart import BaziChart, BirthInput, cast_bazi_chart
from engine.bazi.ten_gods import TEN_GOD_META, ten_god_for_stem
from engine.calendar.stem_branch import (
    BRANCHES_ZH,
    STEMS_ZH,
    STEM_ELEMENT_ZH,
    ELEMENT_COLORS,
    GanZhi,
    day_ganzhi,
    nayin_for,
    serialize_ganzhi,
)
from engine.ziwei.chart import ZiWeiChart, cast_ziwei_chart, serialize_ziwei_chart

DAILY_TRANSIT_SCHEMA_VERSION = 1

ALGORITHM_SOURCE = (
    "流日 transit = day 干支 (sxtwl) × natal 日主 十神 + "
    "紫微 流日宮 (day branch → natal palace ring) (NS-32)"
)

PALACE_NAMES_ZH: tuple[str, ...] = (
    "命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
    "遷移", "交友", "事業", "田宅", "福德", "父母",
)

CATEGORY_IDS: tuple[str, ...] = ("career", "finance", "love", "health")
CATEGORY_NAMES_ZH: dict[str, str] = {
    "career": "事業",
    "finance": "財運",
    "love": "感情",
    "health": "健康",
}

# Palace → category affinity weights (which palace boosts which category).
_PALACE_CATEGORY_BOOST: dict[str, dict[str, int]] = {
    "命宮": {"career": 4, "finance": 2, "love": 2, "health": 4},
    "兄弟": {"career": 2, "finance": 0, "love": 4, "health": 2},
    "夫妻": {"career": 0, "finance": 0, "love": 8, "health": 0},
    "子女": {"career": 2, "finance": 2, "love": 4, "health": 2},
    "財帛": {"career": 4, "finance": 8, "love": 0, "health": 0},
    "疾厄": {"career": 0, "finance": 0, "love": 0, "health": 8},
    "遷移": {"career": 4, "finance": 2, "love": 2, "health": 2},
    "交友": {"career": 2, "finance": 2, "love": 6, "health": 0},
    "事業": {"career": 8, "finance": 4, "love": 0, "health": 0},
    "田宅": {"career": 0, "finance": 6, "love": 2, "health": 2},
    "福德": {"career": 2, "finance": 2, "love": 2, "health": 6},
    "父母": {"career": 2, "finance": 0, "love": 4, "health": 2},
}

# 十神 group → category base modifier.
_GROUP_CATEGORY_MOD: dict[str, dict[str, int]] = {
    "比劫": {"career": 6, "finance": 0, "love": 2, "health": 4},
    "食傷": {"career": 4, "finance": 4, "love": 4, "health": 0},
    "財才": {"career": 6, "finance": 8, "love": 2, "health": -2},
    "官殺": {"career": 4, "finance": 2, "love": 0, "health": -2},
    "印綬": {"career": 2, "finance": 0, "love": 4, "health": 6},
}

# 宜忌 templates by 十神 group (kept short for Co-Star style).
_YI_JI: dict[str, dict[str, list[str]]] = {
    "比劫": {
        "yi": ["合作共事", "運動社交", "整理團隊"],
        "ji": ["獨斷決策", "借貸擔保", "衝動比較"],
    },
    "食傷": {
        "yi": ["創作表達", "學習進修", "嘗試新事物"],
        "ji": ["口舌爭辯", "衝動發言", "簽約承諾"],
    },
    "財才": {
        "yi": ["理財規劃", "談判交易", "整理收支"],
        "ji": ["投機冒險", "盲目消費", "貪心不足"],
    },
    "官殺": {
        "yi": ["遵守紀律", "整理流程", "面對責任"],
        "ji": ["逃避壓力", "硬撐強辯", "忽略身體"],
    },
    "印綬": {
        "yi": ["閱讀充電", "請教前輩", "靜心冥想"],
        "ji": ["過度依賴", "拒絕行動", "空想不動"],
    },
}


class DailyTransitError(ValueError):
    """Failed daily transit computation."""


@dataclass(frozen=True, slots=True)
class DailyTransitResult:
    """Unified daily fortune from both 八字 and 紫微 systems."""

    transit_date: date
    day_ganzhi: GanZhi
    day_master: str
    ten_god_name: str
    ten_god_group: str
    liuri_palace_name: str
    liuri_palace_branch_index: int
    liuri_palace_stars: list[dict[str, Any]]
    scores: dict[str, int]
    yi_list: list[str]
    ji_list: list[str]
    one_liner: str


def _today_ganzhi(target: date) -> GanZhi:
    """Day 干支 for a calendar date using Beijing timezone."""
    dt = datetime(target.year, target.month, target.day, 12, 0)
    return day_ganzhi(dt)


def _find_liuri_palace(
    day_branch_index: int,
    palaces: list[dict[str, Any]],
) -> tuple[str, int, list[dict[str, Any]]]:
    """Map today's earthly branch to the natal 紫微 palace it activates."""
    for palace in palaces:
        if palace["branch_index"] == day_branch_index:
            return (
                palace.get("name") or palace.get("name_zh", "命宮"),
                palace["branch_index"],
                palace.get("stars", []),
            )
    return "命宮", 0, []


def _compute_scores(
    group: str,
    palace_name: str,
    day_gz: GanZhi,
    natal_day_stem_idx: int,
) -> dict[str, int]:
    """Blend 十神 group modifier + 紫微 流日宮 affinity into 0–100 scores."""
    group_mod = _GROUP_CATEGORY_MOD.get(group, {})
    palace_boost = _PALACE_CATEGORY_BOOST.get(palace_name, {})

    seed = (day_gz.sexagenary_index * 7 + natal_day_stem_idx * 3) % 17
    result: dict[str, int] = {}
    for i, cat in enumerate(CATEGORY_IDS):
        base = 62 + (seed + i * 5) % 14
        mod = group_mod.get(cat, 0)
        boost = palace_boost.get(cat, 0)
        score = base + mod + boost
        result[cat] = max(35, min(95, score))
    return result


def _one_liner(
    day_master_label: str,
    day_gz: GanZhi,
    ten_god: str,
    palace_name: str,
) -> str:
    """Co-Star-style 水墨 one-liner merging both systems."""
    return (
        f"今日{day_master_label}遇流日{day_gz.label}，"
        f"{ten_god}入{palace_name}。"
        f"順著這股氣走，不必用力。"
    )


def compute_daily_transit(
    birth: BirthInput,
    target_date: date | None = None,
    *,
    sihua_school: str = "zhongzhou",
) -> DailyTransitResult:
    """Compute unified daily fortune merging 八字流日 + 紫微流日.

    Parameters
    ----------
    birth:
        Birth data (same as chart generation).
    target_date:
        Calendar date for the transit; defaults to today (Beijing time).
    sihua_school:
        紫微 四化 school key.
    """
    if target_date is None:
        from zoneinfo import ZoneInfo
        now = datetime.now(ZoneInfo("Asia/Shanghai"))
        target_date = now.date()

    try:
        bazi = cast_bazi_chart(birth)
        ziwei = cast_ziwei_chart(birth, school=sihua_school, bazi=bazi)
    except Exception as exc:
        raise DailyTransitError(str(exc)) from exc

    day_gz = _today_ganzhi(target_date)
    day_master = bazi.pillars.day.ganzhi.stem
    day_master_element = STEM_ELEMENT_ZH[bazi.pillars.day.ganzhi.stem_index]
    day_master_label = f"{day_master}{day_master_element}"

    ten_god = ten_god_for_stem(day_master, day_gz.stem)
    group = ten_god.group_zh

    ziwei_payload = serialize_ziwei_chart(ziwei)
    palaces = ziwei_payload.get("palaces", [])
    palace_name, palace_branch, palace_stars = _find_liuri_palace(
        day_gz.branch_index, palaces
    )

    scores = _compute_scores(
        group, palace_name, day_gz, bazi.pillars.day.ganzhi.stem_index
    )

    yi_ji = _YI_JI.get(group, _YI_JI["印綬"])
    one_liner = _one_liner(day_master_label, day_gz, ten_god.name_zh, palace_name)

    return DailyTransitResult(
        transit_date=target_date,
        day_ganzhi=day_gz,
        day_master=day_master_label,
        ten_god_name=ten_god.name_zh,
        ten_god_group=group,
        liuri_palace_name=palace_name,
        liuri_palace_branch_index=palace_branch,
        liuri_palace_stars=palace_stars,
        scores=scores,
        yi_list=yi_ji["yi"],
        ji_list=yi_ji["ji"],
        one_liner=one_liner,
    )


def serialize_daily_transit(result: DailyTransitResult) -> dict[str, Any]:
    """Serialize a DailyTransitResult for API response."""
    gz_payload = serialize_ganzhi(result.day_ganzhi)

    categories = []
    for cat_id in CATEGORY_IDS:
        categories.append({
            "id": cat_id,
            "name_zh": CATEGORY_NAMES_ZH[cat_id],
            "score": result.scores[cat_id],
        })

    return {
        "version": DAILY_TRANSIT_SCHEMA_VERSION,
        "schema": "daily_transit",
        "algorithm": ALGORITHM_SOURCE,
        "transit_date": result.transit_date.isoformat(),
        "day_ganzhi": gz_payload,
        "day_master": result.day_master,
        "bazi_transit": {
            "ten_god": result.ten_god_name,
            "ten_god_group": result.ten_god_group,
        },
        "ziwei_transit": {
            "liuri_palace": result.liuri_palace_name,
            "liuri_palace_branch_index": result.liuri_palace_branch_index,
            "liuri_palace_stars": result.liuri_palace_stars,
        },
        "categories": categories,
        "yi": result.yi_list,
        "ji": result.ji_list,
        "one_liner": result.one_liner,
    }
