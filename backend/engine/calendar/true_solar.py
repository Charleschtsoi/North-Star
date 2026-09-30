"""真太陽時 (True Solar Time) public converter + 時辰-change contract (NS-53).

This module is the **API / chart-prelude** façade over the deterministic
NS-07 core in :mod:`engine.calendar.true_solar_time`. Both 八字 and 紫微
pipelines reuse the same math — no duplicate longitude / Equation of Time
logic and no separate deployable service.

Product Spec §3.1 notes charts are 時辰-sensitive: a ~23-minute correction
(Alex-class Hong Kong) can flip the Hour Pillar.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
from typing import Any

from engine.calendar.stem_branch import BRANCHES_ZH, hour_branch_index
from engine.calendar.true_solar_time import (
    ALGORITHM_SOURCE,
    TrueSolarTimeError,
    TrueSolarTimeResult,
    correct_true_solar_time,
    equation_of_time_minutes,
    longitude_offset_minutes,
    true_solar_time,
)

__all__ = [
    "ALGORITHM_SOURCE",
    "SolarConvertError",
    "SolarConvertResult",
    "TrueSolarTimeError",
    "TrueSolarTimeResult",
    "convert_true_solar",
    "correct_true_solar_time",
    "equation_of_time_minutes",
    "longitude_offset_minutes",
    "shichen_for_datetime",
    "true_solar_time",
]


class SolarConvertError(TrueSolarTimeError):
    """Invalid solar-convert inputs (coordinates, timezone, or civil time)."""


@dataclass(frozen=True, slots=True)
class SolarConvertResult:
    """API-facing true solar conversion with 時辰 change detection.

    Attributes
    ----------
    civil_datetime:
        Civil wall-clock instant (standard, non-DST offset).
    true_solar_datetime:
        Corrected 真太陽時 instant.
    total_offset_minutes:
        Longitude offset + Equation of Time (均時差), minutes.
    longitude_offset_minutes:
        經度改正 component.
    equation_of_time_minutes:
        均時差 component.
    civil_shichen:
        地支 of the civil 時辰 (e.g. ``未``).
    true_solar_shichen:
        地支 of the true-solar 時辰.
    shichen_changed:
        ``True`` when civil and TST fall in different 時辰 (Hour Pillar flip).
    timezone:
        IANA timezone name.
    latitude / longitude:
        Birth coordinates echoed for clients.
    """

    civil_datetime: datetime
    true_solar_datetime: datetime
    total_offset_minutes: float
    longitude_offset_minutes: float
    equation_of_time_minutes: float
    civil_shichen: str
    true_solar_shichen: str
    shichen_changed: bool
    timezone: str
    latitude: float
    longitude: float

    @property
    def total_offset_minutes_rounded(self) -> int:
        """Nearest-minute total correction (product / API friendly)."""
        return int(round(self.total_offset_minutes))

    def to_dict(self) -> dict[str, Any]:
        """Serialize for HTTP / OpenAPI response bodies."""
        return {
            "civil_datetime": self.civil_datetime.isoformat(),
            "true_solar_datetime": self.true_solar_datetime.isoformat(),
            "total_offset_minutes": self.total_offset_minutes,
            "total_offset_minutes_rounded": self.total_offset_minutes_rounded,
            "longitude_offset_minutes": self.longitude_offset_minutes,
            "equation_of_time_minutes": self.equation_of_time_minutes,
            "civil_shichen": self.civil_shichen,
            "true_solar_shichen": self.true_solar_shichen,
            "shichen_changed": self.shichen_changed,
            "timezone": self.timezone,
            "latitude": self.latitude,
            "longitude": self.longitude,
        }


def shichen_for_datetime(dt: datetime) -> str:
    """Return the 時辰 地支 character for a local clock datetime."""
    idx = hour_branch_index(dt.hour, dt.minute)
    return BRANCHES_ZH[idx]


def convert_true_solar(
    civil_datetime: datetime,
    *,
    latitude: float,
    longitude: float,
    timezone_name: str,
) -> SolarConvertResult:
    """Convert civil datetime + lat/lng to 真太陽時 with 時辰 change flag.

    Applies longitude offset + Equation of Time via the NS-07 core, then
    reports whether the correction crossed a 時辰 boundary.
    """
    try:
        core = correct_true_solar_time(
            civil_datetime,
            latitude=latitude,
            longitude=longitude,
            timezone_name=timezone_name,
        )
    except TrueSolarTimeError as exc:
        raise SolarConvertError(str(exc)) from exc

    civil_shichen = shichen_for_datetime(core.civil_datetime)
    tst_shichen = shichen_for_datetime(core.true_solar_datetime)

    return SolarConvertResult(
        civil_datetime=core.civil_datetime,
        true_solar_datetime=core.true_solar_datetime,
        total_offset_minutes=core.total_offset_minutes,
        longitude_offset_minutes=core.longitude_offset_minutes,
        equation_of_time_minutes=core.equation_of_time_minutes,
        civil_shichen=civil_shichen,
        true_solar_shichen=tst_shichen,
        shichen_changed=civil_shichen != tst_shichen,
        timezone=core.timezone,
        latitude=core.latitude,
        longitude=core.longitude,
    )
