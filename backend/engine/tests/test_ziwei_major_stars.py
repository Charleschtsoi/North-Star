"""Unit tests for 紫微 十四主星 placement (NS-15).

Acceptance coverage
-------------------
1. 紫微 position from 五行局 + lunar day lookup
2. 紫微系 + 天府系 sequences correct
3. Snapshot tests: ≥24 reference full charts
4. Deterministic: same inputs → same chart
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from engine.calendar.stem_branch import BRANCHES_ZH
from engine.ziwei.major_stars import (
    ALGORITHM_SOURCE,
    MAJOR_STARS_ZH,
    TIANFU_SERIES_ZH,
    ZIWEI_SERIES_ZH,
    MajorStarChart,
    ZiWeiMajorStarError,
    locate_tianfu,
    locate_ziwei,
    major_stars_catalog,
    place_major_stars,
    place_tianfu_series,
    place_ziwei_series,
    serialize_major_stars,
    stars_by_branch,
)

_DATA = Path(__file__).resolve().parents[1] / "data" / "ziwei_major_stars_reference.json"


def _load_reference() -> dict:
    return json.loads(_DATA.read_text(encoding="utf-8"))


# ---------------------------------------------------------------------------
# Catalog / constants
# ---------------------------------------------------------------------------


class TestMajorStarCatalog:
    """Fourteen majors split into 紫微系 + 天府系."""

    def test_fourteen_names(self) -> None:
        assert len(MAJOR_STARS_ZH) == 14
        assert set(MAJOR_STARS_ZH) == set(ZIWEI_SERIES_ZH) | set(TIANFU_SERIES_ZH)

    def test_series_sizes(self) -> None:
        assert len(ZIWEI_SERIES_ZH) == 6
        assert len(TIANFU_SERIES_ZH) == 8

    def test_catalog_order(self) -> None:
        catalog = major_stars_catalog()
        assert [row["name_zh"] for row in catalog] == list(MAJOR_STARS_ZH)
        assert catalog[0]["series"] == "ziwei"
        assert catalog[6]["series"] == "tianfu"

    def test_algorithm_source(self) -> None:
        assert "安紫微" in ALGORITHM_SOURCE
        assert "天府" in ALGORITHM_SOURCE


# ---------------------------------------------------------------------------
# AC1: 紫微 from 五行局 + lunar day
# ---------------------------------------------------------------------------


class TestLocateZiWei:
    """AC: 紫微 position from 五行局 + lunar day lookup."""

    def test_day1_mnemonic_anchors(self) -> None:
        # 六五四三二 → 酉午亥辰丑
        assert BRANCHES_ZH[locate_ziwei(6, 1)] == "酉"
        assert BRANCHES_ZH[locate_ziwei(5, 1)] == "午"
        assert BRANCHES_ZH[locate_ziwei(4, 1)] == "亥"
        assert BRANCHES_ZH[locate_ziwei(3, 1)] == "辰"
        assert BRANCHES_ZH[locate_ziwei(2, 1)] == "丑"

    def test_classical_examples(self) -> None:
        # 安星訣 examples
        assert BRANCHES_ZH[locate_ziwei(3, 27)] == "戌"  # 木三局 27日
        assert BRANCHES_ZH[locate_ziwei(6, 13)] == "亥"  # 火六局 13日
        assert BRANCHES_ZH[locate_ziwei(5, 6)] == "未"  # 土五局 6日

    def test_full_lookup_table(self) -> None:
        ref = _load_reference()
        for row in ref["ziwei_lookup"]:
            ju = row["bureau_number"]
            for day_s, expected in row["days"].items():
                day = int(day_s)
                got = locate_ziwei(ju, day)
                assert got == expected["branch_index"], (
                    f"bureau={ju} day={day}: {BRANCHES_ZH[got]} != {expected['branch']}"
                )
                assert BRANCHES_ZH[got] == expected["branch"]

    def test_invalid_bureau(self) -> None:
        with pytest.raises(ZiWeiMajorStarError):
            locate_ziwei(1, 10)
        with pytest.raises(ZiWeiMajorStarError):
            locate_ziwei(7, 10)

    def test_invalid_lunar_day(self) -> None:
        with pytest.raises(ZiWeiMajorStarError):
            locate_ziwei(3, 0)
        with pytest.raises(ZiWeiMajorStarError):
            locate_ziwei(3, 31)


# ---------------------------------------------------------------------------
# AC2: 紫微系 + 天府系 sequences
# ---------------------------------------------------------------------------


class TestSeriesSequences:
    """AC: 紫微系 + 天府系 sequences correct."""

    def test_tianfu_mirror_pairs(self) -> None:
        # 紫府同宮在寅申；其餘斜對
        pairs = {
            "寅": "寅",
            "卯": "丑",
            "辰": "子",
            "巳": "亥",
            "午": "戌",
            "未": "酉",
            "申": "申",
            "酉": "未",
            "戌": "午",
            "亥": "巳",
            "子": "辰",
            "丑": "卯",
        }
        for ziwei_b, tianfu_b in pairs.items():
            z = BRANCHES_ZH.index(ziwei_b)
            assert BRANCHES_ZH[locate_tianfu(z)] == tianfu_b

    def test_ziwei_series_offsets_from_si(self) -> None:
        # Textbook: 土五局 day20 → 紫微在巳
        z = BRANCHES_ZH.index("巳")
        series = place_ziwei_series(z)
        assert series["紫微"].branch == "巳"
        assert series["天機"].branch == "辰"
        assert series["太陽"].branch == "寅"
        assert series["武曲"].branch == "丑"
        assert series["天同"].branch == "子"
        assert series["廉貞"].branch == "酉"  # −8, not −7

    def test_tianfu_series_offsets_from_hai(self) -> None:
        t = BRANCHES_ZH.index("亥")
        series = place_tianfu_series(t)
        assert series["天府"].branch == "亥"
        assert series["太陰"].branch == "子"
        assert series["貪狼"].branch == "丑"
        assert series["巨門"].branch == "寅"
        assert series["天相"].branch == "卯"
        assert series["天梁"].branch == "辰"
        assert series["七殺"].branch == "巳"
        assert series["破軍"].branch == "酉"

    def test_place_major_stars_combines_series(self) -> None:
        chart = place_major_stars(5, 20)
        assert isinstance(chart, MajorStarChart)
        assert chart.zi_wei_branch == "巳"
        assert chart.tian_fu_branch == "亥"
        assert set(chart.stars) == set(MAJOR_STARS_ZH)
        assert chart.stars["廉貞"].series == "ziwei"
        assert chart.stars["破軍"].series == "tianfu"
        # 紫微 + 破軍同宮丑? For 巳 anchor 破軍 shares 酉 with 廉貞
        assert chart.stars["廉貞"].branch_index == chart.stars["破軍"].branch_index
        assert chart.stars["紫微"].branch_index == chart.stars["七殺"].branch_index


# ---------------------------------------------------------------------------
# AC3: ≥24 reference full-chart snapshots
# ---------------------------------------------------------------------------


class TestSnapshotCharts:
    """AC: Snapshot tests ≥24 reference full charts."""

    def test_reference_has_at_least_24_cases(self) -> None:
        ref = _load_reference()
        assert len(ref["cases"]) >= 24

    def test_all_snapshot_cases(self) -> None:
        ref = _load_reference()
        for case in ref["cases"]:
            chart = place_major_stars(case["bureau_number"], case["lunar_day"])
            assert chart.zi_wei_position == case["zi_wei_position"]
            assert chart.zi_wei_branch == case["zi_wei_branch"]
            assert chart.tian_fu_position == case["tian_fu_position"]
            assert chart.tian_fu_branch == case["tian_fu_branch"]
            for name, expected in case["stars"].items():
                got = chart.stars[name]
                assert got.branch_index == expected["branch_index"], case["id"]
                assert got.branch == expected["branch"], case["id"]
                assert got.series == expected["series"], case["id"]
                assert got.star_id == expected["id"], case["id"]

    def test_snapshots_cover_all_twelve_ziwei_anchors(self) -> None:
        ref = _load_reference()
        anchors = {c["zi_wei_position"] for c in ref["cases"]}
        assert anchors == set(range(12))


# ---------------------------------------------------------------------------
# AC4: Determinism + serialization
# ---------------------------------------------------------------------------


class TestDeterminismAndSerialize:
    """AC: Deterministic — same inputs → same chart."""

    def test_idempotent_placement(self) -> None:
        a = place_major_stars(3, 15)
        b = place_major_stars(3, 15)
        assert a == b
        assert serialize_major_stars(a) == serialize_major_stars(b)

    def test_all_bureau_day_grid_stable(self) -> None:
        first = {
            (ju, day): place_major_stars(ju, day).zi_wei_position
            for ju in (2, 3, 4, 5, 6)
            for day in range(1, 31)
        }
        second = {
            (ju, day): place_major_stars(ju, day).zi_wei_position
            for ju in (2, 3, 4, 5, 6)
            for day in range(1, 31)
        }
        assert first == second

    def test_serialize_shape(self) -> None:
        payload = serialize_major_stars(place_major_stars(2, 1))
        assert payload["zi_wei_position"] == 1
        assert payload["zi_wei_branch"] == "丑"
        assert len(payload["major_stars"]) == 14
        assert payload["major_stars"][0]["name_zh"] == "紫微"
        assert payload["major_stars"][0]["class"] == "major"
        assert set(payload["by_branch"]) == {str(i) for i in range(12)}

    def test_stars_by_branch_partition(self) -> None:
        chart = place_major_stars(4, 10)
        grouped = stars_by_branch(chart)
        flat = [name for names in grouped.values() for name in names]
        assert sorted(flat) == sorted(MAJOR_STARS_ZH)
        assert len(grouped) == 12
