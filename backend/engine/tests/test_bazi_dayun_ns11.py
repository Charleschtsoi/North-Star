"""Unit tests for 八字 大運 / 流年 / 流月 timeline (NS-11).

Acceptance coverage
-------------------
1. 大運起運 from gender + year stem yin/yang
2. Sequence of 10-year 大運 pillars
3. 流年 for selected decade; 流月 for selected year
4. Current period flagged
5. Golden tests vs reference engine
"""

from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path

import pytest

from engine.bazi.chart import BirthInput, CalendarKind, Gender, cast_bazi_chart
from engine.bazi.dayun import (
    ALGORITHM_SOURCE,
    DayunDecade,
    DayunError,
    build_dayun_timeline,
    dayun_direction,
    flag_current_periods,
    is_yang_stem,
    liunian_for_decade,
    liuyue_for_year,
    serialize_dayun_timeline,
    step_sexagenary,
    verify_against_reference,
)
from engine.calendar.solar_terms import BEIJING_TZ
from engine.calendar.stem_branch import GanZhi, ganzhi_from_sexagenary_index

DATA_DIR = Path(__file__).resolve().parents[1] / "data"
REFERENCE_PATH = DATA_DIR / "bazi_dayun_reference.json"


def _load_references() -> list[dict]:
    return json.loads(REFERENCE_PATH.read_text(encoding="utf-8"))["cases"]


REFERENCES = _load_references()


def _birth_from_case(case: dict) -> BirthInput:
    b = case["birth"]
    return BirthInput(
        calendar=CalendarKind.SOLAR,
        year=b["year"],
        month=b["month"],
        day=b["day"],
        hour=b["hour"],
        minute=b["minute"],
        gender=Gender(b["gender"]),
        latitude=b["lat"],
        longitude=b["lng"],
        timezone_name=b["tz"],
    )


def _ref_dt(case: dict) -> datetime:
    return datetime.fromisoformat(case["reference"])


# ---------------------------------------------------------------------------
# AC: 大運起運 from gender + year stem yin/yang
# ---------------------------------------------------------------------------


class TestQiYunDirection:
    """陽男陰女順行 · 陰男陽女逆行."""

    def test_algorithm_documents_rules(self) -> None:
        assert "大運" in ALGORITHM_SOURCE or "起運" in ALGORITHM_SOURCE
        assert "五虎遁" in ALGORITHM_SOURCE
        assert "yin/yang" in ALGORITHM_SOURCE or "gender" in ALGORITHM_SOURCE

    @pytest.mark.parametrize(
        ("stem_index", "yang"),
        [
            (0, True),   # 甲
            (1, False),  # 乙
            (8, True),   # 壬
            (9, False),  # 癸
        ],
    )
    def test_yang_stem_parity(self, stem_index: int, yang: bool) -> None:
        assert is_yang_stem(stem_index) is yang

    def test_yang_male_forward(self) -> None:
        assert dayun_direction(gender=Gender.MALE, year_stem_index=0) is True  # 甲男

    def test_yin_female_forward(self) -> None:
        assert dayun_direction(gender=Gender.FEMALE, year_stem_index=1) is True  # 乙女

    def test_yin_male_reverse(self) -> None:
        assert dayun_direction(gender=Gender.MALE, year_stem_index=1) is False  # 乙男

    def test_yang_female_reverse(self) -> None:
        assert dayun_direction(gender=Gender.FEMALE, year_stem_index=0) is False  # 甲女

    def test_alex_male_uses_lichun_adjacent_jie(self) -> None:
        case = next(c for c in REFERENCES if c["id"] == "alex_hk_male")
        chart = cast_bazi_chart(_birth_from_case(case))
        tl = build_dayun_timeline(chart, reference=_ref_dt(case))
        assert tl.forward is True
        assert tl.direction_zh == "順行"
        assert tl.adjacent_jie.name_zh == "立秋"
        assert tl.qi_yun_days > 0
        assert 0 < tl.start_age_years <= 12


# ---------------------------------------------------------------------------
# AC: Sequence of 10-year 大運 pillars
# ---------------------------------------------------------------------------


class TestDayunSequence:
    def test_eight_decades_ten_years_each(self) -> None:
        case = next(c for c in REFERENCES if c["id"] == "alex_hk_male")
        chart = cast_bazi_chart(_birth_from_case(case))
        tl = build_dayun_timeline(chart, decade_count=8)
        assert len(tl.decades) == 8
        for i, d in enumerate(tl.decades):
            assert d.end_age == d.start_age + 9
            if i > 0:
                assert d.start_age == tl.decades[i - 1].start_age + 10
                # 順行: sexagenary +1 each decade
                assert d.pillar.sexagenary_index == (
                    tl.decades[i - 1].pillar.sexagenary_index + 1
                ) % 60

    def test_reverse_steps_backward(self) -> None:
        case = next(c for c in REFERENCES if c["id"] == "alex_hk_female")
        chart = cast_bazi_chart(_birth_from_case(case))
        tl = build_dayun_timeline(chart)
        assert tl.forward is False
        for i in range(1, len(tl.decades)):
            assert tl.decades[i].pillar.sexagenary_index == (
                tl.decades[i - 1].pillar.sexagenary_index - 1
            ) % 60

    def test_first_pillar_steps_from_month(self) -> None:
        case = next(c for c in REFERENCES if c["id"] == "alex_hk_male")
        chart = cast_bazi_chart(_birth_from_case(case))
        tl = build_dayun_timeline(chart)
        expected = step_sexagenary(chart.pillars.month.ganzhi, 1)
        assert tl.decades[0].pillar.label == expected.label == "戊申"

    def test_decade_count_validation(self) -> None:
        case = REFERENCES[0]
        chart = cast_bazi_chart(_birth_from_case(case))
        with pytest.raises(DayunError):
            build_dayun_timeline(chart, decade_count=0)


# ---------------------------------------------------------------------------
# AC: 流年 for selected decade; 流月 for selected year
# ---------------------------------------------------------------------------


class TestLiunianLiuyue:
    def test_liunian_ten_years(self) -> None:
        case = next(c for c in REFERENCES if c["id"] == "alex_hk_male")
        chart = cast_bazi_chart(_birth_from_case(case))
        tl = build_dayun_timeline(chart)
        decade = tl.decades[0]
        years = liunian_for_decade(decade)
        assert len(years) == 10
        assert years[0].year == decade.start_year
        assert years[-1].year == decade.start_year + 9
        # 1992 壬申 — sanity on formula
        sample = liunian_for_decade(
            DayunDecade(
                index=0,
                pillar=GanZhi(0, 0),
                start_age=0,
                end_age=9,
                start_year=1992,
            )
        )
        assert sample[0].label == "壬申"

    def test_liuyue_twelve_from_wuhu_dun(self) -> None:
        # 2024 甲辰 → 丙寅起
        months = liuyue_for_year(2024)
        assert len(months) == 12
        assert months[0].branch_zh == "寅"
        assert months[0].label == "丙寅"
        assert months[11].branch_zh == "丑"
        assert months[0].month_name_zh == "寅月"

    def test_liuyue_from_ganzhi(self) -> None:
        gz = ganzhi_from_sexagenary_index((2024 - 4) % 60)
        assert gz.stem == "甲"
        months = liuyue_for_year(gz)
        assert months[0].label == "丙寅"


# ---------------------------------------------------------------------------
# AC: Current period flagged
# ---------------------------------------------------------------------------


class TestCurrentFlags:
    def test_current_decade_liunian_liuyue(self) -> None:
        case = next(c for c in REFERENCES if c["id"] == "alex_hk_male")
        chart = cast_bazi_chart(_birth_from_case(case))
        ref = _ref_dt(case)
        tl = build_dayun_timeline(chart, reference=ref)
        current = flag_current_periods(tl, reference=ref)
        assert current["decade"]["label"] == "庚戌"
        assert current["decade"]["is_current"] is True
        assert current["liunian"]["year"] == 2024
        assert current["liunian"]["label"] == "甲辰"
        assert current["liuyue"] is not None
        assert current["liuyue"]["is_current"] is True
        # 2024-06-15 is after 芒種 → 午月 (巳月 ends at 芒種)
        assert current["liuyue"]["branch"] == "午"

    def test_serialize_marks_current_decade(self) -> None:
        case = next(c for c in REFERENCES if c["id"] == "alex_hk_male")
        chart = cast_bazi_chart(_birth_from_case(case))
        ref = _ref_dt(case)
        ser = serialize_dayun_timeline(
            build_dayun_timeline(chart, reference=ref),
            include_liunian=True,
            reference=ref,
        )
        currents = [d for d in ser["decades"] if d["is_current"]]
        assert len(currents) == 1
        assert currents[0]["label"] == "庚戌"
        # 流年 flag inside that decade
        liu = currents[0]["liunian"]
        flagged = [y for y in liu if y["is_current"]]
        assert flagged and flagged[0]["year"] == 2024


# ---------------------------------------------------------------------------
# AC: Golden tests vs reference engine
# ---------------------------------------------------------------------------


class TestGoldenReferences:
    @pytest.mark.parametrize("case", REFERENCES, ids=lambda c: c["id"])
    def test_golden_case(self, case: dict) -> None:
        chart = cast_bazi_chart(_birth_from_case(case))
        ref = _ref_dt(case)
        ser = serialize_dayun_timeline(
            build_dayun_timeline(chart, reference=ref),
            include_liunian=True,
            reference=ref,
        )
        exp = case["expected"]
        assert ser["direction_zh"] == exp["direction_zh"]
        assert ser["year_stem_yang"] is exp["year_stem_yang"]
        assert ser["start_age_rounded"] == exp["start_age_rounded"]
        if "adjacent_jie_zh" in exp:
            assert ser["adjacent_jie"]["name_zh"] == exp["adjacent_jie_zh"]
        for row in exp["decades"]:
            actual = ser["decades"][row["index"]]
            assert actual["label"] == row["label"]
            assert actual["start_age"] == row["start_age"]
            if "end_age" in row:
                assert actual["end_age"] == row["end_age"]
            if "start_year" in row:
                assert actual["start_year"] == row["start_year"]
        if "current_decade_label" in exp:
            assert ser["current"]["decade"]["label"] == exp["current_decade_label"]
        if "current_liunian_year" in exp:
            assert ser["current"]["liunian"]["year"] == exp["current_liunian_year"]
        if "current_liunian_label" in exp:
            assert ser["current"]["liunian"]["label"] == exp["current_liunian_label"]
        if "liuyue_yin_label" in exp:
            assert liuyue_for_year(2024)[0].label == exp["liuyue_yin_label"]

    def test_verify_helper_detects_mismatch(self) -> None:
        diffs = verify_against_reference(
            {"direction_zh": "順行", "start_age_rounded": 7, "decades": [{"label": "戊申"}]},
            {"direction_zh": "逆行", "start_age_rounded": 7, "decades": [{"label": "戊申"}]},
            paths=("direction_zh",),
        )
        assert diffs and "direction_zh" in diffs[0]
