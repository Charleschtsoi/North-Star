"""Gregorian ↔ 農曆 (Chinese lunar) conversion with 閏月 support.

This module is the shared calendar entry point for both the 八字 and 紫微
engines. Calculations use the 壽星天文曆 (Shou Xing / sxtwl) algorithm so
results stay consistent across the supported civil range 1900–2100.

Public API
----------
- :func:`solar_to_lunar` — Gregorian → 農曆 (year, month, day, is_leap)
- :func:`lunar_to_solar` — 農曆 → Gregorian
- :func:`leap_month` — which lunar month (if any) is intercalary in a year
- :func:`lunar_month_days` — day count for a lunar month (29 or 30)
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date

import sxtwl

# Civil (Gregorian) range required by NS-05 / Product Spec §5.2–5.4.
SOLAR_MIN = date(1900, 1, 31)  # 農曆 1900 正月初一
SOLAR_MAX = date(2100, 12, 31)

# Lunar years that can map into the civil window above (春節-bounded).
LUNAR_YEAR_MIN = 1900
LUNAR_YEAR_MAX = 2100

_MONTH_NAMES_ZH = (
    "正月",
    "二月",
    "三月",
    "四月",
    "五月",
    "六月",
    "七月",
    "八月",
    "九月",
    "十月",
    "冬月",
    "臘月",
)

_DAY_NAMES_ZH = (
    "初一",
    "初二",
    "初三",
    "初四",
    "初五",
    "初六",
    "初七",
    "初八",
    "初九",
    "初十",
    "十一",
    "十二",
    "十三",
    "十四",
    "十五",
    "十六",
    "十七",
    "十八",
    "十九",
    "二十",
    "廿一",
    "廿二",
    "廿三",
    "廿四",
    "廿五",
    "廿六",
    "廿七",
    "廿八",
    "廿九",
    "三十",
)


class LunarConversionError(ValueError):
    """Raised when a date is out of range or otherwise invalid for conversion."""


@dataclass(frozen=True, slots=True)
class SolarDate:
    """Gregorian civil date (西曆)."""

    year: int
    month: int
    day: int

    def to_date(self) -> date:
        """Return a :class:`datetime.date` for this solar triple."""
        return date(self.year, self.month, self.day)

    @classmethod
    def from_date(cls, value: date) -> SolarDate:
        """Build from a :class:`datetime.date`."""
        return cls(value.year, value.month, value.day)


@dataclass(frozen=True, slots=True)
class LunarDate:
    """Chinese lunar date (農曆), optionally a leap month (閏月)."""

    year: int
    month: int
    day: int
    is_leap: bool = False

    def traditional_label(self) -> str:
        """Return a Traditional Chinese label, e.g. ``農曆2020年閏四月初一``."""
        if not 1 <= self.month <= 12:
            raise LunarConversionError(f"Invalid lunar month: {self.month}")
        if not 1 <= self.day <= 30:
            raise LunarConversionError(f"Invalid lunar day: {self.day}")
        leap = "閏" if self.is_leap else ""
        return (
            f"農曆{self.year}年"
            f"{leap}{_MONTH_NAMES_ZH[self.month - 1]}"
            f"{_DAY_NAMES_ZH[self.day - 1]}"
        )


def _validate_solar(year: int, month: int, day: int) -> date:
    try:
        solar = date(year, month, day)
    except ValueError as exc:
        raise LunarConversionError(str(exc)) from exc
    if solar < SOLAR_MIN or solar > SOLAR_MAX:
        raise LunarConversionError(
            f"Solar date {solar.isoformat()} outside supported range "
            f"{SOLAR_MIN.isoformat()} … {SOLAR_MAX.isoformat()}"
        )
    return solar


def _validate_lunar(year: int, month: int, day: int, is_leap: bool) -> None:
    if not LUNAR_YEAR_MIN <= year <= LUNAR_YEAR_MAX:
        raise LunarConversionError(
            f"Lunar year {year} outside supported range "
            f"{LUNAR_YEAR_MIN} … {LUNAR_YEAR_MAX}"
        )
    if not 1 <= month <= 12:
        raise LunarConversionError(f"Invalid lunar month: {month}")
    if not 1 <= day <= 30:
        raise LunarConversionError(f"Invalid lunar day: {day}")
    run = leap_month(year)
    if is_leap and run != month:
        raise LunarConversionError(
            f"農曆{year}年 has no 閏{month}月"
            + (f" (閏月 is {run})" if run is not None else " (no 閏月)")
        )
    days = lunar_month_days(year, month, is_leap=is_leap)
    if day > days:
        leap_label = "閏" if is_leap else ""
        raise LunarConversionError(
            f"農曆{year}年{leap_label}{month}月 only has {days} days "
            f"(got day={day})"
        )


def solar_to_lunar(year: int, month: int, day: int) -> LunarDate:
    """Convert a Gregorian date to 農曆.

    Parameters
    ----------
    year, month, day:
        Civil date components. Must fall within 1900-01-31 … 2100-12-31.

    Returns
    -------
    LunarDate
        Lunar year/month/day with ``is_leap`` set when the date falls in 閏月.
    """
    _validate_solar(year, month, day)
    day_info = sxtwl.fromSolar(year, month, day)
    return LunarDate(
        year=int(day_info.getLunarYear()),
        month=int(day_info.getLunarMonth()),
        day=int(day_info.getLunarDay()),
        is_leap=bool(day_info.isLunarLeap()),
    )


def lunar_to_solar(
    year: int,
    month: int,
    day: int,
    *,
    is_leap: bool = False,
) -> SolarDate:
    """Convert an 農曆 date to Gregorian.

    Parameters
    ----------
    year, month, day:
        Lunar date components (春節-bounded year).
    is_leap:
        ``True`` when the month is the intercalary 閏月 for that year.

    Returns
    -------
    SolarDate
        Matching civil date.
    """
    _validate_lunar(year, month, day, is_leap)
    day_info = sxtwl.fromLunar(year, month, day, is_leap)
    solar = SolarDate(
        year=int(day_info.getSolarYear()),
        month=int(day_info.getSolarMonth()),
        day=int(day_info.getSolarDay()),
    )
    # Ensure the reverse mapping stays inside the civil contract window.
    _validate_solar(solar.year, solar.month, solar.day)
    return solar


def leap_month(year: int) -> int | None:
    """Return the intercalary lunar month number for ``year``, or ``None``.

    Uses 壽星 ``getRunMonth``. A return of ``None`` means the year has no 閏月.
    """
    if not LUNAR_YEAR_MIN <= year <= LUNAR_YEAR_MAX:
        raise LunarConversionError(
            f"Lunar year {year} outside supported range "
            f"{LUNAR_YEAR_MIN} … {LUNAR_YEAR_MAX}"
        )
    run = int(sxtwl.getRunMonth(year))
    # sxtwl returns a negative sentinel when there is no leap month.
    if run < 1:
        return None
    return run


def lunar_month_days(year: int, month: int, *, is_leap: bool = False) -> int:
    """Return the number of days (29 or 30) in a lunar month."""
    if not LUNAR_YEAR_MIN <= year <= LUNAR_YEAR_MAX:
        raise LunarConversionError(
            f"Lunar year {year} outside supported range "
            f"{LUNAR_YEAR_MIN} … {LUNAR_YEAR_MAX}"
        )
    if not 1 <= month <= 12:
        raise LunarConversionError(f"Invalid lunar month: {month}")
    if is_leap and leap_month(year) != month:
        raise LunarConversionError(f"農曆{year}年 has no 閏{month}月")
    return int(sxtwl.getLunarMonthNum(year, month, is_leap))
