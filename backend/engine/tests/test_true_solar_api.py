"""Unit tests for NS-53 true_solar API façade (時辰 change + city goldens).

Acceptance coverage
-------------------
1. Calculation applies longitude offset + Equation of Time
2. Response fields include TST ISO + offset minutes + 時辰 changed
3. Golden tests for HK / SG / TW (Alex-class −23 m)
"""

from __future__ import annotations

from datetime import datetime, timedelta

import pytest

from engine.calendar.true_solar import (
    ALGORITHM_SOURCE,
    SolarConvertError,
    SolarConvertResult,
    convert_true_solar,
    correct_true_solar_time,
    shichen_for_datetime,
)
from engine.calendar.true_solar_time import equation_of_time_minutes

# ---------------------------------------------------------------------------
# Golden city fixtures (Product Spec / Alex Bazi narrative)
# ---------------------------------------------------------------------------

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
    def test_source_mentions_eot_and_longitude(self) -> None:
        assert "Equation of Time" in ALGORITHM_SOURCE or "均時差" in ALGORITHM_SOURCE
        assert "Longitude" in ALGORITHM_SOURCE or "meridian" in ALGORITHM_SOURCE.lower()

    def test_module_is_not_separate_service(self) -> None:
        import engine.calendar.true_solar as mod

        doc = mod.__doc__ or ""
        assert "真太陽時" in doc
        assert "no separate" in doc.lower() or "no duplicate" in doc.lower()


class TestConvertAppliesLongitudeAndEot:
    """AC: Calculation applies longitude offset + Equation of Time."""

    def test_total_is_longitude_plus_eot(self) -> None:
        result = convert_true_solar(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert result.total_offset_minutes == pytest.approx(
            result.longitude_offset_minutes + result.equation_of_time_minutes
        )
        assert result.equation_of_time_minutes == pytest.approx(
            equation_of_time_minutes(ALEX_HK["civil"].date()), abs=1e-9
        )
        assert result.true_solar_datetime == result.civil_datetime + timedelta(
            minutes=result.total_offset_minutes
        )

    def test_matches_ns07_core(self) -> None:
        facade = convert_true_solar(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        core = correct_true_solar_time(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert facade.true_solar_datetime == core.true_solar_datetime
        assert facade.total_offset_minutes == pytest.approx(core.total_offset_minutes)


class TestShichenChangeContract:
    """AC: Response reports whether 時辰 changed."""

    def test_alex_hk_afternoon_same_shichen_or_flag_consistent(self) -> None:
        result = convert_true_solar(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert result.civil_shichen == shichen_for_datetime(result.civil_datetime)
        assert result.true_solar_shichen == shichen_for_datetime(
            result.true_solar_datetime
        )
        assert result.shichen_changed == (
            result.civil_shichen != result.true_solar_shichen
        )

    def test_boundary_flip_near_shichen_edge(self) -> None:
        """Civil just after 未 start (13:00); large negative offset → 午."""
        # 未 = 13:00–14:59. Civil 13:05 + ≈−29 m → ~12:35 → 午.
        civil = datetime(1992, 7, 18, 13, 5, 0)
        result = convert_true_solar(
            civil,
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert result.civil_shichen == "未"
        assert result.true_solar_shichen == "午"
        assert result.shichen_changed is True

    def test_to_dict_includes_iso_and_offset_and_flag(self) -> None:
        result = convert_true_solar(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert isinstance(result, SolarConvertResult)
        payload = result.to_dict()
        assert "T" in payload["true_solar_datetime"]
        assert isinstance(payload["total_offset_minutes"], float)
        assert isinstance(payload["shichen_changed"], bool)


class TestGoldenCitiesAlexClass:
    """AC: Golden tests for HK / SG / TW (Alex-class −23 m)."""

    def test_hong_kong_longitude_alex_class_minus_23(self) -> None:
        result = convert_true_solar(
            ALEX_HK["civil"],
            latitude=ALEX_HK["lat"],
            longitude=ALEX_HK["lng"],
            timezone_name=ALEX_HK["tz"],
        )
        assert result.longitude_offset_minutes == pytest.approx(-23.3224, abs=0.05)
        assert round(result.longitude_offset_minutes) == -23
        assert result.total_offset_minutes == pytest.approx(-29.5, abs=1.5)

    def test_taipei_east_of_meridian(self) -> None:
        result = convert_true_solar(
            TAIPEI["civil"],
            latitude=TAIPEI["lat"],
            longitude=TAIPEI["lng"],
            timezone_name=TAIPEI["tz"],
        )
        assert result.longitude_offset_minutes == pytest.approx(6.2616, abs=0.05)
        assert result.longitude_offset_minutes > 0

    def test_singapore_large_west_offset(self) -> None:
        result = convert_true_solar(
            SINGAPORE["civil"],
            latitude=SINGAPORE["lat"],
            longitude=SINGAPORE["lng"],
            timezone_name=SINGAPORE["tz"],
        )
        assert result.longitude_offset_minutes == pytest.approx(-64.7208, abs=0.05)
        assert result.total_offset_minutes < -60

    @pytest.mark.parametrize(
        "city",
        [ALEX_HK, TAIPEI, SINGAPORE],
        ids=["hong_kong", "taipei", "singapore"],
    )
    def test_city_eot_participates(self, city: dict) -> None:
        result = convert_true_solar(
            city["civil"],
            latitude=city["lat"],
            longitude=city["lng"],
            timezone_name=city["tz"],
        )
        assert result.equation_of_time_minutes != 0.0
        assert result.true_solar_datetime != result.civil_datetime


class TestErrors:
    def test_unknown_timezone(self) -> None:
        with pytest.raises(SolarConvertError, match="timezone"):
            convert_true_solar(
                ALEX_HK["civil"],
                latitude=ALEX_HK["lat"],
                longitude=ALEX_HK["lng"],
                timezone_name="Not/AZone",
            )

    def test_bad_latitude(self) -> None:
        with pytest.raises(SolarConvertError):
            convert_true_solar(
                ALEX_HK["civil"],
                latitude=99.0,
                longitude=ALEX_HK["lng"],
                timezone_name=ALEX_HK["tz"],
            )
