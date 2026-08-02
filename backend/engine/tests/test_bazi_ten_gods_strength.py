"""Unit tests for 八字 十神 + 五行力量 + 日主強弱 (NS-10).

Acceptance coverage
-------------------
1. 十神 computed for all stems relative to 日主
2. 五行 ratio scores for visualization
3. 日主強弱 classification with documented rules
4. Unit tests for representative strong/weak day masters
"""

from __future__ import annotations

from datetime import datetime

import pytest

from engine.bazi.chart import (
    BirthInput,
    CalendarKind,
    Gender,
    cast_bazi_chart,
    serialize_bazi_chart,
    write_bazi_chart_schema,
)
from engine.bazi.strength import (
    ALGORITHM_SOURCE as STRENGTH_ALGORITHM,
    BRANCH_HIDDEN_STEMS,
    analyze_element_strength,
    classify_day_master_strength,
    hidden_stems_for_branch,
    score_day_master_strength,
    score_five_elements,
    season_phase_for_element,
)
from engine.bazi.ten_gods import (
    ALGORITHM_SOURCE as TEN_GODS_ALGORITHM,
    TEN_GODS_ZH,
    analyze_ten_gods,
    ten_god_for_stem,
    ten_gods_for_all_stems,
)
from engine.calendar.stem_branch import (
    BRANCHES_ZH,
    STEMS_ZH,
    FourPillars,
    GanZhi,
    Nayin,
    Pillar,
    PillarKind,
    compute_four_pillars,
)


def _pillar(kind: PillarKind, stem: str, branch: str) -> Pillar:
    gz = GanZhi(STEMS_ZH.index(stem), BRANCHES_ZH.index(branch))
    return Pillar(
        kind=kind,
        ganzhi=gz,
        nayin=Nayin(name_zh="測試", element_zh=gz.stem_element, sexagenary_index=0),
    )


def _pillars(year: str, month: str, day: str, hour: str) -> FourPillars:
    """Build synthetic 四柱 from ``干支`` labels (e.g. ``甲子``)."""
    y, m, d, h = year, month, day, hour
    return FourPillars(
        year=_pillar(PillarKind.YEAR, y[0], y[1]),
        month=_pillar(PillarKind.MONTH, m[0], m[1]),
        day=_pillar(PillarKind.DAY, d[0], d[1]),
        hour=_pillar(PillarKind.HOUR, h[0], h[1]),
        datetime_beijing=datetime(2000, 1, 1, 12, 0, 0),
        zi_policy="unified",
    )


class TestTenGodsAllStems:
    """AC: 十神 computed for all stems relative to 日主."""

    def test_all_ten_gods_appear_for_jia_day_master(self) -> None:
        mapping = ten_gods_for_all_stems("甲")
        assert set(mapping) == set(STEMS_ZH)
        names = {label.name_zh for label in mapping.values()}
        assert names == set(TEN_GODS_ZH)

    def test_day_master_vs_self_is_bi_jian(self) -> None:
        for stem in STEMS_ZH:
            assert ten_god_for_stem(stem, stem).name_zh == "比肩"

    def test_jia_relationships_classic_table(self) -> None:
        """Classic 甲日主 十神 table (Traditional Chinese)."""
        expected = {
            "甲": "比肩",
            "乙": "劫財",
            "丙": "食神",
            "丁": "傷官",
            "戊": "偏財",
            "己": "正財",
            "庚": "七殺",
            "辛": "正官",
            "壬": "偏印",
            "癸": "正印",
        }
        for stem, name in expected.items():
            assert ten_god_for_stem("甲", stem).name_zh == name

    def test_bing_fire_day_master_table(self) -> None:
        expected = {
            "丙": "比肩",
            "丁": "劫財",
            "戊": "食神",
            "己": "傷官",
            "庚": "偏財",
            "辛": "正財",
            "壬": "七殺",
            "癸": "正官",
            "甲": "偏印",
            "乙": "正印",
        }
        for stem, name in expected.items():
            assert ten_god_for_stem("丙", stem).name_zh == name

    def test_yi_day_master_polarity_flips_peers(self) -> None:
        # 乙 (yin wood): 甲 = opposite polarity same element → 劫財
        assert ten_god_for_stem("乙", "甲").name_zh == "劫財"
        assert ten_god_for_stem("乙", "乙").name_zh == "比肩"

    def test_analyze_labels_pillar_stems(self) -> None:
        pillars = _pillars("壬申", "丁未", "乙未", "癸未")
        analysis = analyze_ten_gods(pillars)
        assert analysis.day_master == "乙"
        assert analysis.pillars["day"].name_zh == "比肩"
        # 壬 vs 乙: 壬 produces 甲/乙木 with opposite polarity → 正印
        assert analysis.pillars["year"].name_zh == "正印"
        assert set(analysis.by_stem) == set(STEMS_ZH)

    def test_algorithm_documented(self) -> None:
        assert "十神" in TEN_GODS_ALGORITHM
        assert "日主" in TEN_GODS_ALGORITHM


class TestFiveElementRatios:
    """AC: 五行 ratio scores for visualization."""

    def test_ratios_sum_to_one(self) -> None:
        pillars = _pillars("壬申", "丁未", "乙未", "癸未")
        scores = score_five_elements(pillars)
        assert pytest.approx(sum(scores.ratios.values()), abs=1e-9) == 1.0
        assert scores.total_raw > 0
        assert set(scores.ratios) == {"木", "火", "土", "金", "水"}

    def test_hidden_stems_table_complete(self) -> None:
        assert set(BRANCH_HIDDEN_STEMS) == set(BRANCHES_ZH)
        for branch, stems in BRANCH_HIDDEN_STEMS.items():
            pairs = hidden_stems_for_branch(branch)
            assert len(pairs) == len(stems)
            assert pytest.approx(sum(w for _, w in pairs), abs=1e-9) == 1.0

    def test_fire_heavy_chart_has_high_fire_ratio(self) -> None:
        # Summer fire stack: 丙午 day, 丁巳 month, 甲午 hour
        pillars = _pillars("甲子", "丁巳", "丙午", "甲午")
        scores = score_five_elements(pillars)
        assert scores.ratios["火"] == max(scores.ratios.values())
        assert scores.ratios["火"] > 0.25

    def test_water_heavy_chart_has_high_water_ratio(self) -> None:
        pillars = _pillars("壬子", "癸亥", "壬子", "癸亥")
        scores = score_five_elements(pillars)
        assert scores.ratios["水"] == max(scores.ratios.values())
        assert scores.ratios["水"] > 0.35

    def test_serialize_english_keys_for_visualization(self) -> None:
        pillars = _pillars("甲寅", "丙寅", "戊辰", "庚申")
        payload = analyze_element_strength(pillars).to_dict()
        ratios = payload["five_elements"]["ratios"]
        assert set(ratios) == {"wood", "fire", "earth", "metal", "water"}
        assert pytest.approx(sum(ratios.values()), abs=1e-9) == 1.0


class TestDayMasterStrengthRules:
    """AC: 日主強弱 classification with documented rules."""

    def test_season_phases_documented(self) -> None:
        assert season_phase_for_element("午", "火") == "旺"
        assert season_phase_for_element("午", "木") == "休"
        assert season_phase_for_element("子", "水") == "旺"
        assert season_phase_for_element("子", "火") == "死"
        assert season_phase_for_element("辰", "土") == "旺"

    def test_classify_thresholds(self) -> None:
        assert classify_day_master_strength(4.5) == "身強"
        assert classify_day_master_strength(2.0) == "偏強"
        assert classify_day_master_strength(0.0) == "中和"
        assert classify_day_master_strength(-1.9) == "偏弱"
        assert classify_day_master_strength(-2.0) == "身弱"
        assert classify_day_master_strength(-2.5) == "身弱"

    def test_rules_string_present(self) -> None:
        pillars = _pillars("甲子", "丙寅", "甲子", "甲子")
        result = score_day_master_strength(pillars)
        assert "得令" in result.rules_zh
        assert "得地" in result.rules_zh
        assert "得勢" in result.rules_zh
        assert "身強" in result.rules_zh
        assert "身弱" in STRENGTH_ALGORITHM or "得令" in STRENGTH_ALGORITHM


class TestStrongAndWeakDayMasters:
    """AC: Unit tests for representative strong/weak day masters."""

    def test_strong_jia_wood_in_spring_with_roots(self) -> None:
        # 甲木 得令於寅月, rooted in 寅/卯, peer stems — classic 身強
        pillars = _pillars("甲寅", "丙寅", "甲寅", "乙卯")
        result = score_day_master_strength(pillars)
        assert result.season_phase_zh == "旺"
        assert result.de_ling == 3.0
        assert result.total >= 4.5
        assert result.label_zh == "身強"
        assert result.label_key == "strong"

    def test_weak_bing_fire_in_winter_without_support(self) -> None:
        # 丙火 死於子月, no fire roots, water stems drain — 身弱
        pillars = _pillars("壬子", "庚子", "丙子", "壬子")
        result = score_day_master_strength(pillars)
        assert result.season_phase_zh == "死"
        assert result.de_ling == -2.0
        assert result.de_di == 0.0
        assert result.de_shi == 0.0
        assert result.total <= -2.0
        assert result.label_zh == "身弱"
        assert result.label_key == "weak"

    def test_somewhat_strong_vs_balanced_boundary(self) -> None:
        strongish = _pillars("甲子", "乙卯", "甲辰", "戊辰")
        # 甲 in 卯 month = 旺; some roots via 辰/子 less fire peer pressure
        s = score_day_master_strength(strongish)
        assert s.label_zh in {"身強", "偏強", "中和"}

        winter_metal = _pillars("庚申", "戊子", "庚申", "乙酉")
        # 庚金 in 子月 = 相 (+1.5), roots in 申/酉 → should not be 身弱
        w = score_day_master_strength(winter_metal)
        assert w.label_zh != "身弱"

    def test_alex_engine_chart_strength_is_deterministic(self) -> None:
        """Alex HK birth via engine pillars (日主 乙未 — not mock 丙午)."""
        birth = BirthInput(
            calendar=CalendarKind.SOLAR,
            year=1992,
            month=7,
            day=18,
            hour=14,
            minute=5,
            gender=Gender.MALE,
            latitude=22.3193,
            longitude=114.1694,
            timezone_name="Asia/Hong_Kong",
        )
        chart = cast_bazi_chart(birth)
        assert chart.day_master == "乙"
        analysis = analyze_element_strength(chart.pillars)
        # Summer 未 month: 木 is 囚 (−1); expect not 身強
        assert analysis.day_master_strength.season_phase_zh == "囚"
        assert analysis.day_master_strength.label_zh in {
            "中和",
            "偏弱",
            "身弱",
            "偏強",
        }
        payload = serialize_bazi_chart(chart)
        assert "ten_gods" in payload
        assert "element_strength" in payload
        assert payload["ten_gods"]["pillars"]["day"]["name_zh"] == "比肩"
        ratios = payload["element_strength"]["five_elements"]["ratios"]
        assert pytest.approx(sum(ratios.values()), abs=1e-9) == 1.0


class TestChartIntegration:
    def test_serialized_chart_includes_ns10_blocks(self) -> None:
        pillars = compute_four_pillars(datetime(1990, 5, 4, 10, 30))
        birth = BirthInput(
            calendar=CalendarKind.SOLAR,
            year=1990,
            month=5,
            day=4,
            hour=10,
            minute=30,
            gender=Gender.FEMALE,
            latitude=25.033,
            longitude=121.5654,
            timezone_name="Asia/Taipei",
        )
        chart = cast_bazi_chart(birth)
        data = serialize_bazi_chart(chart)
        assert set(data["ten_gods"]["by_stem"]) == set(STEMS_ZH)
        assert data["element_strength"]["day_master_strength"]["rules_zh"]
        # Keep schema file in sync for SwiftUI consumers.
        write_bazi_chart_schema()
        # Synthetic pillars still analyze independently of birth casting.
        assert analyze_ten_gods(pillars).day_master == pillars.day.ganzhi.stem
