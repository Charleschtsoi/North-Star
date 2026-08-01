"""Unit tests for 八字 四柱排盤 core (NS-09).

Acceptance coverage
-------------------
1. Input: solar or lunar birth data + gender + location
2. Output: four pillars with 天干地支
3. Uses 真太陽時 + 節氣 boundaries
4. Validated against ≥20 reference charts
5. JSON schema documented
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest
import sxtwl

from engine.bazi.chart import (
    ALGORITHM_SOURCE,
    BAZI_CHART_JSON_SCHEMA,
    BAZI_CHART_SCHEMA_VERSION,
    BaziChartError,
    BirthInput,
    CalendarKind,
    Gender,
    bazi_chart_json_schema,
    cast_bazi_chart,
    serialize_bazi_chart,
)
from engine.calendar.lunar import lunar_to_solar
from engine.calendar.solar_terms import month_pillar_jie
from engine.calendar.stem_branch import BRANCHES_ZH, STEMS_ZH, month_ganzhi

DATA_DIR = Path(__file__).resolve().parents[1] / "data"
REFERENCE_PATH = DATA_DIR / "bazi_reference_charts.json"
SCHEMA_PATH = DATA_DIR / "bazi_chart.schema.json"

STEMS = "甲乙丙丁戊己庚辛壬癸"
BRANCHES = "子丑寅卯辰巳午未申酉戌亥"


def _load_references() -> list[dict]:
    return json.loads(REFERENCE_PATH.read_text(encoding="utf-8"))


REFERENCES = _load_references()


def _birth_from_ref(ref: dict, *, calendar: str = "solar") -> BirthInput:
    loc = ref["location"]
    civil = ref["civil"]
    if calendar == "solar":
        return BirthInput(
            calendar=CalendarKind.SOLAR,
            year=civil["year"],
            month=civil["month"],
            day=civil["day"],
            hour=civil["hour"],
            minute=civil["minute"],
            gender=Gender(ref["gender"]),
            latitude=loc["latitude"],
            longitude=loc["longitude"],
            timezone_name=loc["timezone"],
        )
    lunar = ref["lunar_label"]
    return BirthInput(
        calendar=CalendarKind.LUNAR,
        year=lunar["year"],
        month=lunar["month"],
        day=lunar["day"],
        hour=civil["hour"],
        minute=civil["minute"],
        gender=Gender(ref["gender"]),
        latitude=loc["latitude"],
        longitude=loc["longitude"],
        timezone_name=loc["timezone"],
        is_leap=bool(lunar["is_leap"]),
    )


class TestAlgorithmDocumentation:
    def test_algorithm_mentions_tst_and_jieqi(self) -> None:
        assert "真太陽時" in ALGORITHM_SOURCE or "Equation of Time" in ALGORITHM_SOURCE
        assert "節" in ALGORITHM_SOURCE or "立春" in ALGORITHM_SOURCE

    def test_module_docstring_covers_pipeline(self) -> None:
        import engine.bazi.chart as mod

        doc = mod.__doc__ or ""
        assert "真太陽時" in doc
        assert "節氣" in doc
        assert "農曆" in doc or "lunar" in doc.lower()


class TestSolarAndLunarInput:
    """AC: Input solar or lunar birth data + gender + location."""

    def test_solar_alex_requires_gender_and_location(self) -> None:
        ref = next(r for r in REFERENCES if r["id"] == "alex_hk")
        chart = cast_bazi_chart(_birth_from_ref(ref, calendar="solar"))
        assert chart.input.gender is Gender.MALE
        assert chart.input.latitude == pytest.approx(22.3193)
        assert chart.input.longitude == pytest.approx(114.1694)
        assert chart.labels == ref["expected_labels"]

    def test_lunar_input_matches_solar_for_alex(self) -> None:
        ref = next(r for r in REFERENCES if r["id"] == "alex_hk")
        solar_chart = cast_bazi_chart(_birth_from_ref(ref, calendar="solar"))
        lunar_chart = cast_bazi_chart(_birth_from_ref(ref, calendar="lunar"))
        assert solar_chart.labels == lunar_chart.labels
        assert lunar_chart.input.calendar is CalendarKind.LUNAR
        assert lunar_chart.solar_date.year == ref["civil"]["year"]
        assert lunar_chart.solar_date.month == ref["civil"]["month"]
        assert lunar_chart.solar_date.day == ref["civil"]["day"]

    def test_lunar_leap_flag_round_trip(self) -> None:
        # 2020 閏四月初一 → solar 2020-05-23 (same as hk_leap_month_era day).
        solar = lunar_to_solar(2020, 4, 1, is_leap=True)
        birth = BirthInput(
            calendar=CalendarKind.LUNAR,
            year=2020,
            month=4,
            day=1,
            hour=9,
            minute=0,
            gender=Gender.MALE,
            latitude=22.3193,
            longitude=114.1694,
            timezone_name="Asia/Hong_Kong",
            is_leap=True,
        )
        chart = cast_bazi_chart(birth)
        assert chart.solar_date.year == solar.year
        assert chart.lunar_date.is_leap is True

    def test_invalid_hour_rejected(self) -> None:
        with pytest.raises(BaziChartError):
            BirthInput(
                calendar=CalendarKind.SOLAR,
                year=1992,
                month=7,
                day=18,
                hour=24,
                minute=0,
                gender=Gender.MALE,
                latitude=22.3,
                longitude=114.2,
                timezone_name="Asia/Hong_Kong",
            )

    def test_unknown_timezone_rejected(self) -> None:
        with pytest.raises(BaziChartError):
            cast_bazi_chart(
                BirthInput(
                    calendar=CalendarKind.SOLAR,
                    year=1992,
                    month=7,
                    day=18,
                    hour=14,
                    minute=5,
                    gender=Gender.FEMALE,
                    latitude=22.3,
                    longitude=114.2,
                    timezone_name="Mars/Phobos",
                )
            )


class TestFourPillarsOutput:
    """AC: Output four pillars with 天干地支."""

    def test_pillars_have_stem_and_branch(self) -> None:
        ref = REFERENCES[0]
        chart = cast_bazi_chart(_birth_from_ref(ref))
        for kind in ("year", "month", "day", "hour"):
            label = chart.labels[kind]
            assert len(label) == 2
            assert label[0] in STEMS_ZH
            assert label[1] in BRANCHES_ZH

    def test_day_master_is_day_stem(self) -> None:
        ref = next(r for r in REFERENCES if r["id"] == "alex_hk")
        chart = cast_bazi_chart(_birth_from_ref(ref))
        assert chart.day_master == "乙"
        assert chart.pillars.day.ganzhi.stem == "乙"


class TestTrueSolarTimeAndJieqi:
    """AC: Uses 真太陽時 + 節氣 boundaries."""

    def test_chart_uses_tst_not_civil_for_hour(self) -> None:
        # Civil 13:00 HK — near 午/未 edge; TST (~12:30) stays 午時.
        ref = next(r for r in REFERENCES if r["id"] == "hk_wei_boundary")
        chart = cast_bazi_chart(_birth_from_ref(ref))
        civil_pillars_hour_branch = "未"  # 13:00 civil is 未時 start
        # After TST (~−29.5m → ~12:30) hour is 午.
        assert chart.labels["hour"][1] == "午"
        assert chart.labels["hour"][1] != civil_pillars_hour_branch
        assert chart.true_solar.total_offset_minutes < 0

    def test_month_pillar_matches_jie_boundary(self) -> None:
        ref = next(r for r in REFERENCES if r["id"] == "alex_hk")
        chart = cast_bazi_chart(_birth_from_ref(ref))
        jie = month_pillar_jie(chart.true_solar.true_solar_datetime)
        expected_month = month_ganzhi(chart.true_solar.true_solar_datetime)
        assert chart.pillars.month.ganzhi.label == expected_month.label
        assert jie.name_zh  # resolved via 節, not 中氣

    def test_tst_breakdown_present_on_chart(self) -> None:
        chart = cast_bazi_chart(_birth_from_ref(REFERENCES[0]))
        assert isinstance(chart.true_solar.longitude_offset_minutes, float)
        assert isinstance(chart.true_solar.equation_of_time_minutes, float)
        payload = serialize_bazi_chart(chart)
        ts = payload["birth"]["true_solar"]
        assert "longitude_offset_minutes" in ts
        assert "equation_of_time_minutes" in ts
        assert "total_offset_minutes" in ts


class TestReferenceCharts:
    """AC: Validated against ≥20 reference charts."""

    def test_at_least_twenty_reference_fixtures(self) -> None:
        assert len(REFERENCES) >= 20

    @pytest.mark.parametrize(
        "ref",
        REFERENCES,
        ids=[r["id"] for r in REFERENCES],
    )
    def test_reference_chart_labels(self, ref: dict) -> None:
        chart = cast_bazi_chart(_birth_from_ref(ref))
        assert chart.labels == ref["expected_labels"]

    @pytest.mark.parametrize(
        "ref",
        REFERENCES,
        ids=[r["id"] for r in REFERENCES],
    )
    def test_day_pillar_agrees_with_sxtwl(self, ref: dict) -> None:
        """Independent cross-check: day 干支 vs 壽星/sxtwl on TST date."""
        chart = cast_bazi_chart(_birth_from_ref(ref))
        tst = chart.true_solar.true_solar_datetime
        gz = sxtwl.fromSolar(tst.year, tst.month, tst.day).getDayGZ()
        expected = STEMS[gz.tg] + BRANCHES[gz.dz]
        assert chart.labels["day"] == expected

    @pytest.mark.parametrize(
        "ref",
        [r for r in REFERENCES if not r["lunar_label"]["is_leap"]][:8],
        ids=[r["id"] for r in REFERENCES if not r["lunar_label"]["is_leap"]][:8],
    )
    def test_lunar_path_matches_solar_path(self, ref: dict) -> None:
        solar = cast_bazi_chart(_birth_from_ref(ref, calendar="solar"))
        lunar = cast_bazi_chart(_birth_from_ref(ref, calendar="lunar"))
        assert solar.labels == lunar.labels

    def test_alex_day_is_yiwei_not_product_mock_bingwu(self) -> None:
        """Product mock day 丙午 is narrative; engine/sxtwl day is 乙未."""
        ref = next(r for r in REFERENCES if r["id"] == "alex_hk")
        chart = cast_bazi_chart(_birth_from_ref(ref))
        assert chart.labels["day"] == "乙未"
        assert chart.labels["year"] == "壬申"
        assert chart.labels["month"] == "丁未"
        assert chart.labels["hour"] == "癸未"


class TestJsonSchemaDocumented:
    """AC: JSON schema documented."""

    def test_schema_constant_matches_file(self) -> None:
        assert SCHEMA_PATH.is_file()
        on_disk = json.loads(SCHEMA_PATH.read_text(encoding="utf-8"))
        assert on_disk["title"] == BAZI_CHART_JSON_SCHEMA["title"]
        assert on_disk["properties"]["version"]["const"] == BAZI_CHART_SCHEMA_VERSION

    def test_bazi_chart_json_schema_helper(self) -> None:
        schema = bazi_chart_json_schema()
        assert schema["$id"].endswith("bazi_chart.schema.json")
        assert "pillars" in schema["required"]
        assert "labels" in schema["required"]

    def test_serialized_payload_has_required_keys(self) -> None:
        chart = cast_bazi_chart(_birth_from_ref(REFERENCES[0]))
        payload = serialize_bazi_chart(chart)
        for key in BAZI_CHART_JSON_SCHEMA["required"]:
            assert key in payload
        assert payload["version"] == BAZI_CHART_SCHEMA_VERSION
        assert payload["schema"] == "bazi_chart"
        assert payload["labels"]["year"]
        assert payload["pillars"]["day"]["stem"]["zh"] == chart.day_master
        assert payload["birth"]["true_solar"]["datetime"]
        assert payload["gender_zh"] in ("男", "女")

    def test_serialized_pillar_labels_are_traditional_chinese(self) -> None:
        chart = cast_bazi_chart(_birth_from_ref(REFERENCES[0]))
        payload = serialize_bazi_chart(chart)
        for kind in ("year", "month", "day", "hour"):
            label = payload["labels"][kind]
            assert label[0] in STEMS
            assert label[1] in BRANCHES
