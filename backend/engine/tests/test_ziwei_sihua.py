"""Unit tests for 紫微 四化飛星 (NS-17).

Acceptance coverage
-------------------
1. Birth-year 天干 → 祿權科忌 (中州派 default)
2. Stars tagged in chart JSON
3. School setting stored (三合派/custom = Phase 2)
4. Unit tests for all 10 stems
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from engine.calendar.stem_branch import STEMS_ZH
from engine.ziwei.sihua import (
    ALGORITHM_SOURCE,
    DEFAULT_SCHOOL,
    SIHUA_KINDS,
    SIHUA_KIND_ZH,
    ZHONGZHOU_TABLE_ZH,
    ZiWeiSiHuaError,
    compute_sihua,
    school_catalog,
    serialize_sihua,
    tag_stars_with_sihua,
    zhongzhou_table,
)

_DATA = Path(__file__).resolve().parents[1] / "data" / "ziwei_sihua_reference.json"


def _load_reference() -> dict:
    return json.loads(_DATA.read_text(encoding="utf-8"))


# ---------------------------------------------------------------------------
# AC1 + AC4: Birth-year 天干 → 祿權科忌 for all 10 stems
# ---------------------------------------------------------------------------


class TestZhongzhouAllStems:
    """AC: Birth-year 天干 → 祿權科忌 (中州派 default); all 10 stems."""

    def test_table_has_ten_stems(self) -> None:
        table = zhongzhou_table()
        assert list(table.keys()) == list(STEMS_ZH)
        assert len(ZHONGZHOU_TABLE_ZH) == 10

    def test_product_spec_jia_example(self) -> None:
        # Product Spec §2.2: 甲年 廉貞化祿、破軍化權、武曲化科、太陽化忌
        chart = compute_sihua("甲")
        by_kind = chart.by_kind()
        assert by_kind["lu"].star_name_zh == "廉貞"
        assert by_kind["quan"].star_name_zh == "破軍"
        assert by_kind["ke"].star_name_zh == "武曲"
        assert by_kind["ji"].star_name_zh == "太陽"

    def test_all_stems_match_reference_fixture(self) -> None:
        ref = _load_reference()["zhongzhou_by_stem"]
        for stem in STEMS_ZH:
            chart = compute_sihua(stem)
            expected = ref[stem]
            for kind in SIHUA_KINDS:
                assert chart.by_kind()[kind].star_name_zh == expected[kind], stem
                assert chart.by_kind()[kind].kind_zh == SIHUA_KIND_ZH[kind]

    def test_stem_index_and_character_agree(self) -> None:
        for i, stem in enumerate(STEMS_ZH):
            a = compute_sihua(i)
            b = compute_sihua(stem)
            assert a.transforms == b.transforms
            assert a.year_stem == stem

    def test_each_stem_has_four_distinct_kinds(self) -> None:
        for stem in STEMS_ZH:
            chart = compute_sihua(stem)
            kinds = [t.kind for t in chart.transforms]
            names = [t.star_name_zh for t in chart.transforms]
            assert kinds == list(SIHUA_KINDS)
            assert len(set(names)) == 4

    def test_invalid_stem_raises(self) -> None:
        with pytest.raises(ZiWeiSiHuaError):
            compute_sihua("乾")
        with pytest.raises(ZiWeiSiHuaError):
            compute_sihua(10)
        with pytest.raises(ZiWeiSiHuaError):
            compute_sihua(-1)


# ---------------------------------------------------------------------------
# AC2: Stars tagged in chart JSON
# ---------------------------------------------------------------------------


class TestChartJsonTagging:
    """AC: Stars tagged in chart JSON."""

    def test_serialize_shape_matches_dual_chart_example(self) -> None:
        chart = compute_sihua("壬")
        payload = serialize_sihua(chart)
        assert payload["school"] == "zhongzhou"
        assert payload["school_zh"] == "中州派"
        assert payload["year_stem"] == "壬"
        assert len(payload["transforms"]) == 4
        assert set(payload["by_kind"]) == set(SIHUA_KINDS)
        assert "tian_liang" in payload["by_star"]  # 壬化祿
        assert "NS-17" in ALGORITHM_SOURCE or "四化" in ALGORITHM_SOURCE

    def test_tag_stars_marks_transformed_nodes(self) -> None:
        chart = compute_sihua("甲")
        stars = [
            {"id": "lian_zhen", "name_zh": "廉貞", "class": "major"},
            {"id": "zi_wei", "name_zh": "紫微", "class": "major"},
            {"id": "tai_yang", "name_zh": "太陽", "class": "major"},
            {"id": "wen_chang", "name_zh": "文昌", "class": "auxiliary"},
        ]
        tagged = tag_stars_with_sihua(stars, chart)
        by_id = {row["id"]: row for row in tagged}
        assert by_id["lian_zhen"]["sihua"] == {
            "kind": "lu",
            "kind_zh": "化祿",
            "school": "zhongzhou",
        }
        assert by_id["tai_yang"]["sihua"]["kind"] == "ji"
        assert by_id["zi_wei"]["sihua"] is None
        assert by_id["wen_chang"]["sihua"] is None

    def test_tag_stars_matches_by_name_when_id_missing(self) -> None:
        chart = compute_sihua("戊")
        tagged = tag_stars_with_sihua(
            [{"name": "右弼"}, {"name_zh": "貪狼"}],
            chart,
        )
        assert tagged[0]["sihua"]["kind"] == "ke"
        assert tagged[1]["sihua"]["kind"] == "lu"

    def test_transforms_include_stable_star_ids(self) -> None:
        ref_ids = _load_reference()["star_ids"]
        for stem in STEMS_ZH:
            chart = compute_sihua(stem)
            for t in chart.transforms:
                assert t.star_id == ref_ids[t.star_name_zh]


# ---------------------------------------------------------------------------
# AC3: School setting stored (三合派/custom = Phase 2)
# ---------------------------------------------------------------------------


class TestSchoolSetting:
    """AC: School setting stored — NS-48 implements 三合派/custom."""

    def test_default_school_is_zhongzhou(self) -> None:
        assert DEFAULT_SCHOOL == "zhongzhou"
        chart = compute_sihua("乙")
        assert chart.school == "zhongzhou"
        assert serialize_sihua(chart)["school"] == "zhongzhou"

    def test_school_catalog_documents_all_schools(self) -> None:
        catalog = school_catalog()
        assert catalog["default"] == "zhongzhou"
        ids = {row["id"]: row for row in catalog["schools"]}
        assert ids["zhongzhou"]["implemented"] is True
        assert ids["sanhe"]["implemented"] is True
        assert ids["sanhe"]["phase"] == 2
        assert ids["custom"]["implemented"] is True
        assert ids["custom"]["name_zh"] == "自訂"

    def test_sanhe_and_custom_keys_compute(self) -> None:
        # NS-48: Phase 2 schools are now implemented (no longer raise).
        sanhe = compute_sihua("甲", school="sanhe")
        assert sanhe.school == "sanhe"
        alias = compute_sihua("甲", school="三合派")
        assert alias.school == "sanhe"
        from engine.ziwei.sihua import default_custom_table

        custom = compute_sihua(
            "甲", school="custom", custom_table=default_custom_table()
        )
        assert custom.school == "custom"

    def test_chinese_alias_for_zhongzhou(self) -> None:
        chart = compute_sihua("丙", school="中州派")
        assert chart.school == "zhongzhou"
        payload = serialize_sihua(chart)
        assert "sanhe" in payload["phase2_schools"]
        assert "custom" in payload["phase2_schools"]

    def test_unknown_school_raises(self) -> None:
        with pytest.raises(ZiWeiSiHuaError, match="unknown"):
            compute_sihua("甲", school="飞星派")
