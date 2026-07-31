"""Unit tests for stem-branch layer — 天干地支 + 納音五行 (NS-08).

Acceptance coverage
-------------------
1. Compute year/month/day/hour 干支 from corrected birth datetime
2. 納音五行 lookup available
3. API/serializer returns stems/branches + element colors metadata
4. Shared by 八字 and 紫微 engines (module lives under engine.calendar)
"""

from __future__ import annotations

from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

import pytest
import sxtwl

from engine.calendar.solar_terms import BEIJING_TZ, solar_terms_for_year
from engine.calendar.stem_branch import (
    ALGORITHM_SOURCE,
    BRANCHES_ZH,
    ELEMENT_COLORS,
    NAYIN_ELEMENT_ZH,
    NAYIN_NAMES_ZH,
    STEMS_ZH,
    FourPillars,
    GanZhi,
    PillarKind,
    StemBranchError,
    compute_four_pillars,
    day_ganzhi,
    element_colors_catalog,
    four_pillars,
    ganzhi_from_sexagenary_index,
    hour_branch_index,
    hour_ganzhi,
    month_ganzhi,
    nayin_for,
    nayin_for_sexagenary_index,
    serialize_four_pillars,
    serialize_ganzhi,
    sexagenary_index_for_year,
    solar_year_at,
    year_ganzhi,
)
from engine.calendar.true_solar_time import correct_true_solar_time

# ---------------------------------------------------------------------------
# Golden fixtures
# ---------------------------------------------------------------------------

# Alex — Hong Kong civil 1992-07-18 14:05; year/month stable under TST.
ALEX_CIVIL = datetime(1992, 7, 18, 14, 5, 0)
ALEX_LAT = 22.3193
ALEX_LNG = 114.1694
ALEX_TZ = "Asia/Hong_Kong"


def _beijing(y: int, m: int, d: int, h: int = 0, mi: int = 0) -> datetime:
    return datetime(y, m, d, h, mi, tzinfo=BEIJING_TZ)


def _alex_tst() -> datetime:
    return correct_true_solar_time(
        ALEX_CIVIL,
        latitude=ALEX_LAT,
        longitude=ALEX_LNG,
        timezone_name=ALEX_TZ,
    ).true_solar_datetime


class TestAlgorithmDocumentation:
    def test_algorithm_source_mentions_key_parts(self) -> None:
        assert "立春" in ALGORITHM_SOURCE or "節" in ALGORITHM_SOURCE
        assert "納音" in ALGORITHM_SOURCE
        assert "sxtwl" in ALGORITHM_SOURCE.lower() or "壽星" in ALGORITHM_SOURCE

    def test_module_docstring_shared_engines(self) -> None:
        import engine.calendar.stem_branch as mod

        doc = mod.__doc__ or ""
        assert "天干地支" in doc
        assert "八字" in doc and "紫微" in doc


class TestCatalogs:
    def test_ten_stems_twelve_branches(self) -> None:
        assert len(STEMS_ZH) == 10
        assert STEMS_ZH[0] == "甲" and STEMS_ZH[9] == "癸"
        assert len(BRANCHES_ZH) == 12
        assert BRANCHES_ZH[0] == "子" and BRANCHES_ZH[11] == "亥"

    def test_element_colors_cover_five_elements(self) -> None:
        assert set(ELEMENT_COLORS) == {"木", "火", "土", "金", "水"}
        for meta in ELEMENT_COLORS.values():
            assert meta["hex"].startswith("#")
            assert meta["name_zh"] in ELEMENT_COLORS
            assert meta["key"]


class TestYearPillar:
    """Year 干支 changes at 立春, not 春節 / midnight Jan 1."""

    def test_1984_is_jiazi(self) -> None:
        assert sexagenary_index_for_year(1984) == 0
        assert year_ganzhi(_beijing(1984, 6, 1)).label == "甲子"

    def test_1992_after_lichun_is_renshen(self) -> None:
        gz = year_ganzhi(_beijing(1992, 7, 18, 14, 5))
        assert gz.label == "壬申"
        assert gz.stem_index == 8 and gz.branch_index == 8

    def test_before_lichun_stays_previous_year(self) -> None:
        lichun = next(
            t for t in solar_terms_for_year(1992) if t.name_zh == "立春"
        )
        before = lichun.at - timedelta(minutes=1)
        after = lichun.at
        assert solar_year_at(before) == 1991
        assert solar_year_at(after) == 1992
        assert year_ganzhi(before).label == "辛未"
        assert year_ganzhi(after).label == "壬申"

    def test_lichun_day_morning_vs_evening(self) -> None:
        # 1992 立春 21:48 — morning still 辛未.
        assert year_ganzhi(_beijing(1992, 2, 4, 10, 0)).label == "辛未"
        assert year_ganzhi(_beijing(1992, 2, 4, 22, 0)).label == "壬申"


class TestMonthPillar:
    """Month 干支 from 節 + 五虎遁 (not 中氣)."""

    def test_alex_july_is_dingwei(self) -> None:
        # 小暑 opens 未月; 壬年 → 五虎遁 壬寅起 → 丁未.
        gz = month_ganzhi(_beijing(1992, 7, 18, 14, 5))
        assert gz.label == "丁未"

    def test_matches_sxtwl_on_mid_month_dates(self) -> None:
        for y, m, d in ((1992, 7, 18), (2000, 5, 15), (1984, 3, 10), (2024, 8, 8)):
            dt = _beijing(y, m, d, 12, 0)
            ours = month_ganzhi(dt)
            ref = sxtwl.fromSolar(y, m, d).getMonthGZ()
            assert ours.stem_index == int(ref.tg)
            assert ours.branch_index == int(ref.dz)

    def test_jie_boundary_minute_precision(self) -> None:
        # Find 小暑 1992 and ensure minute before still previous month.
        terms = solar_terms_for_year(1992)
        xiaoshu = next(t for t in terms if t.name_zh == "小暑")
        before = month_ganzhi(xiaoshu.at - timedelta(minutes=1))
        after = month_ganzhi(xiaoshu.at)
        assert before.branch_index != after.branch_index
        assert after.label == "丁未"


class TestDayPillar:
    def test_alex_day_matches_sxtwl(self) -> None:
        dt = _beijing(1992, 7, 18, 14, 5)
        gz = day_ganzhi(dt)
        ref = sxtwl.fromSolar(1992, 7, 18).getDayGZ()
        assert gz.stem_index == int(ref.tg)
        assert gz.branch_index == int(ref.dz)
        assert gz.label == "乙未"

    def test_split_zi_advances_day_at_23(self) -> None:
        late = _beijing(1992, 7, 18, 23, 30)
        unified = day_ganzhi(late, zi_policy="unified")
        split = day_ganzhi(late, zi_policy="split")
        assert unified.label == "乙未"
        # Next civil day 1992-07-19 = 丙申.
        assert split.label == "丙申"

    def test_cross_validate_sample_days(self) -> None:
        samples = [
            (1900, 2, 1),
            (1984, 2, 5),
            (2000, 1, 1),
            (2024, 2, 10),
            (2100, 6, 15),
        ]
        for y, m, d in samples:
            gz = day_ganzhi(_beijing(y, m, d, 8, 0))
            ref = sxtwl.fromSolar(y, m, d).getDayGZ()
            assert (gz.stem_index, gz.branch_index) == (int(ref.tg), int(ref.dz))


class TestHourPillar:
    def test_hour_branch_boundaries(self) -> None:
        assert hour_branch_index(23, 0) == 0  # 子
        assert hour_branch_index(0, 30) == 0
        assert hour_branch_index(1, 0) == 1  # 丑
        assert hour_branch_index(13, 0) == 7  # 未
        assert hour_branch_index(14, 5) == 7
        assert hour_branch_index(15, 0) == 8  # 申
        assert hour_branch_index(22, 59) == 11  # 亥

    def test_alex_civil_hour_is_guiwei(self) -> None:
        # 乙日 → 五鼠遁 丙子起 → 未時 = 癸未.
        gz = hour_ganzhi(_beijing(1992, 7, 18, 14, 5))
        assert gz.label == "癸未"

    def test_wushu_dun_table(self) -> None:
        # 甲日 子時 = 甲子; 乙日 子時 = 丙子.
        jia_zi = hour_ganzhi(_beijing(1992, 7, 17, 0, 30))  # 1992-07-17 = 甲子日? check
        # Use explicit day stem override for clarity.
        assert hour_ganzhi(
            _beijing(2000, 1, 1, 0, 0), day_stem_index=0
        ).label == "甲子"
        assert hour_ganzhi(
            _beijing(2000, 1, 1, 0, 0), day_stem_index=1
        ).label == "丙子"
        assert hour_ganzhi(
            _beijing(2000, 1, 1, 14, 0), day_stem_index=1
        ).label == "癸未"

    def test_matches_sxtwl_get_shi_gz_unified(self) -> None:
        dt = _beijing(1992, 7, 18, 14, 5)
        day = day_ganzhi(dt)
        ours = hour_ganzhi(dt, day_stem_index=day.stem_index, zi_policy="unified")
        ref = sxtwl.getShiGz(day.stem_index, dt.hour, False)
        assert ours.stem_index == int(ref.tg)
        assert ours.branch_index == int(ref.dz)


class TestNayin:
    """AC: 納音五行 lookup available."""

    def test_sixty_entries(self) -> None:
        assert len(NAYIN_NAMES_ZH) == 60
        assert len(NAYIN_ELEMENT_ZH) == 60

    def test_jiazi_is_haizhong_jin(self) -> None:
        n = nayin_for(GanZhi(0, 0))
        assert n.name_zh == "海中金"
        assert n.element_zh == "金"
        assert n.sexagenary_index == 0

    def test_renshen_is_jianfeng_jin(self) -> None:
        # 壬申 = index 8.
        n = nayin_for(GanZhi(8, 8))
        assert n.name_zh == "劍鋒金"
        assert n.element_zh == "金"

    def test_yiwei_sand_gold(self) -> None:
        # 乙未 = index 31 → 沙中金.
        n = nayin_for_sexagenary_index(31)
        assert n.name_zh == "沙中金"
        assert n.element_zh == "金"

    def test_paired_jiazi_share_nayin(self) -> None:
        a = nayin_for(ganzhi_from_sexagenary_index(0))
        b = nayin_for(ganzhi_from_sexagenary_index(1))
        assert a.name_zh == b.name_zh == "海中金"


class TestFourPillarsFromCorrectedDatetime:
    """AC: four pillars from corrected birth datetime."""

    def test_compute_alex_tst_pillars(self) -> None:
        tst = _alex_tst()
        pillars = compute_four_pillars(tst)
        assert pillars.year.label == "壬申"
        assert pillars.month.label == "丁未"
        assert pillars.day.label == "乙未"
        # TST still in 未時 for Alex (13:xx).
        assert pillars.hour.ganzhi.branch_index == 7
        assert pillars.hour.label.endswith("未")

    def test_four_pillars_alias(self) -> None:
        assert four_pillars is compute_four_pillars

    def test_naive_datetime_treated_as_beijing(self) -> None:
        p = compute_four_pillars(datetime(1992, 7, 18, 14, 5, 0))
        assert p.datetime_beijing.tzinfo == BEIJING_TZ
        assert p.year.label == "壬申"

    def test_hk_aware_converts_to_beijing(self) -> None:
        hk = ZoneInfo("Asia/Hong_Kong")
        p = compute_four_pillars(datetime(1992, 7, 18, 14, 5, tzinfo=hk))
        assert p.day.label == "乙未"


class TestSerializer:
    """AC: API/serializer returns stems/branches + element colors metadata."""

    def test_serialize_four_pillars_shape(self) -> None:
        pillars = compute_four_pillars(_beijing(1992, 7, 18, 14, 5))
        payload = serialize_four_pillars(pillars)

        assert payload["version"] == 1
        assert "element_colors" in payload
        assert set(payload["element_colors"]) == {"木", "火", "土", "金", "水"}
        assert payload["labels"]["year"] == "壬申"
        assert payload["labels"]["month"] == "丁未"
        assert payload["labels"]["day"] == "乙未"
        assert payload["labels"]["hour"] == "癸未"

        year = payload["pillars"]["year"]
        assert year["stem"]["zh"] == "壬"
        assert year["branch"]["zh"] == "申"
        assert year["stem"]["element"]["hex"] == ELEMENT_COLORS["水"]["hex"]
        assert year["branch"]["element"]["hex"] == ELEMENT_COLORS["金"]["hex"]
        assert year["nayin"]["name_zh"] == "劍鋒金"
        assert year["nayin"]["element"]["key"] == "metal"

    def test_serialize_ganzhi_includes_colors(self) -> None:
        data = serialize_ganzhi(GanZhi(2, 6))  # 丙午
        assert data["label"] == "丙午"
        assert data["stem"]["element"]["name_en"] == "Fire"
        assert data["branch"]["element"]["name_zh"] == "火"
        assert "nayin" in data

    def test_element_colors_catalog_export(self) -> None:
        catalog = element_colors_catalog()
        assert catalog["火"]["hex"] == "#C41E3A"


class TestSharedModuleContract:
    """AC: Shared by 八字 and 紫微 — importable from engine.calendar package path."""

    def test_import_path_under_calendar(self) -> None:
        from engine.calendar import stem_branch

        assert hasattr(stem_branch, "compute_four_pillars")
        assert hasattr(stem_branch, "nayin_for")
        assert hasattr(stem_branch, "serialize_four_pillars")

    def test_pillars_are_frozen_dataclasses(self) -> None:
        p = compute_four_pillars(_beijing(2000, 6, 1, 12, 0))
        assert isinstance(p, FourPillars)
        assert p.year.kind is PillarKind.YEAR
        with pytest.raises(Exception):
            p.year.ganzhi.stem_index = 0  # type: ignore[misc]


class TestErrors:
    def test_invalid_sexagenary_index(self) -> None:
        with pytest.raises(StemBranchError):
            ganzhi_from_sexagenary_index(60)

    def test_invalid_hour(self) -> None:
        with pytest.raises(StemBranchError):
            hour_branch_index(24)

    def test_year_out_of_range(self) -> None:
        with pytest.raises(StemBranchError):
            compute_four_pillars(_beijing(1899, 6, 1, 12, 0))

    def test_invalid_zi_policy(self) -> None:
        with pytest.raises(StemBranchError):
            day_ganzhi(_beijing(1992, 7, 18, 12, 0), zi_policy="nope")  # type: ignore[arg-type]
