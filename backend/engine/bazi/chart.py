"""八字 — 四柱排盤 core (NS-09).

Product Spec §2.1 / §5.4: generate Year / Month / Day / Hour pillars from
birth data so the user can see their 八字命盤.

Pipeline
--------
1. Accept **solar (西曆)** or **lunar (農曆)** birth date + clock time
2. Require **gender** + birth **location** (lat/lng + IANA timezone)
3. Convert lunar → solar when needed (NS-05)
4. Apply **真太陽時** correction (NS-07)
5. Resolve pillars via shared stem-branch layer (NS-08) using **節氣**
   month boundaries (NS-06)

The serialized payload follows :data:`BAZI_CHART_JSON_SCHEMA` (also written
to ``backend/engine/data/bazi_chart.schema.json``).
"""

from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import datetime
from enum import Enum
from pathlib import Path
from typing import Any, Mapping

from engine.calendar.lunar import (
    LunarConversionError,
    LunarDate,
    SolarDate,
    lunar_to_solar,
    solar_to_lunar,
)
from engine.calendar.stem_branch import (
    ALGORITHM_SOURCE as STEM_BRANCH_ALGORITHM,
    FourPillars,
    ZiPolicy,
    compute_four_pillars,
    serialize_four_pillars,
)
from engine.calendar.true_solar_time import (
    ALGORITHM_SOURCE as TST_ALGORITHM,
    TrueSolarTimeError,
    TrueSolarTimeResult,
    correct_true_solar_time,
)
from engine.bazi.strength import (
    ALGORITHM_SOURCE as STRENGTH_ALGORITHM,
    analyze_element_strength,
    serialize_element_strength,
)
from engine.bazi.ten_gods import (
    ALGORITHM_SOURCE as TEN_GODS_ALGORITHM,
    analyze_ten_gods,
    serialize_ten_gods,
)


BAZI_CHART_SCHEMA_VERSION = 1

ALGORITHM_SOURCE = (
    f"四柱排盤 = {TST_ALGORITHM}; pillars via {STEM_BRANCH_ALGORITHM}; "
    f"NS-10: {TEN_GODS_ALGORITHM}; {STRENGTH_ALGORITHM}"
)

_DATA_DIR = Path(__file__).resolve().parent.parent / "data"
_SCHEMA_PATH = _DATA_DIR / "bazi_chart.schema.json"


class BaziChartError(ValueError):
    """Invalid birth input or failed 四柱排盤."""


class CalendarKind(str, Enum):
    """Which calendar the caller used for the birth date."""

    SOLAR = "solar"  # 西曆
    LUNAR = "lunar"  # 農曆


class Gender(str, Enum):
    """Birth gender — required for later 大運 direction (NS-11)."""

    MALE = "male"  # 男
    FEMALE = "female"  # 女


@dataclass(frozen=True, slots=True)
class BirthInput:
    """Raw onboarding birth payload for 八字排盤.

    Attributes
    ----------
    calendar:
        ``solar`` (西曆) or ``lunar`` (農曆).
    year, month, day:
        Date components in the chosen calendar.
    hour, minute:
        Civil wall-clock birth time in ``timezone_name``.
    gender:
        男 / 女 — stored on the chart for 大運 (not used in pillars).
    latitude, longitude:
        Birth coordinates for 真太陽時.
    timezone_name:
        IANA zone at birth (e.g. ``Asia/Hong_Kong``).
    is_leap:
        Lunar intercalary month flag (閏月); ignored for solar input.
    zi_policy:
        早晚子時 policy forwarded to the stem-branch layer.
    """

    calendar: CalendarKind
    year: int
    month: int
    day: int
    hour: int
    minute: int
    gender: Gender
    latitude: float
    longitude: float
    timezone_name: str
    is_leap: bool = False
    zi_policy: ZiPolicy = "unified"

    def __post_init__(self) -> None:
        if not isinstance(self.calendar, CalendarKind):
            object.__setattr__(
                self, "calendar", CalendarKind(self.calendar)
            )
        if not isinstance(self.gender, Gender):
            object.__setattr__(self, "gender", Gender(self.gender))
        if not 0 <= self.hour <= 23:
            raise BaziChartError(f"hour must be 0–23, got {self.hour}")
        if not 0 <= self.minute <= 59:
            raise BaziChartError(f"minute must be 0–59, got {self.minute}")


@dataclass(frozen=True, slots=True)
class BaziChart:
    """Complete 八字 四柱 chart from birth data.

    Attributes
    ----------
    input:
        Echo of the validated birth request.
    solar_date:
        Gregorian civil date used before TST.
    lunar_date:
        Matching 農曆 date (labeling / dual-engine companion).
    true_solar:
        NS-07 correction result.
    pillars:
        年/月/日/時 干支 from the corrected instant.
    """

    input: BirthInput
    solar_date: SolarDate
    lunar_date: LunarDate
    true_solar: TrueSolarTimeResult
    pillars: FourPillars

    @property
    def labels(self) -> dict[str, str]:
        """Short 四柱 labels: year/month/day/hour."""
        return {
            "year": self.pillars.year.label,
            "month": self.pillars.month.label,
            "day": self.pillars.day.label,
            "hour": self.pillars.hour.label,
        }

    @property
    def day_master(self) -> str:
        """日主 — heavenly stem of the day pillar."""
        return self.pillars.day.ganzhi.stem


def _resolve_solar_date(birth: BirthInput) -> SolarDate:
    """Resolve Gregorian date from solar or lunar birth components."""
    try:
        if birth.calendar is CalendarKind.SOLAR:
            # Validate via lunar round-trip window (same civil contract).
            solar_to_lunar(birth.year, birth.month, birth.day)
            return SolarDate(birth.year, birth.month, birth.day)
        if birth.calendar is CalendarKind.LUNAR:
            return lunar_to_solar(
                birth.year,
                birth.month,
                birth.day,
                is_leap=birth.is_leap,
            )
    except (LunarConversionError, ValueError) as exc:
        raise BaziChartError(str(exc)) from exc
    raise BaziChartError(f"Unknown calendar: {birth.calendar!r}")


def cast_bazi_chart(birth: BirthInput) -> BaziChart:
    """Cast a 八字 四柱命盤 from solar or lunar birth data.

    Parameters
    ----------
    birth:
        Birth date (西曆 or 農曆), civil time, gender, and location.

    Returns
    -------
    BaziChart
        Four pillars with 天干地支, TST metadata, and lunar/solar labels.
    """
    solar = _resolve_solar_date(birth)
    try:
        lunar = solar_to_lunar(solar.year, solar.month, solar.day)
    except LunarConversionError as exc:
        raise BaziChartError(str(exc)) from exc

    civil = datetime(
        solar.year,
        solar.month,
        solar.day,
        birth.hour,
        birth.minute,
        0,
    )

    try:
        tst = correct_true_solar_time(
            civil,
            latitude=birth.latitude,
            longitude=birth.longitude,
            timezone_name=birth.timezone_name,
        )
    except TrueSolarTimeError as exc:
        raise BaziChartError(str(exc)) from exc

    try:
        pillars = compute_four_pillars(
            tst.true_solar_datetime,
            zi_policy=birth.zi_policy,
        )
    except Exception as exc:  # stem-branch / 節氣 failures
        raise BaziChartError(str(exc)) from exc

    return BaziChart(
        input=birth,
        solar_date=solar,
        lunar_date=lunar,
        true_solar=tst,
        pillars=pillars,
    )


def serialize_bazi_chart(chart: BaziChart) -> dict[str, Any]:
    """Serialize a 八字 chart to the documented JSON schema (v1).

    Suitable for ``charts.chart_json.bazi`` persistence and SwiftUI decoding.
    Schema: ``backend/engine/data/bazi_chart.schema.json``.
    """
    birth = chart.input
    tst = chart.true_solar
    pillars_payload = serialize_four_pillars(chart.pillars)

    return {
        "version": BAZI_CHART_SCHEMA_VERSION,
        "schema": "bazi_chart",
        "algorithm": ALGORITHM_SOURCE,
        "gender": birth.gender.value,
        "gender_zh": "男" if birth.gender is Gender.MALE else "女",
        "calendar_input": birth.calendar.value,
        "birth": {
            "calendar": birth.calendar.value,
            "solar": {
                "year": chart.solar_date.year,
                "month": chart.solar_date.month,
                "day": chart.solar_date.day,
            },
            "lunar": {
                "year": chart.lunar_date.year,
                "month": chart.lunar_date.month,
                "day": chart.lunar_date.day,
                "is_leap": chart.lunar_date.is_leap,
                "label_zh": chart.lunar_date.traditional_label(),
            },
            "civil_time": {
                "hour": birth.hour,
                "minute": birth.minute,
                "timezone": birth.timezone_name,
            },
            "location": {
                "latitude": birth.latitude,
                "longitude": birth.longitude,
                "timezone": birth.timezone_name,
            },
            "true_solar": {
                "datetime": tst.true_solar_datetime.isoformat(),
                "civil_datetime": tst.civil_datetime.isoformat(),
                "longitude_offset_minutes": tst.longitude_offset_minutes,
                "equation_of_time_minutes": tst.equation_of_time_minutes,
                "total_offset_minutes": tst.total_offset_minutes,
                "total_offset_minutes_rounded": tst.total_offset_minutes_rounded,
            },
        },
        "day_master": {
            "stem": chart.day_master,
            "element_zh": chart.pillars.day.ganzhi.stem_element,
            "label_zh": f"{chart.day_master}"
            f"{chart.pillars.day.ganzhi.stem_element}",
        },
        "pillars": pillars_payload["pillars"],
        "labels": chart.labels,
        "zi_policy": chart.pillars.zi_policy,
        "stem_branch": {
            "datetime_beijing": pillars_payload["datetime_beijing"],
            "element_colors": pillars_payload["element_colors"],
            "algorithm": pillars_payload["algorithm"],
        },
        # NS-10 — 十神 + 五行力量 + 日主強弱 (Traditional Chinese labels)
        "ten_gods": serialize_ten_gods(analyze_ten_gods(chart.pillars)),
        "element_strength": serialize_element_strength(
            analyze_element_strength(chart.pillars)
        ),
    }


# JSON Schema (Draft 2020-12) documenting the serialize_bazi_chart payload.
BAZI_CHART_JSON_SCHEMA: dict[str, Any] = {
    "$schema": "https://json-schema.org/draft/2020-12/schema",
    "$id": "https://northstar.app/schemas/bazi_chart.schema.json",
    "title": "北辰 八字四柱 Chart (bazi_chart)",
    "description": (
        "Serialized 八字命盤 from NS-09 四柱排盤. Stored under "
        "charts.chart_json.bazi. Pillar 干支 use Traditional Chinese."
    ),
    "type": "object",
    "required": [
        "version",
        "schema",
        "algorithm",
        "gender",
        "calendar_input",
        "birth",
        "day_master",
        "pillars",
        "labels",
        "zi_policy",
        "ten_gods",
        "element_strength",
    ],
    "additionalProperties": True,
    "properties": {
        "version": {"type": "integer", "const": BAZI_CHART_SCHEMA_VERSION},
        "schema": {"type": "string", "const": "bazi_chart"},
        "algorithm": {"type": "string", "minLength": 1},
        "gender": {"type": "string", "enum": ["male", "female"]},
        "gender_zh": {"type": "string", "enum": ["男", "女"]},
        "calendar_input": {"type": "string", "enum": ["solar", "lunar"]},
        "birth": {
            "type": "object",
            "required": [
                "calendar",
                "solar",
                "lunar",
                "civil_time",
                "location",
                "true_solar",
            ],
            "properties": {
                "calendar": {"type": "string", "enum": ["solar", "lunar"]},
                "solar": {
                    "type": "object",
                    "required": ["year", "month", "day"],
                    "properties": {
                        "year": {"type": "integer"},
                        "month": {"type": "integer", "minimum": 1, "maximum": 12},
                        "day": {"type": "integer", "minimum": 1, "maximum": 31},
                    },
                },
                "lunar": {
                    "type": "object",
                    "required": ["year", "month", "day", "is_leap"],
                    "properties": {
                        "year": {"type": "integer"},
                        "month": {"type": "integer", "minimum": 1, "maximum": 12},
                        "day": {"type": "integer", "minimum": 1, "maximum": 30},
                        "is_leap": {"type": "boolean"},
                        "label_zh": {"type": "string"},
                    },
                },
                "civil_time": {
                    "type": "object",
                    "required": ["hour", "minute", "timezone"],
                    "properties": {
                        "hour": {"type": "integer", "minimum": 0, "maximum": 23},
                        "minute": {
                            "type": "integer",
                            "minimum": 0,
                            "maximum": 59,
                        },
                        "timezone": {"type": "string", "minLength": 1},
                    },
                },
                "location": {
                    "type": "object",
                    "required": ["latitude", "longitude", "timezone"],
                    "properties": {
                        "latitude": {
                            "type": "number",
                            "minimum": -90,
                            "maximum": 90,
                        },
                        "longitude": {
                            "type": "number",
                            "minimum": -180,
                            "maximum": 180,
                        },
                        "timezone": {"type": "string", "minLength": 1},
                    },
                },
                "true_solar": {
                    "type": "object",
                    "required": [
                        "datetime",
                        "civil_datetime",
                        "total_offset_minutes",
                    ],
                    "properties": {
                        "datetime": {"type": "string"},
                        "civil_datetime": {"type": "string"},
                        "longitude_offset_minutes": {"type": "number"},
                        "equation_of_time_minutes": {"type": "number"},
                        "total_offset_minutes": {"type": "number"},
                        "total_offset_minutes_rounded": {"type": "integer"},
                    },
                },
            },
        },
        "day_master": {
            "type": "object",
            "required": ["stem", "element_zh", "label_zh"],
            "properties": {
                "stem": {"type": "string", "minLength": 1, "maxLength": 1},
                "element_zh": {
                    "type": "string",
                    "enum": ["木", "火", "土", "金", "水"],
                },
                "label_zh": {"type": "string"},
            },
        },
        "pillars": {
            "type": "object",
            "required": ["year", "month", "day", "hour"],
            "properties": {
                "year": {"$ref": "#/$defs/pillar"},
                "month": {"$ref": "#/$defs/pillar"},
                "day": {"$ref": "#/$defs/pillar"},
                "hour": {"$ref": "#/$defs/pillar"},
            },
        },
        "labels": {
            "type": "object",
            "required": ["year", "month", "day", "hour"],
            "properties": {
                "year": {"type": "string", "minLength": 2, "maxLength": 2},
                "month": {"type": "string", "minLength": 2, "maxLength": 2},
                "day": {"type": "string", "minLength": 2, "maxLength": 2},
                "hour": {"type": "string", "minLength": 2, "maxLength": 2},
            },
        },
        "zi_policy": {"type": "string", "enum": ["unified", "split"]},
        "stem_branch": {"type": "object"},
        "ten_gods": {
            "type": "object",
            "required": ["day_master", "by_stem", "pillars"],
            "properties": {
                "algorithm": {"type": "string"},
                "day_master": {"type": "string", "minLength": 1, "maxLength": 1},
                "by_stem": {"type": "object"},
                "pillars": {"type": "object"},
            },
        },
        "element_strength": {
            "type": "object",
            "required": ["five_elements", "day_master_strength"],
            "properties": {
                "algorithm": {"type": "string"},
                "five_elements": {"type": "object"},
                "day_master_strength": {"type": "object"},
            },
        },
    },
    "$defs": {
        "pillar": {
            "type": "object",
            "required": ["kind", "label", "stem", "branch"],
            "properties": {
                "kind": {
                    "type": "string",
                    "enum": ["year", "month", "day", "hour"],
                },
                "label": {"type": "string", "minLength": 2, "maxLength": 2},
                "stem": {
                    "type": "object",
                    "required": ["zh", "element_zh"],
                    "properties": {
                        "index": {"type": "integer"},
                        "zh": {"type": "string"},
                        "element_zh": {"type": "string"},
                        "element": {"type": "object"},
                    },
                },
                "branch": {
                    "type": "object",
                    "required": ["zh", "element_zh"],
                    "properties": {
                        "index": {"type": "integer"},
                        "zh": {"type": "string"},
                        "element_zh": {"type": "string"},
                        "element": {"type": "object"},
                    },
                },
                "nayin": {"type": "object"},
                "sexagenary_index": {"type": "integer"},
            },
        }
    },
}


def bazi_chart_json_schema() -> Mapping[str, Any]:
    """Return the documented JSON Schema for :func:`serialize_bazi_chart`."""
    return BAZI_CHART_JSON_SCHEMA


def write_bazi_chart_schema(
    path: Path | None = None,
) -> Path:
    """Write the JSON Schema file next to reference fixtures (idempotent)."""
    target = path or _SCHEMA_PATH
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(
        json.dumps(BAZI_CHART_JSON_SCHEMA, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return target
