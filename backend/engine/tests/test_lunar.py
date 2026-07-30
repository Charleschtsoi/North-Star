"""Unit tests for Gregorian ↔ 農曆 conversion (NS-05).

Acceptance coverage
-------------------
1. Convert Gregorian ↔ Lunar for 1900–2100
2. Leap months (閏月) handled correctly
3. Cross-validated against ≥2 reference libraries / known dates
4. Edge cases: year boundaries, leap months
5. Shared module importable by both engines via ``engine.calendar``
"""

from __future__ import annotations

import importlib
from datetime import date, datetime, timedelta

import pytest
import sxtwl
from zhdate import ZhDate

from engine.calendar import (
    LunarDate,
    SolarDate,
    leap_month,
    lunar_month_days,
    lunar_to_solar,
    solar_to_lunar,
)
from engine.calendar.lunar import (
    LUNAR_YEAR_MAX,
    LUNAR_YEAR_MIN,
    SOLAR_MAX,
    SOLAR_MIN,
    LunarConversionError,
)

# ---------------------------------------------------------------------------
# Known reference dates (公開曆書 / Hong Kong Observatory style CNY + 閏月)
# ---------------------------------------------------------------------------

# (solar_y, solar_m, solar_d) -> (lunar_y, lunar_m, lunar_d, is_leap)
GOLDEN_SOLAR_TO_LUNAR: list[tuple[tuple[int, int, int], tuple[int, int, int, bool]]] = [
    ((1900, 1, 31), (1900, 1, 1, False)),  # 農曆 1900 正月初一
    ((1984, 2, 2), (1984, 1, 1, False)),  # 甲子年春節
    ((2000, 2, 5), (2000, 1, 1, False)),
    ((2017, 1, 28), (2017, 1, 1, False)),
    ((2020, 5, 23), (2020, 4, 1, True)),  # 閏四月初一
    ((2020, 4, 23), (2020, 4, 1, False)),  # 四月初一 (non-leap)
    ((2023, 3, 22), (2023, 2, 1, True)),  # 閏二月初一
    ((2024, 2, 9), (2023, 12, 30, False)),  # day before 春節
    ((2024, 2, 10), (2024, 1, 1, False)),  # 春節 year boundary
    ((2100, 2, 9), (2100, 1, 1, False)),
    ((2100, 12, 31), (2100, 12, 1, False)),
]


class TestSolarToLunarRange:
    """AC: Convert Gregorian → Lunar for 1900–2100."""

    @pytest.mark.parametrize(("solar", "expected"), GOLDEN_SOLAR_TO_LUNAR)
    def test_golden_solar_to_lunar(
        self,
        solar: tuple[int, int, int],
        expected: tuple[int, int, int, bool],
    ) -> None:
        lunar = solar_to_lunar(*solar)
        assert (lunar.year, lunar.month, lunar.day, lunar.is_leap) == expected

    def test_rejects_before_supported_range(self) -> None:
        with pytest.raises(LunarConversionError):
            solar_to_lunar(1900, 1, 30)

    def test_rejects_after_supported_range(self) -> None:
        with pytest.raises(LunarConversionError):
            solar_to_lunar(2101, 1, 1)

    def test_rejects_invalid_civil_date(self) -> None:
        with pytest.raises(LunarConversionError):
            solar_to_lunar(2020, 2, 30)


class TestLunarToSolarRange:
    """AC: Convert Lunar → Gregorian for 1900–2100."""

    @pytest.mark.parametrize(("solar", "lunar"), GOLDEN_SOLAR_TO_LUNAR)
    def test_golden_lunar_to_solar(
        self,
        solar: tuple[int, int, int],
        lunar: tuple[int, int, int, bool],
    ) -> None:
        y, m, d, is_leap = lunar
        got = lunar_to_solar(y, m, d, is_leap=is_leap)
        assert (got.year, got.month, got.day) == solar

    def test_round_trip_sparse_sample_1900_2100(self) -> None:
        """Sparse civil sample across the full supported window."""
        cursor = SOLAR_MIN
        while cursor <= SOLAR_MAX:
            lunar = solar_to_lunar(cursor.year, cursor.month, cursor.day)
            back = lunar_to_solar(
                lunar.year, lunar.month, lunar.day, is_leap=lunar.is_leap
            )
            assert back.to_date() == cursor
            cursor += timedelta(days=47)

    def test_rejects_invalid_leap_month(self) -> None:
        # 2021 has no 閏月
        assert leap_month(2021) is None
        with pytest.raises(LunarConversionError, match="閏"):
            lunar_to_solar(2021, 4, 1, is_leap=True)

    def test_rejects_day_overflow(self) -> None:
        days = lunar_month_days(2020, 4, is_leap=True)
        assert days == 29
        with pytest.raises(LunarConversionError):
            lunar_to_solar(2020, 4, 30, is_leap=True)


class TestLeapMonths:
    """AC: Leap months handled correctly."""

    @pytest.mark.parametrize(
        ("year", "expected"),
        [
            (2020, 4),
            (2023, 2),
            (2017, 6),
            (2001, 4),
            (2021, None),
            (2022, None),
            (2024, None),
        ],
    )
    def test_leap_month_lookup(self, year: int, expected: int | None) -> None:
        assert leap_month(year) == expected

    def test_leap_and_non_leap_same_month_differ(self) -> None:
        non_leap = lunar_to_solar(2020, 4, 1, is_leap=False)
        leap = lunar_to_solar(2020, 4, 1, is_leap=True)
        assert non_leap.to_date() == date(2020, 4, 23)
        assert leap.to_date() == date(2020, 5, 23)
        assert non_leap != leap

    def test_leap_month_day_counts(self) -> None:
        assert lunar_month_days(2020, 4, is_leap=False) == 30
        assert lunar_month_days(2020, 4, is_leap=True) == 29


class TestCrossValidation:
    """AC: Cross-validated against ≥2 reference libraries / known dates.

    Primary engine: sxtwl (壽星天文曆).
    Second reference: zhdate.
    Plus the golden table above (known public calendar dates).
    """

    def test_agrees_with_sxtwl_on_golden(self) -> None:
        for solar, expected in GOLDEN_SOLAR_TO_LUNAR:
            day = sxtwl.fromSolar(*solar)
            sxtwl_tuple = (
                int(day.getLunarYear()),
                int(day.getLunarMonth()),
                int(day.getLunarDay()),
                bool(day.isLunarLeap()),
            )
            ours = solar_to_lunar(*solar)
            assert (ours.year, ours.month, ours.day, ours.is_leap) == sxtwl_tuple
            assert sxtwl_tuple == expected

    def test_agrees_with_zhdate_sparse_sample(self) -> None:
        cursor = date(1900, 1, 31)
        end = date(2099, 12, 31)
        checked = 0
        while cursor <= end:
            ours = solar_to_lunar(cursor.year, cursor.month, cursor.day)
            ref = ZhDate.from_datetime(
                datetime(cursor.year, cursor.month, cursor.day)
            )
            assert ours.year == ref.lunar_year
            assert ours.month == ref.lunar_month
            assert ours.day == ref.lunar_day
            assert ours.is_leap is bool(ref.leap_month)
            checked += 1
            cursor += timedelta(days=53)
        assert checked >= 600

    def test_zhdate_reverse_on_leap_month(self) -> None:
        ours = lunar_to_solar(2020, 4, 1, is_leap=True)
        ref = ZhDate(2020, 4, 1, leap_month=True).to_datetime().date()
        assert ours.to_date() == ref


class TestYearBoundaryEdgeCases:
    """AC: Unit tests cover year boundaries."""

    def test_day_before_and_on_chinese_new_year(self) -> None:
        before = solar_to_lunar(2024, 2, 9)
        on_cny = solar_to_lunar(2024, 2, 10)
        assert before.year == 2023
        assert before.month == 12
        assert on_cny.year == 2024
        assert on_cny.month == 1
        assert on_cny.day == 1

    def test_supported_range_constants(self) -> None:
        assert SOLAR_MIN == date(1900, 1, 31)
        assert SOLAR_MAX == date(2100, 12, 31)
        assert LUNAR_YEAR_MIN == 1900
        assert LUNAR_YEAR_MAX == 2100

    def test_traditional_label_uses_traditional_chinese(self) -> None:
        label = LunarDate(2020, 4, 1, is_leap=True).traditional_label()
        assert label == "農曆2020年閏四月初一"
        assert "农历" not in label  # reject Simplified


class TestSharedModuleForBothEngines:
    """AC: Shared module used by both engines."""

    def test_package_exports_from_engine_calendar(self) -> None:
        mod = importlib.import_module("engine.calendar")
        for name in (
            "solar_to_lunar",
            "lunar_to_solar",
            "leap_month",
            "lunar_month_days",
            "LunarDate",
            "SolarDate",
        ):
            assert hasattr(mod, name)

    def test_bazi_and_ziwei_can_share_same_import_path(self) -> None:
        """Simulate both engines importing the shared calendar helper."""

        def bazi_engine_convert(y: int, m: int, d: int) -> LunarDate:
            from engine.calendar.lunar import solar_to_lunar as convert

            return convert(y, m, d)

        def ziwei_engine_convert(y: int, m: int, d: int) -> LunarDate:
            from engine.calendar.lunar import solar_to_lunar as convert

            return convert(y, m, d)

        a = bazi_engine_convert(2020, 5, 23)
        b = ziwei_engine_convert(2020, 5, 23)
        assert a == b == LunarDate(2020, 4, 1, is_leap=True)
