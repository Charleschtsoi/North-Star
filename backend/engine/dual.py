"""Unified 八字 + 紫微 chart generation (NS-20)."""

from __future__ import annotations

from typing import Any, Mapping

from engine.bazi.chart import BirthInput, cast_bazi_chart, serialize_bazi_chart
from engine.ziwei.chart import (
    ZiWeiChartError,
    cast_ziwei_chart,
    serialize_ziwei_chart,
)
from engine.ziwei.sihua import DEFAULT_SCHOOL

DUAL_CHART_SCHEMA_VERSION = 1


class DualChartError(ValueError):
    """Failed dual-chart generation."""


def generate_dual_chart(
    birth: BirthInput,
    *,
    sihua_school: str = DEFAULT_SCHOOL,
    sihua_custom_table: Mapping[str, Mapping[str, str]] | None = None,
) -> dict[str, Any]:
    """Cast and serialize both systems into one API payload."""
    try:
        bazi = cast_bazi_chart(birth)
        ziwei = cast_ziwei_chart(
            birth,
            school=sihua_school,
            bazi=bazi,
            custom_table=sihua_custom_table,
        )
    except (ZiWeiChartError, ValueError) as exc:
        raise DualChartError(str(exc)) from exc

    bazi_json = serialize_bazi_chart(bazi)
    ziwei_json = serialize_ziwei_chart(ziwei)

    day_master = bazi_json["day_master"]
    day_label = day_master.get("label_zh") or (
        f"{day_master.get('stem', '')}{day_master.get('element_zh', '')}"
    )
    ming_stars = ziwei_json.get("ming_gong_stars") or []
    ming_label = "".join(ming_stars) if ming_stars else "命宮"

    return {
        "version": DUAL_CHART_SCHEMA_VERSION,
        "schema": "dual_chart",
        "identity": {
            "day_master": day_label,
            "ming_gong_stars": ming_stars,
            "summary": f"{day_label} · {ming_label}",
            "gender_zh": bazi_json.get("gender_zh"),
            "wuxing_ju": ziwei_json.get("wuxing_ju", {}).get("name_zh"),
        },
        "bazi": bazi_json,
        "ziwei": ziwei_json,
    }
