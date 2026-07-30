"""Unit tests for 真太陽時 correction (NS-07).

Acceptance coverage
-------------------
1. Given lat/lng + civil time → corrected true solar time
2. Equation of time + longitude offset applied
3. Timezone at birth handled (no DST mis-application for historical dates)
4. Unit tests for known cities (Taipei, HK, Singapore)
"""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

import pytest

from engine.calendar.true_solar_time import (
    ALGORITHM_SOURCE,
    DEGREES_PER_HOUR,
    MINUTES_PER_DEGREE,
    YEAR_MAX,
    YEAR_MIN,
    TrueSolarTimeError,
    TrueSolarTimeResult,
    correct_true_solar_time,
    day_of_year,
    equation_of_time_minutes,
    longitude_offset_minutes,
    standard_meridian_degrees,
    standard_utc_offset,
    true_solar_time,
)

# ---------------------------------------------------------------------------
# Golden city fixtures (Product Spec / Alex Bazi narrative)
# ---------------------------------------------------------------------------

# Alex — Hong Kong ≈ 114.17°E, 1992-07-18 14:05 HKT
# Longitude component ≈ 4*(114.1694−120) ≈ −23.3 m (Alex-class −23 m).
ALEX_HK = {
    "name": "Hong Kong",
    "lat": 22.3193,
    "lng": 114.1694,
    "tz": "Asia/Hong_Kong",
    "civil": datetime(1992, 7, 18, 14, 5, 0),
}

TAIPEI = {
    "name": "Taipei",
    "lat": 25.0330,
    "lng": 121.5654,
    "tz": "Asia/Taipei",
    "civil": datetime(1992, 7, 18, 14, 5, 0),
}

SINGAPORE = {
    "name": "Singapore",
    "lat": 1.3521,
    "lng": 103.8198,
    "tz": "Asia/Singapore",
    "civil": datetime(1992, 7, 18, 14, 5, 0),
}


class TestAlgorithmDocumentation:
    def test_algorithm_source_mentions_eot_and_longitude(self) -> None:
        assert "Equation of Time" in ALGORITHM_SOURCE or "均時差" in ALGORITHM_SOURCE
        assert "Longitude" in ALGORITHM_SOURCE or "meridian" in ALGORITHM_SOURCE.lower()

    def test_module_docstring_cites_true_solar(self) -> None:
        import engine.calendar.true_solar_time as mod

        doc = mod.__doc__ or ""
        assert "真太陽時" in doc
        assert "Equation of Time" in doc or "均時差" in doc


class TestLongitudeOffset:
    """AC: longitude offset applied (經度改正)."""

    def test_minutes_per_degree_constant(self) -> None:
        assert MINUTES_PER_DEGREE == 4.0
        assert DEGREES_PER_HOUR == 15.0

    def test_standard_meridian_for_utc_plus_8(self) -> None:
        meridian = standard_meridian_degrees(timedelta(hours=8))
        assert meridian == pytest.approx(120.0)

    def test_hong_kong_longitude_is_alex_class_minus_23(self) -> None:
        """Product narrative: HK @ 114.17°E → ≈ −23 minutes vs 120°."""
        offset = longitude_offset_minutes(ALEX_HK["lng"], 120.0)
        assert offset == pytest.approx(-23.3224, abs=0.01)
        assert round(offset) == -23

    def test_taipei_slightly_east_of_meridian(self) -> None:
        offset = longitude_offset_minutes(TAIPEI["lng"], 120.0)
        assert offset == pytest.approx(6.2616, abs=0.01)
        assert offset > 0

    def test_singapore_strongly_west_of_meridian(self) -> None:
        offset = longitude_offset_minutes(SINGAPORE["lng"], 120.0)
        assert offset == pytest.approx(-64.7208, abs=0.01)
        assert offset < -60


class TestEquationOfTime:
    """AC: Equation of Time applied (均時差)."""

    def test_eot_nonzero_on_alex_date(self) -> None:
        eot = equation_of_time_minutes(ALEX_HK["civil"].date())
        # Mid-July NOAA EoT is around −6 minutes (sun "slow").
        assert eot == pytest.approx(-6.2, abs=1.0)
        assert eot != 0.0

    def test_eot_near_zero_around_equinox_mid_april(self) -> None:
        # Mid-April EoT crosses near zero; magnitude should be small.
        eot = equation_of_time_minutes(datetime(2024, 4, 16).date())
        assert abs(eot) < 2.0

    def test_eot_february_negative_large(self) -> None:
        # Early February: EoT near annual minimum (~−14 min).
        eot = equation_of_time_minutes(datetime(2024, 2, 11).date())
        assert eot < -10.0

    def test_day_of_year_accounts_for_leap(self) -> None:
        assert day_of_year(datetime(1992, 7, 18).date()) == 200  # leap
        assert day_of_year(datetime(1993, 7, 18).date()) == 199  # common


class TestCorrectTrueSolarTime:
    """AC: lat/lng + civil time → corrected true solar time."""

    def test_result_applies_longitude_plus_eot(self) -> None:
        result = correct_true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        expected_total = (
            result.longitude_offset_minutes + result.equation_of_time_minutes
        )
        assert result.total_offset_minutes == pytest.approx(expected_total)
        assert result.true_solar_datetime == result.civil_datetime + timedelta(
            minutes=result.total_offset_minutes
        )

    def test_alex_hk_longitude_component_minus_23(self) -> None:
        result = correct_true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert result.longitude_offset_minutes == pytest.approx(-23.3224, abs=0.05)
        # Full TST = longitude (−23.3) + EoT (~−6) ≈ −29 m → ~13:35.
        assert result.total_offset_minutes == pytest.approx(-29.5, abs=1.5)
        assert result.true_solar_datetime.hour == 13
        assert result.true_solar_datetime.minute == pytest.approx(35, abs=2)

    def test_alias_true_solar_time_matches(self) -> None:
        a = correct_true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        b = true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert a == b

    def test_civil_attached_to_fixed_standard_offset(self) -> None:
        result = correct_true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert result.civil_datetime.utcoffset() == timedelta(hours=8)
        assert result.true_solar_datetime.utcoffset() == timedelta(hours=8)
        assert result.standard_meridian_deg == pytest.approx(120.0)

    def test_rounded_offset_property(self) -> None:
        result = correct_true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert isinstance(result, TrueSolarTimeResult)
        assert result.total_offset_minutes_rounded == int(
            round(result.total_offset_minutes)
        )


class TestKnownCities:
    """AC: unit tests for Taipei, Hong Kong, Singapore."""

    @pytest.mark.parametrize(
        "city,expected_long_sign,long_approx",
        [
            (ALEX_HK, -1, -23.32),
            (TAIPEI, +1, 6.26),
            (SINGAPORE, -1, -64.72),
        ],
        ids=["hong_kong", "taipei", "singapore"],
    )
    def test_city_longitude_offset_sign_and_magnitude(
        self,
        city: dict,
        expected_long_sign: int,
        long_approx: float,
    ) -> None:
        result = correct_true_solar_time(
            city["civil"],
            latitude=city["lat"],
            longitude=city["lng"],
            timezone_name=city["tz"],
        )
        assert result.longitude_offset_minutes == pytest.approx(long_approx, abs=0.05)
        assert (result.longitude_offset_minutes > 0) == (expected_long_sign > 0)
        # EoT must participate in the total (not longitude-only).
        assert result.equation_of_time_minutes != 0.0
        assert result.total_offset_minutes != pytest.approx(
            result.longitude_offset_minutes, abs=0.01
        )
        assert result.true_solar_datetime != result.civil_datetime

    def test_singapore_correction_larger_than_hong_kong(self) -> None:
        hk = correct_true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        sg = correct_true_solar_time(
            SINGAPORE["civil"],
            latitude=SINGAPORE["lat"],
            longitude=SINGAPORE["lng"],
            timezone_name=SINGAPORE["tz"],
        )
        assert sg.total_offset_minutes < hk.total_offset_minutes
        assert sg.total_offset_minutes < -60

    def test_taipei_true_solar_ahead_of_civil(self) -> None:
        result = correct_true_solar_time(
            TAIPEI["civil"],
            latitude=TAIPEI["lat"],
            longitude=TAIPEI["lng"],
            timezone_name=TAIPEI["tz"],
        )
        # Longitude +6 with EoT −6 → near civil; still a defined correction.
        assert result.longitude_offset_minutes > 0
        assert abs(result.total_offset_minutes) < 15


class TestNoDstMisapplication:
    """AC: timezone at birth handled — no historical DST mis-application."""

    def test_standard_offset_ignores_1975_hong_kong_dst(self) -> None:
        """Asia/Hong_Kong observed DST in 1975 (UTC+9); charts must use +8."""
        summer = datetime(1975, 7, 18, 14, 5, 0)
        # ZoneInfo would report +09:00 with dst=1h on this date.
        zi = ZoneInfo("Asia/Hong_Kong")
        assert summer.replace(tzinfo=zi).utcoffset() == timedelta(hours=9)
        assert summer.replace(tzinfo=zi).dst() == timedelta(hours=1)

        std = standard_utc_offset("Asia/Hong_Kong", summer)
        assert std == timedelta(hours=8)

        result = correct_true_solar_time(
            summer,
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name="Asia/Hong_Kong",
        )
        assert result.standard_utc_offset == timedelta(hours=8)
        assert result.civil_datetime.utcoffset() == timedelta(hours=8)
        assert result.standard_meridian_deg == pytest.approx(120.0)

    def test_standard_offset_ignores_1975_taipei_dst(self) -> None:
        summer = datetime(1975, 7, 18, 10, 0, 0)
        zi = ZoneInfo("Asia/Taipei")
        assert summer.replace(tzinfo=zi).dst() == timedelta(hours=1)

        result = correct_true_solar_time(
            summer,
            latitude=TAIPEI["lat"],
            longitude=TAIPEI["lng"],
            timezone_name="Asia/Taipei",
        )
        assert result.standard_utc_offset == timedelta(hours=8)
        assert result.civil_datetime.hour == 10  # wall clock preserved
        assert result.civil_datetime.utcoffset() == timedelta(hours=8)

    def test_aware_dst_input_reinterpreted_as_standard_wall_clock(self) -> None:
        """Even if caller passes a DST-aware datetime, keep wall fields + std tz."""
        zi = ZoneInfo("Asia/Hong_Kong")
        aware_dst = datetime(1975, 7, 18, 14, 5, tzinfo=zi)
        result = correct_true_solar_time(
            aware_dst,
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name="Asia/Hong_Kong",
        )
        assert result.civil_datetime.hour == 14
        assert result.civil_datetime.minute == 5
        assert result.civil_datetime.utcoffset() == timedelta(hours=8)

    def test_modern_date_also_uses_standard_offset(self) -> None:
        result = correct_true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert result.standard_utc_offset == timedelta(hours=8)


class TestValidation:
    def test_rejects_unknown_timezone(self) -> None:
        with pytest.raises(TrueSolarTimeError, match="timezone"):
            correct_true_solar_time(
                ALEX_HK["civil"],
                latitude=0.0,
                longitude=0.0,
                timezone_name="Mars/Olympus",
            )

    def test_rejects_latitude_out_of_range(self) -> None:
        with pytest.raises(TrueSolarTimeError, match="latitude"):
            correct_true_solar_time(
                ALEX_HK["civil"],
                latitude=95.0,
                longitude=114.0,
                timezone_name="Asia/Hong_Kong",
            )

    def test_rejects_longitude_out_of_range(self) -> None:
        with pytest.raises(TrueSolarTimeError, match="longitude"):
            correct_true_solar_time(
                ALEX_HK["civil"],
                latitude=22.0,
                longitude=200.0,
                timezone_name="Asia/Hong_Kong",
            )

    def test_rejects_year_outside_supported_window(self) -> None:
        with pytest.raises(TrueSolarTimeError, match="range"):
            correct_true_solar_time(
                datetime(YEAR_MIN - 1, 6, 1, 12, 0),
                latitude=22.0,
                longitude=114.0,
                timezone_name="Asia/Hong_Kong",
            )
        with pytest.raises(TrueSolarTimeError, match="range"):
            correct_true_solar_time(
                datetime(YEAR_MAX + 1, 6, 1, 12, 0),
                latitude=22.0,
                longitude=114.0,
                timezone_name="Asia/Hong_Kong",
            )

    def test_endpoints_of_supported_range_accepted(self) -> None:
        for year in (YEAR_MIN, YEAR_MAX):
            result = correct_true_solar_time(
                datetime(year, 6, 15, 12, 0),
                latitude=1.35,
                longitude=103.82,
                timezone_name="Asia/Singapore",
            )
            assert result.true_solar_datetime.year == year
