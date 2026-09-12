"""NS-36 — 合盤 scoring engine (八字 + 紫微) unit tests.

Acceptance criteria:
  AC1: 八字 — 五行互補, 天干合, 地支合/沖/刑/害
  AC2: 紫微 — 命宮主星配對, 夫妻宮交叉, 四化互飛 (basic)
  AC3: Overall score + category breakdowns
  AC4: Engine logic unit-tested
"""

from __future__ import annotations

from engine.compatibility.bazi_relations import (
    analyze_bazi_relations,
    analyze_wuxing_complement,
    find_branch_clashes,
    find_branch_harmonies,
    find_branch_harms,
    find_branch_punishments,
    find_stem_combinations,
)
from engine.compatibility.scoring import (
    CATEGORIES,
    CompatibilityChart,
    score_dual_compatibility,
)
from engine.compatibility.ziwei_relations import (
    analyze_ming_star_pairing,
    analyze_sihua_mutual,
    analyze_spouse_palace_cross,
    analyze_ziwei_relations,
)


class TestBaziWuxingComplement:
    def test_generating_pair_is_complementary(self):
        result = analyze_wuxing_complement("水", "木")
        assert result["complementary"] is True
        assert result["relation"] == "我生對方"
        assert result["delta"] > 0

    def test_same_element_is_not_complementary(self):
        result = analyze_wuxing_complement("火", "火")
        assert result["complementary"] is False
        assert result["relation"] == "同氣"


class TestBaziStemBranchRelations:
    def test_stem_combination_jia_ji(self):
        hits = find_stem_combinations(["甲", "丙"], ["己", "庚"])
        assert hits
        assert hits[0]["type"] == "天干合"
        assert "合" in hits[0]["label_zh"]

    def test_branch_harmony_zi_chou(self):
        hits = find_branch_harmonies(["子"], ["丑"])
        assert hits and hits[0]["type"] == "地支合"
        assert "六合" in hits[0]["label_zh"]

    def test_branch_clash_zi_wu(self):
        hits = find_branch_clashes(["子", "寅"], ["午", "申"])
        assert any(h["type"] == "地支沖" for h in hits)
        assert any("相沖" in h["label_zh"] for h in hits)

    def test_branch_punishment_requires_full_triple(self):
        incomplete = find_branch_punishments(["丑", "戌"], ["丑"])
        assert incomplete == []
        complete = find_branch_punishments(["丑", "戌"], ["未"])
        assert complete and complete[0]["type"] == "地支刑"

    def test_branch_harm_zi_wei(self):
        hits = find_branch_harms(["子"], ["未"])
        assert hits and hits[0]["type"] == "地支害"

    def test_analyze_bundle_includes_all_tables(self):
        bundle = analyze_bazi_relations(
            element_a="水",
            element_b="火",
            stems_a=["壬", "甲"],
            stems_b=["丙", "己"],
            branches_a=["子", "寅"],
            branches_b=["午", "亥"],
        )
        assert "wuxing" in bundle
        assert bundle["stem_combinations"]
        assert bundle["branch_harmonies"]
        assert bundle["branch_clashes"]
        assert isinstance(bundle["branch_punishments"], list)
        assert isinstance(bundle["branch_harms"], list)


class TestZiweiMingPairing:
    def test_classic_ziwei_tianfu_affinity(self):
        pair = analyze_ming_star_pairing(["紫微"], ["天府"])
        assert pair["affinity"] == 18
        assert pair["delta"] >= 18


class TestZiweiSpouseCross:
    def test_spouse_sees_partner_ming_star(self):
        result = analyze_spouse_palace_cross(
            ming_a=["紫微", "天府"],
            spouse_a=["貪狼"],
            ming_b=["貪狼"],
            spouse_b=["紫微"],
        )
        assert result["delta"] > 0
        directions = {o["direction"] for o in result["overlaps"]}
        assert "a_spouse_to_b_ming" in directions
        assert "b_spouse_to_a_ming" in directions


class TestZiweiSihuaMutual:
    def test_basic_sihua_flight_into_partner_targets(self):
        result = analyze_sihua_mutual(
            year_stem_a="甲",
            year_stem_b="乙",
            target_stars_a=["紫微", "太陰"],
            target_stars_b=["廉貞", "武曲"],
        )
        assert result["flights"]
        assert any(f["star"] == "廉貞" for f in result["flights"])
        assert result["delta"] != 0

    def test_ziwei_bundle(self):
        bundle = analyze_ziwei_relations(
            ming_a=["紫微"],
            ming_b=["天府"],
            spouse_a=["天府"],
            spouse_b=["紫微"],
            year_stem_a="甲",
            year_stem_b="乙",
        )
        assert "ming_pairing" in bundle
        assert "spouse_cross" in bundle
        assert "sihua_mutual" in bundle


class TestDualScoringEngine:
    def test_categories_are_traditional_chinese(self):
        assert CATEGORIES == ("愛情", "友情", "事業夥伴")

    def test_overall_and_category_breakdowns(self):
        payload = score_dual_compatibility(
            {
                "day_master_stem": "壬",
                "ming_gong_stars": ["紫微", "天府"],
                "stems": ["甲", "丙", "壬", "庚"],
                "branches": ["子", "寅", "午", "戌"],
                "spouse_palace_stars": ["天府"],
                "year_stem": "甲",
            },
            {
                "day_master_stem": "丙",
                "ming_gong_stars": ["貪狼"],
                "stems": ["乙", "戊", "丙", "甲"],
                "branches": ["丑", "寅", "子", "午"],
                "spouse_palace_stars": ["紫微"],
                "year_stem": "乙",
            },
        )
        assert 0 <= payload["overall_score"] <= 100
        assert 0 <= payload["bazi_score"] <= 100
        assert 0 <= payload["ziwei_score"] <= 100
        assert set(payload["categories"]) == set(CATEGORIES)
        for score in payload["categories"].values():
            assert 0 <= score <= 100

        assert payload["bazi"]["wuxing_complement"]
        assert isinstance(payload["bazi"]["stem_combinations"], list)
        assert isinstance(payload["bazi"]["branch_clashes"], list)
        assert isinstance(payload["bazi"]["branch_harmonies"], list)
        assert isinstance(payload["bazi"]["branch_punishments"], list)
        assert isinstance(payload["bazi"]["branch_harms"], list)

        assert payload["ziwei"]["ming_pairing"]
        assert payload["ziwei"]["spouse_cross"]
        assert payload["ziwei"]["sihua_mutual"]

    def test_lightweight_ns35_snapshot_still_scores(self):
        payload = score_dual_compatibility(
            CompatibilityChart.from_mapping(
                {"day_master_stem": "壬", "ming_gong_stars": ["紫微", "天府"]}
            ),
            CompatibilityChart.from_mapping(
                {"day_master_stem": "丙", "ming_gong_stars": ["貪狼"]}
            ),
        )
        assert payload["overall_score"] >= 0
        assert "八字" in payload["summary_zh"] and "紫微" in payload["summary_zh"]
