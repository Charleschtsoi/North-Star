"""Unit tests for 24 節氣 boundary detection (NS-06).

Acceptance coverage
-------------------
1. All 24 節氣 computed with minute precision for 1900–2100
2. Month pillar uses 節 (not 中氣) boundary
3. Golden tests vs known reference times (北京時間)
4. Algorithm source documented as 壽星萬年曆 / sxtwl
"""

from __future__ import annotations

from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

import pytest
import sxtwl

from engine.calendar.solar_terms import (
    ALGORITHM_SOURCE,
    BEIJING_TZ,
    JIE_INDEXES,
    SOLAR_TERM_NAMES_ZH,
    YEAR_MAX,
    YEAR_MIN,
    SolarTermError,
    SolarTermKind,
    all_solar_terms,
    is_jie_index,
    jie_boundaries_for_year,
    month_pillar_jie,
    solar_terms_for_year,
)

# ---------------------------------------------------------------------------
# Golden references (北京時間, minute precision) — cross-check vs sxtwl JD
# and publicly published 立春 / 二分二至 times.
# ---------------------------------------------------------------------------

# (year, term_index, name, Y, M, D, h, minute)
GOLDEN_TERMS: list[tuple[int, int, str, int, int, int, int, int]] = [
    (2024, 3, "立春", 2024, 2, 4, 16, 26),
    (2024, 6, "春分", 2024, 3, 20, 11, 6),
    (2024, 12, "夏至", 2024, 6, 21, 4, 50),
    (2024, 18, "秋分", 2024, 9, 22, 20, 43),
    (2024, 0, "冬至", 2024, 12, 21, 17, 20),
    (2000, 3, "立春", 2000, 2, 4, 20, 40),
    (2000, 6, "春分", 2000, 3, 20, 15, 35),
    (1984, 3, "立春", 1984, 2, 4, 23, 18),
    (1900, 3, "立春", 1900, 2, 4, 13, 51),
    (2100, 3, "立春", 2100, 2, 4, 2, 59),
    (2020, 3, "立春", 2020, 2, 4, 17, 3),
    (2010, 6, "春分", 2010, 3, 21, 1, 32),
]


def _beijing(y: int, m: int, d: int, h: int = 0, mi: int = 0) -> datetime:
    return datetime(y, m, d, h, mi, tzinfo=BEIJING_TZ)


class TestAlgorithmDocumentation:
    """AC: Document algorithm source (壽星萬年曆 or equivalent)."""

    def test_algorithm_source_mentions_shou_xing(self) -> None:
        assert "壽星" in ALGORITHM_SOURCE
        assert "sxtwl" in ALGORITHM_SOURCE.lower()

    def test_module_docstring_cites_shou_xing(self) -> None:
        import engine.calendar.solar_terms as mod

        assert "壽星天文曆" in (mod.__doc__ or "")


class TestSolarTermCatalog:
    """AC: All 24 節氣 with minute precision for 1900–2100."""

    def test_twenty_four_traditional_names(self) -> None:
        assert len(SOLAR_TERM_NAMES_ZH) == 24
        assert SOLAR_TERM_NAMES_ZH[3] == "立春"
        assert SOLAR_TERM_NAMES_ZH[0] == "冬至"
        # Traditional Chinese forms (not simplified 惊蛰/谷雨).
        assert SOLAR_TERM_NAMES_ZH[5] == "驚蟄"
        assert SOLAR_TERM_NAMES_ZH[8] == "穀雨"

    def test_twelve_jie_indexes(self) -> None:
        assert len(JIE_INDEXES) == 12
        assert all(is_jie_index(i) for i in JIE_INDEXES)
        assert not any(is_jie_index(i) for i in range(0, 24, 2))

    def test_solar_year_has_exactly_24_terms(self) -> None:
        terms = solar_terms_for_year(2024)
        assert len(terms) == 24
        assert terms[0].name_zh == "立春"
        assert {t.index for t in terms} == set(range(24))

    def test_each_year_1900_2100_has_24_minute_precise_terms(self) -> None:
        """Sparse + endpoints: every 10th year plus edges across the window."""
        years = [YEAR_MIN, YEAR_MAX, *range(1910, 2100, 10)]
        for year in years:
            terms = solar_terms_for_year(year)
            assert len(terms) == 24
            for term in terms:
                assert term.at.tzinfo == BEIJING_TZ
                assert term.at.second == 0
                assert term.at.microsecond == 0
                assert term.name_zh == SOLAR_TERM_NAMES_ZH[term.index]

    def test_all_solar_terms_bulk_count(self) -> None:
        # 2 solar years → 48 terms
        terms = all_solar_terms(2023, 2024)
        assert len(terms) == 48

    def test_rejects_year_out_of_range(self) -> None:
        with pytest.raises(SolarTermError):
            solar_terms_for_year(1899)
        with pytest.raises(SolarTermError):
            solar_terms_for_year(2101)


class TestGoldenReferenceTimes:
    """AC: Golden tests vs known reference times."""

    @pytest.mark.parametrize(
        ("year", "index", "name", "y", "m", "d", "h", "mi"),
        GOLDEN_TERMS,
    )
    def test_golden_term_minute(
        self,
        year: int,
        index: int,
        name: str,
        y: int,
        m: int,
        d: int,
        h: int,
        mi: int,
    ) -> None:
        terms = {t.index: t for t in solar_terms_for_year(year)}
        term = terms[index]
        assert term.name_zh == name
        assert term.at == _beijing(y, m, d, h, mi)

    def test_golden_matches_raw_sxtwl_jd_to_minute(self) -> None:
        """Cross-check public API against underlying 壽星 JD conversion."""
        raw = sxtwl.getJieQiByYear(2024)
        lichun = next(info for info in raw if int(info.jqIndex) == 3)
        t = sxtwl.JD2DD(lichun.jd)
        expected = _beijing(int(t.Y), int(t.M), int(t.D), int(t.h), int(t.m))
        got = next(t for t in solar_terms_for_year(2024) if t.index == 3)
        assert got.at == expected


class TestMonthPillarUsesJie:
    """AC: Month pillar uses 節 (not 中氣) boundary."""

    def test_jie_boundaries_exclude_zhongqi(self) -> None:
        jies = jie_boundaries_for_year(2024)
        assert len(jies) == 12
        assert all(j.kind is SolarTermKind.JIE for j in jies)
        assert all(j.name_zh != "雨水" for j in jies)
        assert all(j.name_zh != "春分" for j in jies)
        assert jies[0].name_zh == "立春"

    def test_instant_at_lichun_opens_yin_month(self) -> None:
        lichun = next(t for t in solar_terms_for_year(2024) if t.name_zh == "立春")
        assert month_pillar_jie(lichun.at).name_zh == "立春"

    def test_one_minute_before_lichun_still_prior_jie(self) -> None:
        lichun = next(t for t in solar_terms_for_year(2024) if t.name_zh == "立春")
        before = lichun.at - timedelta(minutes=1)
        opening = month_pillar_jie(before)
        assert opening.name_zh == "小寒"
        assert opening.is_jie

    def test_zhongqi_yushui_does_not_change_month(self) -> None:
        """雨水 is 中氣 — month remains the one opened by 立春."""
        terms = {t.name_zh: t for t in solar_terms_for_year(2024)}
        yushui = terms["雨水"]
        assert yushui.kind is SolarTermKind.ZHONG

        before = yushui.at - timedelta(minutes=1)
        after = yushui.at + timedelta(minutes=1)
        assert month_pillar_jie(before).name_zh == "立春"
        assert month_pillar_jie(after).name_zh == "立春"
        assert month_pillar_jie(yushui.at).name_zh == "立春"

    def test_zhongqi_chunfen_does_not_change_month(self) -> None:
        terms = {t.name_zh: t for t in solar_terms_for_year(2024)}
        chunfen = terms["春分"]
        assert chunfen.kind is SolarTermKind.ZHONG
        assert month_pillar_jie(chunfen.at).name_zh == "驚蟄"
        assert month_pillar_jie(chunfen.at + timedelta(hours=1)).name_zh == "驚蟄"

    def test_naive_datetime_treated_as_beijing(self) -> None:
        # 2024-02-04 16:26 CST 立春
        naive = datetime(2024, 2, 4, 16, 26)
        assert month_pillar_jie(naive).name_zh == "立春"
        assert month_pillar_jie(datetime(2024, 2, 4, 16, 25)).name_zh == "小寒"

    def test_aware_non_beijing_converted(self) -> None:
        # 08:26 UTC == 16:26 CST on 立春 2024
        utc = datetime(2024, 2, 4, 8, 26, tzinfo=ZoneInfo("UTC"))
        assert month_pillar_jie(utc).name_zh == "立春"
