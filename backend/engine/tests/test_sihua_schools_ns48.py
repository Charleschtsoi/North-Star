"""NS-48 — 四化派別 configuration (engine).

Acceptance criteria (engine slice):
  AC2: Regenerates chart with selected table (中州派 / 三合派 / custom)
  AC4: Default remains 中州派
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from engine.bazi.chart import BirthInput, CalendarKind, Gender
from engine.calendar.stem_branch import STEMS_ZH
from engine.dual import generate_dual_chart
from engine.ziwei.sihua import (
    DEFAULT_SCHOOL,
    SANHE_DIVERGENT_STEMS,
    SIHUA_KINDS,
    ZiWeiSiHuaError,
    compute_sihua,
    default_custom_table,
    normalize_custom_table,
    sanhe_table,
    school_catalog,
    zhongzhou_table,
)

_DATA = Path(__file__).resolve().parents[1] / "data" / "ziwei_sihua_reference.json"


def _load_reference() -> dict:
    return json.loads(_DATA.read_text(encoding="utf-8"))


class TestDefaultZhongzhou:
    """AC4: Default remains 中州派."""

    def test_default_school_constant(self) -> None:
        assert DEFAULT_SCHOOL == "zhongzhou"
        assert school_catalog()["default"] == "zhongzhou"

    def test_compute_without_school_uses_zhongzhou(self) -> None:
        chart = compute_sihua("庚")
        assert chart.school == "zhongzhou"
        assert chart.school_zh == "中州派"
        assert chart.by_kind()["ke"].star_name_zh == "太陰"


class TestSanheTable:
    """AC2: 三合派 alternate table for some 天干."""

    def test_divergent_stems_only_ke(self) -> None:
        zz = zhongzhou_table()
        sh = sanhe_table()
        for stem in STEMS_ZH:
            for kind in ("lu", "quan", "ji"):
                assert zz[stem][kind] == sh[stem][kind], (stem, kind)
            if stem in SANHE_DIVERGENT_STEMS:
                assert zz[stem]["ke"] != sh[stem]["ke"], stem
            else:
                assert zz[stem]["ke"] == sh[stem]["ke"], stem

    def test_sanhe_matches_reference(self) -> None:
        ref = _load_reference()["sanhe_by_stem"]
        for stem in STEMS_ZH:
            chart = compute_sihua(stem, school="sanhe")
            for kind in SIHUA_KINDS:
                assert chart.by_kind()[kind].star_name_zh == ref[stem][kind]

    def test_wu_geng_ren_ke_stars(self) -> None:
        assert compute_sihua("戊", school="sanhe").by_kind()["ke"].star_name_zh == "太陽"
        assert compute_sihua("庚", school="sanhe").by_kind()["ke"].star_name_zh == "天府"
        assert compute_sihua("壬", school="sanhe").by_kind()["ke"].star_name_zh == "天府"

    def test_chinese_alias(self) -> None:
        chart = compute_sihua("庚", school="三合派")
        assert chart.school == "sanhe"
        assert chart.school_zh == "三合派"


class TestCustomTable:
    """AC2/AC3: Custom mapping regenerates with user table."""

    def test_custom_requires_table(self) -> None:
        with pytest.raises(ZiWeiSiHuaError, match="custom"):
            compute_sihua("甲", school="custom")

    def test_custom_seed_matches_zhongzhou(self) -> None:
        table = default_custom_table()
        for stem in STEMS_ZH:
            a = compute_sihua(stem, school="zhongzhou")
            b = compute_sihua(stem, school="custom", custom_table=table)
            assert a.transforms == b.transforms
            assert b.school == "custom"

    def test_custom_override_jia_lu(self) -> None:
        table = default_custom_table()
        table["甲"]["lu"] = "紫微"
        chart = compute_sihua("甲", school="custom", custom_table=table)
        assert chart.by_kind()["lu"].star_name_zh == "紫微"
        # Other schools unchanged.
        zz = compute_sihua("甲", school="zhongzhou")
        assert zz.by_kind()["lu"].star_name_zh == "廉貞"

    def test_normalize_rejects_duplicate_stars(self) -> None:
        table = default_custom_table()
        table["甲"]["quan"] = table["甲"]["lu"]
        with pytest.raises(ZiWeiSiHuaError, match="distinct"):
            normalize_custom_table(table)

    def test_normalize_accepts_chinese_kind_keys(self) -> None:
        table = {
            stem: {
                "化祿": row["lu"],
                "化權": row["quan"],
                "化科": row["ke"],
                "化忌": row["ji"],
            }
            for stem, row in default_custom_table().items()
        }
        normalized = normalize_custom_table(table)
        assert normalized["甲"]["lu"] == "廉貞"


class TestDualChartSchoolSwitch:
    """AC2: Dual chart regenerates with selected school."""

    def _birth(self) -> BirthInput:
        # 庚 year stem for a clear 三合 vs 中州 化科 divergence.
        return BirthInput(
            calendar=CalendarKind.SOLAR,
            year=1990,
            month=7,
            day=18,
            hour=14,
            minute=5,
            gender=Gender.MALE,
            latitude=22.3193,
            longitude=114.1694,
            timezone_name="Asia/Hong_Kong",
            is_leap=False,
        )

    def test_zhongzhou_vs_sanhe_sihua_differs(self) -> None:
        birth = self._birth()
        zz = generate_dual_chart(birth, sihua_school="zhongzhou")
        sh = generate_dual_chart(birth, sihua_school="sanhe")
        assert zz["ziwei"]["sihua"]["school"] == "zhongzhou"
        assert sh["ziwei"]["sihua"]["school"] == "sanhe"
        zz_ke = zz["ziwei"]["sihua"]["by_kind"]["ke"]["star_name_zh"]
        sh_ke = sh["ziwei"]["sihua"]["by_kind"]["ke"]["star_name_zh"]
        # 1990 庚午 — 中州派 太陰化科 vs 三合派 天府化科
        assert zz_ke != sh_ke

    def test_custom_table_in_dual_chart(self) -> None:
        birth = self._birth()
        table = default_custom_table()
        table["庚"]["ke"] = "紫微"
        payload = generate_dual_chart(
            birth,
            sihua_school="custom",
            sihua_custom_table=table,
        )
        assert payload["ziwei"]["sihua"]["school"] == "custom"
        assert payload["ziwei"]["sihua"]["by_kind"]["ke"]["star_name_zh"] == "紫微"
