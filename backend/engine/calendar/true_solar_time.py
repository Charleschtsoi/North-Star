"""真太陽時 (True Solar Time) correction from birth longitude.

Product Spec §3.1 / §5.3–5.4 require converting civil (wall-clock) birth
time to true solar time before 時辰 / 紫微命宮 are derived. The correction
combines:

1. **Longitude offset** — 4 minutes per degree from the timezone's
   *standard* meridian (15° × UTC offset hours).
2. **Equation of Time (均時差)** — NOAA approximation of the difference
   between apparent (true) and mean solar time for the calendar day.

Timezone policy
---------------
Birth clocks are interpreted with the zone's **standard** (non-DST) UTC
offset. Historical DST transitions (e.g. Asia/Hong_Kong / Asia/Taipei
summer +09:00 before ~1980) must not shift 命盤 inputs — AC: "no DST
mis-application for historical dates".

Algorithm references
--------------------
- Longitude term: 4 min/° from standard meridian (common 命理 經度改正).
- Equation of Time: NOAA solar calculator approximation.
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone, tzinfo
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

# Shared civil window with lunar / 節氣 modules (NS-05 / NS-06).
YEAR_MIN = 1900
YEAR_MAX = 2100

# Minutes of clock time per degree of longitude.
MINUTES_PER_DEGREE = 4.0

# Earth rotates 15° of longitude per hour of mean solar time.
DEGREES_PER_HOUR = 15.0

ALGORITHM_SOURCE = (
    "Longitude offset (4 min/°) from standard meridian + "
    "NOAA Equation of Time (均時差); standard (non-DST) zone offset"
)


class TrueSolarTimeError(ValueError):
    """Invalid coordinates, timezone, or civil datetime for 真太陽時."""


@dataclass(frozen=True, slots=True)
class TrueSolarTimeResult:
    """Corrected true solar time and breakdown of the offset components.

    Attributes
    ----------
    civil_datetime:
        Input civil birth instant, attached to the zone's standard offset.
    true_solar_datetime:
        Civil instant shifted by longitude offset + Equation of Time.
        Keeps the same fixed standard offset tzinfo (display clock zone).
    longitude_offset_minutes:
        經度改正 — ``4 * (longitude − standard_meridian)``.
    equation_of_time_minutes:
        均時差 — apparent solar − mean solar (NOAA), minutes.
    total_offset_minutes:
        ``longitude_offset_minutes + equation_of_time_minutes``.
    standard_meridian_deg:
        Timezone standard meridian in degrees east (``offset_h * 15``).
    standard_utc_offset:
        Fixed non-DST UTC offset used for the civil interpretation.
    timezone:
        IANA timezone name supplied by the caller.
    latitude:
        Birth latitude (degrees north), echoed for downstream use.
    longitude:
        Birth longitude (degrees east).
    """

    civil_datetime: datetime
    true_solar_datetime: datetime
    longitude_offset_minutes: float
    equation_of_time_minutes: float
    total_offset_minutes: float
    standard_meridian_deg: float
    standard_utc_offset: timedelta
    timezone: str
    latitude: float
    longitude: float

    @property
    def total_offset_minutes_rounded(self) -> int:
        """Nearest-minute total correction (product / API friendly)."""
        return int(round(self.total_offset_minutes))


def _validate_year(year: int) -> None:
    if year < YEAR_MIN or year > YEAR_MAX:
        raise TrueSolarTimeError(
            f"Year {year} out of supported range {YEAR_MIN}–{YEAR_MAX}"
        )


def _validate_coordinates(latitude: float, longitude: float) -> None:
    if not math.isfinite(latitude) or not math.isfinite(longitude):
        raise TrueSolarTimeError("latitude/longitude must be finite numbers")
    if latitude < -90.0 or latitude > 90.0:
        raise TrueSolarTimeError(f"latitude {latitude} out of range [-90, 90]")
    if longitude < -180.0 or longitude > 180.0:
        raise TrueSolarTimeError(
            f"longitude {longitude} out of range [-180, 180]"
        )


def _resolve_zone(tz_name: str) -> ZoneInfo:
    try:
        return ZoneInfo(tz_name)
    except ZoneInfoNotFoundError as exc:
        raise TrueSolarTimeError(f"Unknown IANA timezone: {tz_name}") from exc
    except Exception as exc:  # pragma: no cover — platform tz failures
        raise TrueSolarTimeError(f"Invalid IANA timezone: {tz_name}") from exc


def standard_utc_offset(tz_name: str, at: datetime | date | None = None) -> timedelta:
    """Return the **standard** (non-DST) UTC offset for an IANA zone.

    Uses ``utcoffset − dst`` at the reference instant so historical summer
    time (e.g. Asia/Taipei 1975 +09:00) collapses back to the standard
    offset (+08:00). When ``at`` is omitted, samples mid-winter of a
    recent non-DST-era year for zones that still observe DST elsewhere.
    """
    zi = _resolve_zone(tz_name)
    if at is None:
        ref = datetime(2020, 1, 15, 12, 0, tzinfo=zi)
    elif isinstance(at, date) and not isinstance(at, datetime):
        ref = datetime(at.year, at.month, at.day, 12, 0, tzinfo=zi)
    else:
        if at.tzinfo is None:
            ref = at.replace(tzinfo=zi)
        else:
            ref = at.astimezone(zi)

    utc_off = ref.utcoffset()
    if utc_off is None:
        raise TrueSolarTimeError(f"Timezone {tz_name} has no UTC offset")
    dst_off = ref.dst() or timedelta(0)
    return utc_off - dst_off


def standard_meridian_degrees(utc_offset: timedelta) -> float:
    """Standard meridian (°E) for a fixed UTC offset: ``hours × 15``."""
    hours = utc_offset.total_seconds() / 3600.0
    return hours * DEGREES_PER_HOUR


def longitude_offset_minutes(longitude: float, standard_meridian_deg: float) -> float:
    """經度改正 in minutes: ``4 × (longitude − standard_meridian)``.

    East of the meridian advances local mean solar time (positive);
    west retards it (negative). Hong Kong ≈ 114.17°E vs 120° → ≈ −23 m.
    """
    return MINUTES_PER_DEGREE * (longitude - standard_meridian_deg)


def day_of_year(d: date) -> int:
    """1-based day of year for Equation of Time (accounts for leap years)."""
    return d.timetuple().tm_yday


def equation_of_time_minutes(d: date) -> float:
    """均時差 (Equation of Time) in minutes for calendar day ``d``.

    NOAA solar calculator approximation. Positive values mean apparent
    (true) solar time is ahead of mean solar time, so
    ``TST = LMT + EoT``.
    """
    n = day_of_year(d)
    # Fractional year in radians (NOAA uses day-of-year starting at 0 for γ).
    gamma = 2.0 * math.pi / 365.0 * (n - 1)
    # Result already in minutes (NOAA multiplies the radian series by 229.18).
    return 229.18 * (
        0.000075
        + 0.001868 * math.cos(gamma)
        - 0.032077 * math.sin(gamma)
        - 0.014615 * math.cos(2.0 * gamma)
        - 0.040849 * math.sin(2.0 * gamma)
    )


def _fixed_tz(offset: timedelta) -> tzinfo:
    """Build a fixed-offset tzinfo (never observes DST)."""
    return timezone(offset)


def _as_standard_civil(
    civil: datetime,
    tz_name: str,
    std_offset: timedelta,
) -> datetime:
    """Attach / reinterpret ``civil`` with the zone's standard offset.

    Naive datetimes are treated as wall-clock readings in ``tz_name``.
    Aware datetimes are converted to the same standard-offset timeline
    without applying historical DST.
    """
    fixed = _fixed_tz(std_offset)
    if civil.tzinfo is None:
        return civil.replace(tzinfo=fixed)
    # Convert via UTC using the *standard* offset mapping of the civil
    # wall time: take the wall-clock fields and re-tag as standard.
    # This avoids ZoneInfo DST shifting historical summer births.
    wall = civil.astimezone(_resolve_zone(tz_name))
    return datetime(
        wall.year,
        wall.month,
        wall.day,
        wall.hour,
        wall.minute,
        wall.second,
        wall.microsecond,
        tzinfo=fixed,
    )


def correct_true_solar_time(
    civil_datetime: datetime,
    *,
    latitude: float,
    longitude: float,
    timezone_name: str,
) -> TrueSolarTimeResult:
    """Convert civil birth time + lat/lng to 真太陽時.

    Parameters
    ----------
    civil_datetime:
        Birth wall-clock time (naive = local civil; aware accepted).
    latitude:
        Birth latitude in degrees north (−90…90).
    longitude:
        Birth longitude in degrees east (−180…180).
    timezone_name:
        IANA timezone at birth (e.g. ``Asia/Hong_Kong``).

    Returns
    -------
    TrueSolarTimeResult
        Civil + true solar instants and offset component breakdown.
    """
    _validate_coordinates(latitude, longitude)
    _validate_year(civil_datetime.year)
    _resolve_zone(timezone_name)  # fail fast on unknown zones

    std_offset = standard_utc_offset(timezone_name, civil_datetime)
    meridian = standard_meridian_degrees(std_offset)
    civil = _as_standard_civil(civil_datetime, timezone_name, std_offset)

    long_off = longitude_offset_minutes(longitude, meridian)
    eot = equation_of_time_minutes(civil.date())
    total = long_off + eot

    true_solar = civil + timedelta(minutes=total)

    return TrueSolarTimeResult(
        civil_datetime=civil,
        true_solar_datetime=true_solar,
        longitude_offset_minutes=long_off,
        equation_of_time_minutes=eot,
        total_offset_minutes=total,
        standard_meridian_deg=meridian,
        standard_utc_offset=std_offset,
        timezone=timezone_name,
        latitude=latitude,
        longitude=longitude,
    )


# Friendly aliases matching the story vocabulary.
true_solar_time = correct_true_solar_time
