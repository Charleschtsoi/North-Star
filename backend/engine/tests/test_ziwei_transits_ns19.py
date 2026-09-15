"""Unit tests for 紫微 大限 / 流年 / 流月 / 流日 transits (NS-19).

Acceptance coverage
-------------------
1. 大限 start + direction from gender + 五行局
2. Palace rotation for 大限 / 流年 / 流月 / 流日
3. Transit 四化 for selected period
4. Current periods flagged for daily reading
5. MVP: 本命+大限+流年 required; 流時 = Phase 2
"""

from __future__ import annotations

import json
from datetime import date, datetime
from pathlib import Path

import pytest

from engine.bazi.chart import BirthInput, CalendarKind, Gender
from engine.calendar.solar_terms import BEIJING_TZ
from engine.calendar.stem_branch import STEMS_ZH
from engine.ziwei.chart import cast_ziwei_chart
from engine.ziwei.palaces import PALACE_NAMES_ZH
from engine.ziwei.sihua import ZHONGZHOU_TABLE_ZH, compute_sihua
from engine.ziwei.transits import (
    ALGORITHM_SOURCE,
    MVP_REQUIRED_KINDS,
    PHASE2_DEFERRED,
    ZiWeiTransitError,
    build_daxian_timeline,
    build_transits_from_chart,
    daxian_direction,
    flag_current_periods,
    is_yang_stem,
    liunian_for_decade,
    liuri_for_date,
    liuyue_for_year,
    nominal_age,
    overlay_for_daxian,
    overlay_for_period,
    rotate_palaces_from_life_branch,
    serialize_timeline,
    verify_against_reference,
)

DATA_DIR = Path(__file__).resolve().parents[1] / "data"
REFERENCE_PATH = DATA_DIR / "ziwei_transits_reference.json"


def _load_reference() -> dict:
    return json.loads(REFERENCE_PATH.read_text(encoding="utf-8"))


REFERENCES = _load_reference()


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
# AC: 大限 start + direction from gender + 五行局
# ---------------------------------------------------------------------------


class TestDaxianStartAndDirection:
    def test_algorithm_documents_rules(self) -> None:
        assert "大限" in ALGORITHM_SOURCE
        assert "五行局" in ALGORITHM_SOURCE
        assert "Phase 2" in ALGORITHM_SOURCE or "流時" in ALGORITHM_SOURCE

    @pytest.mark.parametrize(
        ("stem_index", "yang"),
        [(0, True), (1, False), (8, True), (9, False)],
    )
    def test_yang_stem_parity(self, stem_index: int, yang: bool) -> None:
        assert is_yang_stem(stem_index) is yang

    @pytest.mark.parametrize("row", REFERENCES["meta"]["direction_matrix"])
    def test_direction_matrix(self, row: dict) -> None:
        gender = Gender(row["gender"])
        stem_i = STEMS_ZH.index(row["stem"])
        assert daxian_direction(gender=gender, year_stem_index=stem_i) is row["forward"]

    @pytest.mark.parametrize("bureau_number", [2, 3, 4, 5, 6])
    def test_start_age_equals_bureau_number(self, bureau_number: int) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        # Force bureau number via rebuild using real chart anchors but
        # substitute start through a synthetic WuXingJu-like path:
        from engine.ziwei.bureau import determine_bureau

        bureau = determine_bureau(
            chart.bazi.pillars.year.ganzhi.stem_index,
            chart.palaces.ming_gong_position,
        )
        # Real Alex is 木三局; for other numbers, temporarily patch number
        # by constructing timeline with a replaced bureau dataclass.
        from dataclasses import replace

        fake = replace(
            bureau,
            number=bureau_number,
            name_zh={2: "水二局", 3: "木三局", 4: "金四局", 5: "土五局", 6: "火六局"}[
                bureau_number
            ],
        )
        tl = build_daxian_timeline(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=fake,
            birth_year=1992,
            decade_count=1,
        )
        assert tl.start_age == bureau_number
        assert tl.decades[0].start_age == bureau_number
        assert tl.decades[0].end_age == bureau_number + 9

    def test_alex_male_forward_wood_bureau(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        tl = build_daxian_timeline(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=1992,
            reference_age=case["expected"]["reference_age"],
        )
        assert tl.forward is True
        assert tl.direction_zh == "順行"
        assert tl.start_age == 3
        assert chart.bureau.name_zh == "木三局"

    def test_alex_female_reverse(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_female")
        chart = cast_ziwei_chart(_birth_from_case(case))
        tl = build_daxian_timeline(
            gender=Gender.FEMALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=1992,
        )
        assert tl.forward is False
        assert tl.direction_zh == "逆行"


# ---------------------------------------------------------------------------
# AC: Palace rotation for 大限 / 流年 / 流月 / 流日
# ---------------------------------------------------------------------------


class TestPalaceRotation:
    def test_rotation_has_twelve_domains_reverse_from_life(self) -> None:
        life_br = 3  # 卯
        palaces = rotate_palaces_from_life_branch(life_br)
        assert len(palaces) == 12
        assert [p.name_zh for p in palaces] == list(PALACE_NAMES_ZH)
        assert palaces[0].branch_index == life_br
        assert palaces[0].is_life is True
        # 逆布: next domain is life_br - 1
        assert palaces[1].branch_index == (life_br - 1) % 12

    def test_daxian_steps_forward_or_reverse(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        ming = chart.palaces.ming_gong_position
        tl = build_daxian_timeline(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=ming,
            bureau=chart.bureau,
            birth_year=1992,
            decade_count=4,
        )
        for i, d in enumerate(tl.decades):
            assert d.life_branch_index == (ming + i) % 12
            ov = overlay_for_daxian(d)
            assert ov.palaces[0].branch_index == d.life_branch_index

        case_f = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_female")
        chart_f = cast_ziwei_chart(_birth_from_case(case_f))
        tl_f = build_daxian_timeline(
            gender=Gender.FEMALE,
            year_stem_index=chart_f.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=ming,
            bureau=chart_f.bureau,
            birth_year=1992,
            decade_count=4,
        )
        for i, d in enumerate(tl_f.decades):
            assert d.life_branch_index == (ming - i) % 12

    def test_liunian_liuyue_liuri_branch_mapping(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        tl = build_daxian_timeline(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=1992,
            decade_count=4,
            reference_age=33,
        )
        decade = next(d for d in tl.decades if d.is_current)
        annuals = liunian_for_decade(
            decade, natal_palaces=chart.palaces.palaces, reference_year=2024
        )
        assert len(annuals) == 10
        for a in annuals:
            assert a.life_branch_index == a.pillar.branch_index
            ov = overlay_for_period(a)
            assert ov.palaces[0].branch_index == a.life_branch_index

        months = liuyue_for_year(
            2024,
            natal_palaces=chart.palaces.palaces,
            reference=_ref_dt(case),
        )
        assert len(months) == 12
        for m in months:
            assert m.life_branch_index == m.pillar.branch_index

        day = liuri_for_date(
            date(2024, 6, 15),
            natal_palaces=chart.palaces.palaces,
            is_current=True,
        )
        assert day.life_branch_index == day.pillar.branch_index
        ov = overlay_for_period(day)
        assert ov.kind == "liuri"
        assert len(ov.palaces) == 12


# ---------------------------------------------------------------------------
# AC: Transit 四化 for selected period
# ---------------------------------------------------------------------------


class TestTransitSiHua:
    def test_daxian_sihua_uses_decade_stem(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        tl = build_daxian_timeline(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=1992,
            decade_count=4,
            reference_age=33,
        )
        decade = next(d for d in tl.decades if d.is_current)
        ov = overlay_for_daxian(decade)
        expected_stars = ZHONGZHOU_TABLE_ZH[decade.stem_index]
        by_kind = ov.sihua.by_kind()
        assert by_kind["lu"].star_name_zh == expected_stars[0]
        assert by_kind["quan"].star_name_zh == expected_stars[1]
        assert by_kind["ke"].star_name_zh == expected_stars[2]
        assert by_kind["ji"].star_name_zh == expected_stars[3]
        assert ov.sihua.year_stem_index == decade.stem_index

    def test_liunian_sihua_matches_year_stem(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        tl = build_daxian_timeline(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=1992,
            decade_count=4,
            reference_age=33,
        )
        decade = next(d for d in tl.decades if d.is_current)
        annual = next(
            a
            for a in liunian_for_decade(
                decade, natal_palaces=chart.palaces.palaces, reference_year=2024
            )
            if a.is_current
        )
        ov = overlay_for_period(annual)
        direct = compute_sihua(annual.stem_index)
        assert ov.sihua.transforms == direct.transforms


# ---------------------------------------------------------------------------
# AC: Current periods flagged for daily reading
# ---------------------------------------------------------------------------


class TestCurrentFlags:
    def test_flag_current_periods_payload(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        age = case["expected"]["reference_age"]
        tl = build_daxian_timeline(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=1992,
            decade_count=4,
            reference_age=age,
        )
        payload = flag_current_periods(
            tl, natal_layout=chart.palaces, reference=_ref_dt(case)
        )
        cur = payload["current"]
        assert cur["daxian"]["label"] == case["expected"]["current_daxian_label"]
        assert cur["daxian"]["is_current"] is True
        assert cur["liunian"]["label"] == case["expected"]["current_liunian_label"]
        assert cur["liunian"]["meta"]["year"] == case["expected"]["current_liunian_year"]
        assert cur["liuyue"]["label"] == case["expected"]["current_liuyue_label"]
        assert cur["liuri"]["label"] == case["expected"]["current_liuri_label"]
        assert cur["liushi"] is None
        assert payload["nominal_age"] == age

    def test_build_transits_from_chart_includes_current(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        payload = build_transits_from_chart(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            palaces=chart.palaces,
            bureau=chart.bureau,
            birth_year=1992,
            reference=_ref_dt(case),
            decade_count=4,
        )
        assert payload["schema"] == "ziwei_transits"
        assert "current_periods" in payload
        assert payload["current_periods"]["current"]["daxian"]["is_current"] is True

    def test_nominal_age_xusui(self) -> None:
        assert nominal_age(date(1992, 7, 18), date(2024, 6, 15)) == 33
        with pytest.raises(ZiWeiTransitError):
            nominal_age(date(2024, 1, 1), date(2023, 1, 1))


# ---------------------------------------------------------------------------
# AC: MVP required kinds; 流時 Phase 2
# ---------------------------------------------------------------------------


class TestMvpScope:
    def test_mvp_requires_daxian_and_liunian(self) -> None:
        assert MVP_REQUIRED_KINDS == ("daxian", "liunian")
        assert "流時" in PHASE2_DEFERRED

    def test_serialize_timeline_documents_phase2(self) -> None:
        case = next(c for c in REFERENCES["cases"] if c["id"] == "alex_hk_male")
        chart = cast_ziwei_chart(_birth_from_case(case))
        tl = build_daxian_timeline(
            gender=Gender.MALE,
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=1992,
        )
        payload = serialize_timeline(tl)
        assert payload["mvp_required"] == ["daxian", "liunian"]
        assert payload["phase2_deferred"] == ["流時"]


# ---------------------------------------------------------------------------
# Golden cases vs reference fixture
# ---------------------------------------------------------------------------


class TestGoldenReference:
    @pytest.mark.parametrize("case", REFERENCES["cases"], ids=lambda c: c["id"])
    def test_case_matches_reference(self, case: dict) -> None:
        chart = cast_ziwei_chart(_birth_from_case(case))
        verify_against_reference(
            case,
            gender=Gender(case["birth"]["gender"]),
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=case["birth"]["year"],
        )
        # Current flags
        age = case["expected"]["reference_age"]
        tl = build_daxian_timeline(
            gender=Gender(case["birth"]["gender"]),
            year_stem_index=chart.bazi.pillars.year.ganzhi.stem_index,
            ming_gong_position=chart.palaces.ming_gong_position,
            bureau=chart.bureau,
            birth_year=case["birth"]["year"],
            decade_count=len(case["expected"]["decades"]),
            reference_age=age,
        )
        flagged = flag_current_periods(
            tl, natal_layout=chart.palaces, reference=_ref_dt(case)
        )
        cur = flagged["current"]
        assert cur["daxian"]["label"] == case["expected"]["current_daxian_label"]
        assert cur["liunian"]["label"] == case["expected"]["current_liunian_label"]
        assert cur["liuyue"]["label"] == case["expected"]["current_liuyue_label"]
        assert cur["liuri"]["label"] == case["expected"]["current_liuri_label"]
        sihua = cur["daxian"]["sihua"]["transforms"]
        by_kind = {t["kind"]: t["star_name_zh"] for t in sihua}
        assert by_kind == case["expected"]["current_daxian_sihua"]
