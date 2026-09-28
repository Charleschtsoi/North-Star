"""紫微 — birth → full chart orchestrator (NS-20 glue).

Composes NS-13…NS-17 modules into one serializable 紫微命盤 after the
shared calendar / 真太陽時 / 四柱 path used by 八字 (NS-09).
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Mapping

from engine.bazi.chart import BaziChart, BirthInput, cast_bazi_chart
from engine.calendar.stem_branch import hour_branch_index
from engine.ziwei.auxiliary_stars import (
    place_auxiliary_stars,
    serialize_auxiliary_stars,
)
from engine.ziwei.brightness import (
    annotate_major_stars,
    serialize_brightness,
    tag_stars_with_brightness,
)
from engine.ziwei.bureau import determine_bureau, serialize_bureau
from engine.ziwei.major_stars import place_major_stars, serialize_major_stars
from engine.ziwei.palaces import layout_palaces, serialize_palace_layout
from engine.ziwei.palace_sihua import (
    compute_palace_sihua,
    serialize_palace_sihua,
    tag_stars_with_palace_sihua,
)
from engine.ziwei.sihua import (
    DEFAULT_SCHOOL,
    compute_sihua,
    serialize_sihua,
    tag_stars_with_sihua,
)

ZIWEI_CHART_SCHEMA_VERSION = 1

ALGORITHM_SOURCE = (
    "紫微排盤 = 八字真太陽時/農曆 + NS-13 十二宮 + NS-14 五行局 + "
    "NS-15 十四主星 + NS-16 輔煞 + NS-17 四化 + NS-18 亮度 + "
    "NS-49 宮干四化 (NS-20/NS-29)"
)


class ZiWeiChartError(ValueError):
    """Invalid input or failed 紫微排盤 composition."""


@dataclass(frozen=True, slots=True)
class ZiWeiChart:
    """Full 紫微 chart pieces for one birth."""

    bazi: BaziChart
    palaces: Any
    bureau: Any
    majors: Any
    auxiliaries: Any
    sihua: Any
    school: str
    custom_table: Mapping[str, Mapping[str, str]] | None = None


def cast_ziwei_chart(
    birth: BirthInput,
    *,
    school: str = DEFAULT_SCHOOL,
    bazi: BaziChart | None = None,
    custom_table: Mapping[str, Mapping[str, str]] | None = None,
) -> ZiWeiChart:
    """Cast a 紫微命盤 from the same birth payload as 八字.

    ``custom_table`` is required when ``school="custom"`` (NS-48).
    """
    chart_bazi = bazi or cast_bazi_chart(birth)
    lunar = chart_bazi.lunar_date
    tst = chart_bazi.true_solar.true_solar_datetime
    hour_br = hour_branch_index(tst.hour, tst.minute)
    year = chart_bazi.pillars.year.ganzhi

    try:
        palaces = layout_palaces(lunar.month, hour_branch=hour_br)
        bureau = determine_bureau(year.stem_index, palaces.ming_gong_position)
        majors = place_major_stars(bureau.number, lunar.day)
        auxiliaries = place_auxiliary_stars(
            year_stem=year.stem_index,
            year_branch=year.branch_index,
            lunar_month=lunar.month,
            hour_branch=hour_br,
        )
        sihua = compute_sihua(
            year.stem_index,
            school=school,
            custom_table=custom_table,
        )
    except Exception as exc:  # module-specific ValueErrors
        raise ZiWeiChartError(str(exc)) from exc

    return ZiWeiChart(
        bazi=chart_bazi,
        palaces=palaces,
        bureau=bureau,
        majors=majors,
        auxiliaries=auxiliaries,
        sihua=sihua,
        school=sihua.school,
        custom_table=custom_table,
    )


def serialize_ziwei_chart(chart: ZiWeiChart) -> dict[str, Any]:
    """Serialize 紫微 for ``chart_json.ziwei`` / API consumers."""
    palaces_payload = serialize_palace_layout(chart.palaces)
    majors_payload = serialize_major_stars(chart.majors)
    aux_payload = serialize_auxiliary_stars(chart.auxiliaries)
    sihua_payload = serialize_sihua(chart.sihua)
    brightness_chart = annotate_major_stars(chart.majors)
    brightness_payload = serialize_brightness(brightness_chart)

    majors_tagged = tag_stars_with_sihua(
        majors_payload["major_stars"], chart.sihua
    )
    majors_tagged = tag_stars_with_brightness(majors_tagged)
    aux_tagged = tag_stars_with_sihua(
        aux_payload["auxiliary_stars"] + aux_payload["malefic_stars"],
        chart.sihua,
    )
    aux_tagged = tag_stars_with_brightness(aux_tagged)

    # NS-49 宮干四化 — self + inward from opposite palace stem.
    all_placed = majors_tagged + aux_tagged
    palace_sihua = compute_palace_sihua(
        chart.bazi.pillars.year.ganzhi.stem_index,
        all_placed,
        palaces=palaces_payload["palaces"],
        school=chart.school,
        custom_table=chart.custom_table,
    )
    palace_sihua_payload = serialize_palace_sihua(palace_sihua)
    majors_tagged = tag_stars_with_palace_sihua(majors_tagged, palace_sihua)
    aux_tagged = tag_stars_with_palace_sihua(aux_tagged, palace_sihua)

    # Stars sitting in 命宮 (by earthly-branch cell).
    ming_branch = chart.palaces.ming_gong_position
    ming_majors = [
        s["name_zh"]
        for s in majors_tagged
        if s.get("branch_index") == ming_branch
    ]

    # Attach stars onto each palace for SwiftUI grid rendering.
    stars_by_branch: dict[int, list[dict[str, Any]]] = {
        i: [] for i in range(12)
    }
    for star in majors_tagged + aux_tagged:
        stars_by_branch[int(star["branch_index"])].append(
            {
                "id": star.get("id") or star.get("star_id"),
                "name_zh": star.get("name_zh") or star.get("name"),
                "class": star.get("class") or star.get("star_class"),
                "sihua": star.get("sihua"),
                "brightness": star.get("brightness"),
                "palace_sihua": star.get("palace_sihua"),
            }
        )

    palaces_with_stars = []
    for slot in palaces_payload["palaces"]:
        row = dict(slot)
        row["stars"] = stars_by_branch[int(slot["branch_index"])]
        palaces_with_stars.append(row)

    return {
        "version": ZIWEI_CHART_SCHEMA_VERSION,
        "schema": "ziwei_chart",
        "algorithm": ALGORITHM_SOURCE,
        "sihua_school": chart.school,
        "ming_gong_position": chart.palaces.ming_gong_position,
        "shen_gong_position": chart.palaces.shen_gong_position,
        "zi_wei_position": chart.majors.zi_wei_position,
        "ming_gong_stars": ming_majors,
        "wuxing_ju": serialize_bureau(chart.bureau),
        "palaces": palaces_with_stars,
        "major_stars": majors_tagged,
        "auxiliary_stars": aux_tagged,
        "sihua": sihua_payload,
        "palace_sihua": palace_sihua_payload,
        "brightness": brightness_payload,
        "layout": {
            "lunar_month": palaces_payload["lunar_month"],
            "hour_branch": palaces_payload["hour_branch"],
            "ming_gong_branch": palaces_payload["ming_gong_branch"],
            "shen_gong_branch": palaces_payload["shen_gong_branch"],
        },
    }
