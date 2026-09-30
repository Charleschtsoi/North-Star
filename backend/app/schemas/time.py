"""True Solar Time solar-convert schemas (NS-53)."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, Field


class SolarConvertRequest(BaseModel):
    """Civil birth clock + IANA timezone + GPS for 真太陽時 conversion."""

    civil_datetime: datetime = Field(
        ...,
        description=(
            "Civil (wall-clock) birth datetime. Naive values are interpreted "
            "in ``timezone``; aware values are accepted."
        ),
        examples=["1992-07-18T14:05:00"],
    )
    timezone: str = Field(
        ...,
        min_length=1,
        description="IANA timezone at birth, e.g. Asia/Hong_Kong",
        examples=["Asia/Hong_Kong"],
    )
    latitude: float = Field(
        ...,
        ge=-90.0,
        le=90.0,
        description="Birth latitude in degrees north",
        examples=[22.3193],
    )
    longitude: float = Field(
        ...,
        ge=-180.0,
        le=180.0,
        description="Birth longitude in degrees east",
        examples=[114.1694],
    )


class SolarConvertResponse(BaseModel):
    """True Solar Time conversion result with 時辰 change detection."""

    civil_datetime: str = Field(
        ...,
        description="Civil instant ISO-8601 (standard, non-DST offset)",
    )
    true_solar_datetime: str = Field(
        ...,
        description="Exact 真太陽時 (TST) ISO-8601 datetime",
    )
    total_offset_minutes: float = Field(
        ...,
        description="Longitude offset + Equation of Time (均時差), minutes",
    )
    total_offset_minutes_rounded: int = Field(
        ...,
        description="Nearest-minute total correction",
    )
    longitude_offset_minutes: float = Field(
        ...,
        description="經度改正 — 4 min/° from standard meridian",
    )
    equation_of_time_minutes: float = Field(
        ...,
        description="均時差 (Equation of Time) component, minutes",
    )
    civil_shichen: str = Field(
        ...,
        description="Civil 時辰 地支 (子…亥)",
        examples=["未"],
    )
    true_solar_shichen: str = Field(
        ...,
        description="True-solar 時辰 地支 (子…亥)",
        examples=["未"],
    )
    shichen_changed: bool = Field(
        ...,
        description="Whether TST crossed into a different 時辰 (Hour Pillar flip)",
    )
    timezone: str = Field(..., description="IANA timezone echoed from the request")
    latitude: float
    longitude: float
