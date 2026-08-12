"""Normalize 八字 / 紫微 engine output into comparable golden payloads (NS-21)."""

from __future__ import annotations

from typing import Any

from engine.bazi.chart import BirthInput, CalendarKind, Gender, cast_bazi_chart
from engine.calendar.stem_branch import BRANCHES_ZH
from engine.ziwei.brightness import lookup_brightness
from engine.ziwei.chart import cast_ziwei_chart, serialize_ziwei_chart
from engine.ziwei.sihua import DEFAULT_SCHOOL


def normalize_birth_dict(raw: dict[str, Any]) -> BirthInput:
    """Build :class:`BirthInput` from a golden / reference birth blob."""
    civil = raw.get("civil") or raw
    loc = raw.get("location") or {}
    calendar = str(raw.get("calendar", "solar")).lower()
    kind = CalendarKind.LUNAR if calendar == "lunar" else CalendarKind.SOLAR
    if kind is CalendarKind.LUNAR and "lunar_label" in raw:
        date = raw["lunar_label"]
        is_leap = bool(date.get("is_leap", False))
        year, month, day = int(date["year"]), int(date["month"]), int(date["day"])
    else:
        year, month, day = int(civil["year"]), int(civil["month"]), int(civil["day"])
        is_leap = bool(raw.get("is_leap", False))
    return BirthInput(
        calendar=kind,
        year=year,
        month=month,
        day=day,
        hour=int(civil["hour"]),
        minute=int(civil["minute"]),
        gender=Gender(str(raw["gender"]).lower()),
        latitude=float(loc["latitude"]),
        longitude=float(loc["longitude"]),
        timezone_name=str(loc["timezone"]),
        is_leap=is_leap,
    )


def extract_ziwei_snapshot(
    birth: BirthInput,
    *,
    school: str = DEFAULT_SCHOOL,
) -> dict[str, Any]:
    """Serialize a full 紫微 chart for golden comparison.

    Includes every MVP star's palace placement (十四主星 + 輔煞), 四化,
    and 亮度 for majors — satisfying "every star/palace" coverage.
    """
    chart = cast_ziwei_chart(birth, school=school)
    payload = serialize_ziwei_chart(chart)

    palaces_by_name: dict[str, dict[str, Any]] = {}
    branch_to_palace: dict[int, str] = {}
    for slot in payload["palaces"]:
        name = slot["name"]
        branch_index = int(slot["branch_index"])
        branch_to_palace[branch_index] = name
        star_names = sorted(s["name_zh"] for s in slot["stars"])
        palaces_by_name[name] = {
            "branch": slot["branch"],
            "branch_index": branch_index,
            "is_life": bool(slot["is_life"]),
            "is_body": bool(slot["is_body"]),
            "stars": star_names,
        }

    stars: dict[str, dict[str, Any]] = {}
    for star in payload["major_stars"]:
        branch_index = int(star["branch_index"])
        name = star["name_zh"]
        brightness = lookup_brightness(name, branch_index)
        stars[name] = {
            "id": star.get("id"),
            "class": "major",
            "branch_index": branch_index,
            "branch": BRANCHES_ZH[branch_index],
            "palace": branch_to_palace[branch_index],
            "sihua": star.get("sihua"),
            "brightness": brightness.level_zh if brightness else None,
            "brightness_id": brightness.level if brightness else None,
        }
    for star in payload["auxiliary_stars"]:
        branch_index = int(star["branch_index"])
        name = star["name_zh"]
        stars[name] = {
            "id": star.get("id") or star.get("star_id"),
            "class": star.get("class") or star.get("star_class"),
            "branch_index": branch_index,
            "branch": BRANCHES_ZH[branch_index],
            "palace": branch_to_palace[branch_index],
            "sihua": star.get("sihua"),
        }

    ju = payload["wuxing_ju"]
    return {
        "ming_gong_position": payload["ming_gong_position"],
        "shen_gong_position": payload["shen_gong_position"],
        "zi_wei_position": payload["zi_wei_position"],
        "ming_gong_stars": list(payload["ming_gong_stars"]),
        "wuxing_ju": ju.get("name_zh") or ju.get("label_zh"),
        "wuxing_ju_number": ju.get("number"),
        "sihua_school": payload["sihua_school"],
        "sihua": {
            t["kind_zh"]: t["star_name_zh"]
            for t in payload["sihua"]["transforms"]
        },
        "layout": {
            "lunar_month": payload["layout"]["lunar_month"],
            "hour_branch": payload["layout"]["hour_branch"],
            "ming_gong_branch": payload["layout"]["ming_gong_branch"],
            "shen_gong_branch": payload["layout"]["shen_gong_branch"],
        },
        "palaces": palaces_by_name,
        "stars": stars,
    }


def bazi_expected_pillars(ref: dict[str, Any]) -> dict[str, str]:
    """Pillar labels from a NS-09 reference row."""
    labels = ref["expected_labels"]
    return {
        "year": labels["year"],
        "month": labels["month"],
        "day": labels["day"],
        "hour": labels["hour"],
    }


def extract_bazi_actual(birth: BirthInput) -> dict[str, str]:
    """Cast 八字 and return 四柱 ganzhi labels."""
    chart = cast_bazi_chart(birth)
    pillars = chart.pillars
    return {
        "year": pillars.year.ganzhi.label,
        "month": pillars.month.ganzhi.label,
        "day": pillars.day.ganzhi.label,
        "hour": pillars.hour.ganzhi.label,
    }
