"""Unit tests for 紫微 五行局判定 (NS-14).

Acceptance coverage
-------------------
1. Bureau: 水二局 / 木三局 / 金四局 / 土五局 / 火六局
2. Derived from Life Palace stem-branch rules
3. Unit tests for each bureau type
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from engine.calendar.stem_branch import BRANCHES_ZH, STEMS_ZH, nayin_for
from engine.ziwei.bureau import (
    ALGORITHM_SOURCE,
    BUREAU_NAME_ZH,
    ELEMENT_TO_BUREAU_NUMBER,
    WuXingJu,
    ZiWeiBureauError,
    bureau_catalog,
    bureau_number_for_element,
    determine_bureau,
    life_palace_ganzhi,
    life_palace_stem_index,
    serialize_bureau,
    yin_palace_stem_index,
)
from engine.ziwei.palaces import locate_life_palace

_DATA = Path(__file__).resolve().parents[1] / "data" / "ziwei_bureau_reference.json"


def _load_reference() -> dict:
    return json.loads(_DATA.read_text(encoding="utf-8"))


# ---------------------------------------------------------------------------
# Catalog / mapping
# ---------------------------------------------------------------------------


class TestBureauCatalog:
    """AC: Bureau labels are the five classical 局."""

    def test_five_bureau_names(self) -> None:
        assert BUREAU_NAME_ZH == {
            2: "水二局",
            3: "木三局",
            4: "金四局",
            5: "土五局",
            6: "火六局",
        }

    def test_element_to_number_mapping(self) -> None:
        assert ELEMENT_TO_BUREAU_NUMBER == {
            "水": 2,
            "木": 3,
            "金": 4,
            "土": 5,
            "火": 6,
        }

    def test_catalog_order(self) -> None:
        catalog = bureau_catalog()
        assert [row["number"] for row in catalog] == [2, 3, 4, 5, 6]
        assert [row["name_zh"] for row in catalog] == [
            "水二局",
            "木三局",
            "金四局",
            "土五局",
            "火六局",
        ]

    def test_algorithm_source_mentions_nayin(self) -> None:
        assert "納音" in ALGORITHM_SOURCE
        assert "五虎遁" in ALGORITHM_SOURCE


# ---------------------------------------------------------------------------
# Life Palace stem-branch (五虎遁)
# ---------------------------------------------------------------------------


class TestLifePalaceStemBranch:
    """AC: Derived from Life Palace stem-branch rules."""

    def test_wuhu_yin_anchors(self) -> None:
        assert yin_palace_stem_index("甲") == STEMS_ZH.index("丙")
        assert yin_palace_stem_index("己") == STEMS_ZH.index("丙")
        assert yin_palace_stem_index("乙") == STEMS_ZH.index("戊")
        assert yin_palace_stem_index("庚") == STEMS_ZH.index("戊")
        assert yin_palace_stem_index("丙") == STEMS_ZH.index("庚")
        assert yin_palace_stem_index("辛") == STEMS_ZH.index("庚")
        assert yin_palace_stem_index("丁") == STEMS_ZH.index("壬")
        assert yin_palace_stem_index("壬") == STEMS_ZH.index("壬")
        assert yin_palace_stem_index("戊") == STEMS_ZH.index("甲")
        assert yin_palace_stem_index("癸") == STEMS_ZH.index("甲")

    def test_life_palace_ganzhi_jia_year_yin_is_bingyin(self) -> None:
        gz = life_palace_ganzhi("甲", "寅")
        assert gz.label == "丙寅"

    def test_life_palace_ganzhi_wu_year_si_is_dingsi(self) -> None:
        # Jordan path: 戊年命在巳 → 丁巳
        gz = life_palace_ganzhi("戊", "巳")
        assert gz.label == "丁巳"
        assert nayin_for(gz).name_zh == "沙中土"

    def test_stem_index_accepts_int_or_char(self) -> None:
        assert life_palace_stem_index(0, 2) == life_palace_stem_index("甲", "寅")
        assert life_palace_stem_index(4, 5) == life_palace_stem_index("戊", "巳")

    def test_invalid_year_stem_raises(self) -> None:
        with pytest.raises(ZiWeiBureauError):
            life_palace_ganzhi("乾", "子")
        with pytest.raises(ZiWeiBureauError):
            life_palace_ganzhi(10, 0)

    def test_invalid_ming_branch_raises(self) -> None:
        with pytest.raises(ZiWeiBureauError):
            life_palace_ganzhi("甲", "乾")
        with pytest.raises(ZiWeiBureauError):
            life_palace_ganzhi("甲", 12)


# ---------------------------------------------------------------------------
# Each bureau type
# ---------------------------------------------------------------------------


class TestEachBureauType:
    """AC: Unit tests for each bureau type."""

    @pytest.mark.parametrize(
        ("year_stem", "ming_branch", "expected_name", "expected_number"),
        [
            ("甲", "子", "水二局", 2),
            ("甲", "辰", "木三局", 3),
            ("癸", "子", "金四局", 4),
            ("戊", "巳", "土五局", 5),
            ("甲", "寅", "火六局", 6),
        ],
    )
    def test_bureau_type(
        self,
        year_stem: str,
        ming_branch: str,
        expected_name: str,
        expected_number: int,
    ) -> None:
        bureau = determine_bureau(year_stem, ming_branch)
        assert isinstance(bureau, WuXingJu)
        assert bureau.name_zh == expected_name
        assert bureau.number == expected_number
        assert bureau.element_zh == expected_name[0]
        assert bureau_number_for_element(bureau.element_zh) == expected_number

    def test_all_five_numbers_reachable(self) -> None:
        numbers = {
            determine_bureau("甲", "子").number,
            determine_bureau("甲", "辰").number,
            determine_bureau("癸", "子").number,
            determine_bureau("戊", "巳").number,
            determine_bureau("甲", "寅").number,
        }
        assert numbers == {2, 3, 4, 5, 6}


# ---------------------------------------------------------------------------
# Reference goldens + NS-13 composition
# ---------------------------------------------------------------------------


class TestReferenceGoldens:
    """Golden cases from ziwei_bureau_reference.json."""

    def test_reference_cases(self) -> None:
        data = _load_reference()
        assert data["cases"], "reference fixture must not be empty"
        for case in data["cases"]:
            bureau = determine_bureau(
                case["year_stem"],
                case["ming_gong_position"],
            )
            assert bureau.life_palace_ganzhi.label == case["life_palace_ganzhi"], case[
                "id"
            ]
            assert bureau.nayin.name_zh == case["nayin_name"], case["id"]
            assert bureau.element_zh == case["element_zh"], case["id"]
            assert bureau.name_zh == case["bureau_name"], case["id"]
            assert bureau.number == case["bureau_number"], case["id"]
            assert bureau.ming_gong_branch == case["ming_gong_branch"], case["id"]
            assert bureau.year_stem_index == case["year_stem_index"], case["id"]

    def test_primary_cases_cover_each_bureau(self) -> None:
        data = _load_reference()
        primary = {
            c["bureau_number"]
            for c in data["cases"]
            if c["id"]
            in {
                "water_2_bingzi",
                "wood_3_wuchen",
                "metal_4_jiazi",
                "earth_5_dingsi_jordan",
                "fire_6_bingyin",
            }
        }
        assert primary == {2, 3, 4, 5, 6}


class TestComposeWithPalaces:
    """五行局 consumes NS-13 命宮 position."""

    def test_jordan_september_si_hour_earth_bureau(self) -> None:
        # 農曆九月巳時 → 命宮巳 (NS-13); 戊年 → 丁巳·沙中土 → 土五局
        ming = locate_life_palace(9, hour_branch="巳")
        assert ming == BRANCHES_ZH.index("巳")
        bureau = determine_bureau("戊", ming)
        assert bureau.name_zh == "土五局"
        assert bureau.number == 5
        assert bureau.life_palace_ganzhi.label == "丁巳"

    def test_may_wu_hour_with_jia_year(self) -> None:
        # Textbook 五月午 → 命宮子; 甲年 → 丙子·澗下水 → 水二局
        ming = locate_life_palace(5, hour_branch="午")
        assert ming == BRANCHES_ZH.index("子")
        bureau = determine_bureau("甲", ming)
        assert bureau.name_zh == "水二局"


# ---------------------------------------------------------------------------
# Serializer
# ---------------------------------------------------------------------------


class TestSerializeBureau:
    def test_jordan_matrix_shape(self) -> None:
        bureau = determine_bureau("甲", "辰")
        payload = serialize_bureau(bureau)
        assert payload["name"] == "木三局"
        assert payload["number"] == 3
        assert payload["element_zh"] == "木"
        assert payload["life_palace_ganzhi"]["label"] == "戊辰"
        assert payload["nayin"]["name_zh"] == "大林木"
        assert payload["ming_gong_position"] == 4
        assert "algorithm" in payload

    def test_deterministic(self) -> None:
        a = serialize_bureau(determine_bureau(0, 4))
        b = serialize_bureau(determine_bureau("甲", "辰"))
        assert a == b
