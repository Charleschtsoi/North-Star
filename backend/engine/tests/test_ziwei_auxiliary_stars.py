"""Unit tests for 紫微 輔星 / 煞星 placement (NS-16).

Acceptance coverage
-------------------
1. Place core 輔星: 左輔、右弼、文昌、文曲、天魁、天鉞
2. Place core 煞星: 擎羊、陀羅、火星、鈴星、地空、地劫
3. Document MVP vs Phase 2 雜曜 set
4. Validated against reference engines (fixture snapshots)
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from engine.calendar.stem_branch import BRANCHES_ZH, STEMS_ZH
from engine.ziwei.auxiliary_stars import (
    ALGORITHM_SOURCE,
    AUXILIARY_STARS_ZH,
    MALEFIC_STARS_ZH,
    MALEFIC_TAGS,
    MVP_STARS_ZH,
    PHASE2_MISC_STARS_ZH,
    AuxiliaryStarChart,
    ZiWeiAuxiliaryStarError,
    locate_dikong,
    locate_dijie,
    locate_huoxing_lingxing,
    locate_lucun,
    locate_qingyang,
    locate_tiankui_tianyue,
    locate_tuoluo,
    locate_wenchang,
    locate_wenqu,
    locate_youbi,
    locate_zuofu,
    place_auxiliary_stars,
    serialize_auxiliary_stars,
    star_set_catalog,
    stars_by_branch,
)

_DATA = Path(__file__).resolve().parents[1] / "data" / "ziwei_auxiliary_stars_reference.json"


def _load_reference() -> dict:
    return json.loads(_DATA.read_text(encoding="utf-8"))


# ---------------------------------------------------------------------------
# Catalog / MVP vs Phase 2 documentation (AC3)
# ---------------------------------------------------------------------------


class TestStarSetCatalog:
    """AC: Document MVP vs Phase 2 雜曜 set."""

    def test_mvp_counts(self) -> None:
        assert len(AUXILIARY_STARS_ZH) == 6
        assert len(MALEFIC_STARS_ZH) == 6
        assert len(MVP_STARS_ZH) == 12
        assert "地劫" in MALEFIC_STARS_ZH
        assert "左輔" in AUXILIARY_STARS_ZH

    def test_phase2_includes_lucun_and_misc(self) -> None:
        assert "祿存" in PHASE2_MISC_STARS_ZH
        assert "紅鸞" in PHASE2_MISC_STARS_ZH
        assert "天馬" in PHASE2_MISC_STARS_ZH
        # MVP stars must not be listed as Phase 2 misc.
        assert not (set(MVP_STARS_ZH) & set(PHASE2_MISC_STARS_ZH))

    def test_catalog_structure(self) -> None:
        catalog = star_set_catalog()
        assert len(catalog["mvp_auxiliary"]) == 6
        assert len(catalog["mvp_malefic"]) == 6
        assert all(row["placed_in_mvp"] is False for row in catalog["phase2_misc"])
        assert any("MVP" in note or "mvp" in note.lower() for note in catalog["notes"])

    def test_algorithm_source(self) -> None:
        assert "辅" in ALGORITHM_SOURCE or "輔" in ALGORITHM_SOURCE or "NS-16" in ALGORITHM_SOURCE


# ---------------------------------------------------------------------------
# AC1: 輔星
# ---------------------------------------------------------------------------


class TestAuxiliaryStars:
    """AC: Place core 輔星: 左輔、右弼、文昌、文曲、天魁、天鉞."""

    def test_zuofu_youbi_month_anchors(self) -> None:
        # 正月: 左輔辰、右弼戌
        assert BRANCHES_ZH[locate_zuofu(1)] == "辰"
        assert BRANCHES_ZH[locate_youbi(1)] == "戌"
        # 五月: 左輔申、右弼午
        assert BRANCHES_ZH[locate_zuofu(5)] == "申"
        assert BRANCHES_ZH[locate_youbi(5)] == "午"
        # 十二月: 左輔卯、右弼亥
        assert BRANCHES_ZH[locate_zuofu(12)] == "卯"
        assert BRANCHES_ZH[locate_youbi(12)] == "亥"

    def test_wenchang_wenqu_hour_anchors(self) -> None:
        # 子时: 文昌戌、文曲辰
        assert BRANCHES_ZH[locate_wenchang("子")] == "戌"
        assert BRANCHES_ZH[locate_wenqu("子")] == "辰"
        # 巳时: 文昌巳、文曲酉
        assert BRANCHES_ZH[locate_wenchang("巳")] == "巳"
        assert BRANCHES_ZH[locate_wenqu("巳")] == "酉"
        # 午时: 文昌辰、文曲戌
        assert BRANCHES_ZH[locate_wenchang(6)] == "辰"
        assert BRANCHES_ZH[locate_wenqu(6)] == "戌"

    def test_tiankui_tianyue_all_stems(self) -> None:
        expected = {
            "甲": ("丑", "未"),
            "乙": ("子", "申"),
            "丙": ("亥", "酉"),
            "丁": ("亥", "酉"),
            "戊": ("丑", "未"),
            "己": ("子", "申"),
            "庚": ("丑", "未"),
            "辛": ("午", "寅"),
            "壬": ("卯", "巳"),
            "癸": ("卯", "巳"),
        }
        for stem, (kui, yue) in expected.items():
            ki, yi = locate_tiankui_tianyue(stem)
            assert BRANCHES_ZH[ki] == kui, stem
            assert BRANCHES_ZH[yi] == yue, stem

    def test_full_chart_includes_six_auxiliaries(self) -> None:
        chart = place_auxiliary_stars(
            year_stem="戊",
            year_branch="辰",
            lunar_month=9,
            hour_branch="巳",
        )
        for name in AUXILIARY_STARS_ZH:
            assert chart.stars[name].star_class == "auxiliary"
            assert 0 <= chart.stars[name].branch_index <= 11


# ---------------------------------------------------------------------------
# AC2: 煞星
# ---------------------------------------------------------------------------


class TestMaleficStars:
    """AC: Place core 煞星: 擎羊、陀羅、火星、鈴星、地空、地劫."""

    def test_yang_tuo_from_lucun(self) -> None:
        # 甲: 祿寅 → 羊卯 陀丑
        assert BRANCHES_ZH[locate_lucun("甲")] == "寅"
        assert BRANCHES_ZH[locate_qingyang("甲")] == "卯"
        assert BRANCHES_ZH[locate_tuoluo("甲")] == "丑"
        # 癸: 祿子 → 羊丑 陀亥
        assert BRANCHES_ZH[locate_lucun("癸")] == "子"
        assert BRANCHES_ZH[locate_qingyang("癸")] == "丑"
        assert BRANCHES_ZH[locate_tuoluo("癸")] == "亥"
        # 丙/戊: 祿巳 → 羊午 陀辰
        assert BRANCHES_ZH[locate_qingyang("戊")] == "午"
        assert BRANCHES_ZH[locate_tuoluo("戊")] == "辰"

    def test_huoxing_lingxing_sanhe_groups(self) -> None:
        # 寅午戌年 子时: 火丑 铃卯
        h, l = locate_huoxing_lingxing("寅", "子")
        assert BRANCHES_ZH[h] == "丑"
        assert BRANCHES_ZH[l] == "卯"
        # 申子辰年 午时: 火 start 寅 +6 = 申; 铃 start 戌 +6 = 辰
        h, l = locate_huoxing_lingxing("子", "午")
        assert BRANCHES_ZH[h] == "申"
        assert BRANCHES_ZH[l] == "辰"
        # 巳酉丑年 巳时: 火卯+5=申; 铃戌+5=卯
        h, l = locate_huoxing_lingxing("酉", "巳")
        assert BRANCHES_ZH[h] == "申"
        assert BRANCHES_ZH[l] == "卯"
        # 亥卯未年 子时: 火酉 铃戌
        h, l = locate_huoxing_lingxing("亥", "子")
        assert BRANCHES_ZH[h] == "酉"
        assert BRANCHES_ZH[l] == "戌"

    def test_dikong_dijie(self) -> None:
        # 子时同在亥
        assert BRANCHES_ZH[locate_dikong("子")] == "亥"
        assert BRANCHES_ZH[locate_dijie("子")] == "亥"
        # 丑时: 空戌 劫子
        assert BRANCHES_ZH[locate_dikong("丑")] == "戌"
        assert BRANCHES_ZH[locate_dijie("丑")] == "子"
        # 巳时: 空午 劫辰
        assert BRANCHES_ZH[locate_dikong("巳")] == "午"
        assert BRANCHES_ZH[locate_dijie("巳")] == "辰"

    def test_dijie_tags_for_alerts(self) -> None:
        assert "wealth_breaking" in MALEFIC_TAGS["地劫"]
        assert "structure_rupture" in MALEFIC_TAGS["地劫"]

    def test_full_chart_includes_six_malefics(self) -> None:
        chart = place_auxiliary_stars(
            year_stem=4,  # 戊
            year_branch=4,  # 辰
            lunar_month=9,
            hour_branch=5,  # 巳
        )
        for name in MALEFIC_STARS_ZH:
            assert chart.stars[name].star_class == "malefic"
            assert chart.stars[name].tags


# ---------------------------------------------------------------------------
# AC4: reference validation + determinism
# ---------------------------------------------------------------------------


class TestReferenceValidation:
    """AC: Validated against reference engines (fixtures)."""

    def test_month_table(self) -> None:
        ref = _load_reference()
        for row in ref["zuofu_youbi_by_month"]:
            m = row["lunar_month"]
            assert locate_zuofu(m) == row["zuofu_index"]
            assert locate_youbi(m) == row["youbi_index"]
            assert BRANCHES_ZH[locate_zuofu(m)] == row["zuofu"]
            assert BRANCHES_ZH[locate_youbi(m)] == row["youbi"]

    def test_hour_table(self) -> None:
        ref = _load_reference()
        for row in ref["chang_qu_kong_jie_by_hour"]:
            h = row["hour_branch"]
            assert BRANCHES_ZH[locate_wenchang(h)] == row["wenchang"]
            assert BRANCHES_ZH[locate_wenqu(h)] == row["wenqu"]
            assert BRANCHES_ZH[locate_dikong(h)] == row["dikong"]
            assert BRANCHES_ZH[locate_dijie(h)] == row["dijie"]

    def test_stem_table(self) -> None:
        ref = _load_reference()
        for row in ref["stem_kui_yue_yang_tuo"]:
            stem = row["year_stem"]
            kui, yue = locate_tiankui_tianyue(stem)
            assert BRANCHES_ZH[kui] == row["tiankui"]
            assert BRANCHES_ZH[yue] == row["tianyue"]
            assert BRANCHES_ZH[locate_lucun(stem)] == row["lucun"]
            assert BRANCHES_ZH[locate_qingyang(stem)] == row["qingyang"]
            assert BRANCHES_ZH[locate_tuoluo(stem)] == row["tuoluo"]

    def test_snapshot_charts(self) -> None:
        ref = _load_reference()
        assert len(ref["snapshots"]) >= 12
        for snap in ref["snapshots"]:
            chart = place_auxiliary_stars(
                year_stem=snap["year_stem"],
                year_branch=snap["year_branch"],
                lunar_month=snap["lunar_month"],
                hour_branch=snap["hour_branch"],
            )
            for name, expected in snap["stars"].items():
                assert chart.stars[name].branch == expected["branch"], (
                    f"{snap['id']} {name}: {chart.stars[name].branch} != {expected['branch']}"
                )
                assert chart.stars[name].branch_index == expected["branch_index"]
            assert chart.lu_cun_branch == snap["lu_cun_branch"]

    def test_deterministic(self) -> None:
        a = place_auxiliary_stars(
            year_stem="壬", year_branch="申", lunar_month=3, hour_branch="寅"
        )
        b = place_auxiliary_stars(
            year_stem="壬", year_branch="申", lunar_month=3, hour_branch="寅"
        )
        assert serialize_auxiliary_stars(a) == serialize_auxiliary_stars(b)

    def test_serializer_shape(self) -> None:
        chart = place_auxiliary_stars(
            year_stem="甲", year_branch="子", lunar_month=1, hour_branch="子"
        )
        payload = serialize_auxiliary_stars(chart)
        assert len(payload["auxiliary_stars"]) == 6
        assert len(payload["malefic_stars"]) == 6
        assert payload["mvp_set"] == list(MVP_STARS_ZH)
        assert "祿存" in payload["phase2_misc_stars"]
        assert isinstance(chart, AuxiliaryStarChart)
        by_b = stars_by_branch(chart)
        assert set(by_b.keys()) == set(range(12))

    def test_invalid_inputs(self) -> None:
        with pytest.raises(ZiWeiAuxiliaryStarError):
            place_auxiliary_stars(
                year_stem="X", year_branch="子", lunar_month=1, hour_branch="子"
            )
        with pytest.raises(ZiWeiAuxiliaryStarError):
            place_auxiliary_stars(
                year_stem="甲", year_branch="子", lunar_month=0, hour_branch="子"
            )
        with pytest.raises(ZiWeiAuxiliaryStarError):
            place_auxiliary_stars(
                year_stem="甲", year_branch="子", lunar_month=1, hour_branch="甲"
            )
        with pytest.raises(ZiWeiAuxiliaryStarError):
            locate_zuofu(13)
