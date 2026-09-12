"""NS-36 — service-layer bridge over the 合盤 scoring engine."""

from __future__ import annotations

from app.services.compatibility_score import (
    CATEGORIES,
    ChartIdentitySnapshot,
    score_bazi_pair,
    score_dual_compatibility,
    score_ziwei_pair,
)


def test_service_categories_match_engine():
    assert CATEGORIES == ("愛情", "友情", "事業夥伴")


def test_service_exposes_bazi_relation_tables():
    a = ChartIdentitySnapshot.from_mapping(
        {
            "day_master_stem": "壬",
            "stems": ["甲", "壬"],
            "branches": ["子", "寅"],
            "ming_gong_stars": ["紫微"],
        }
    )
    b = ChartIdentitySnapshot.from_mapping(
        {
            "day_master_stem": "丙",
            "stems": ["己", "丙"],
            "branches": ["丑", "午"],
            "ming_gong_stars": ["天府"],
        }
    )
    bazi = score_bazi_pair(a, b)
    assert "wuxing_complement" in bazi
    assert "stem_combinations" in bazi
    assert "branch_harmonies" in bazi
    assert "branch_clashes" in bazi
    assert "branch_punishments" in bazi
    assert "branch_harms" in bazi


def test_service_exposes_ziwei_relation_tables():
    a = {
        "day_master_stem": "壬",
        "ming_gong_stars": ["紫微", "天府"],
        "spouse_palace_stars": ["貪狼"],
        "year_stem": "甲",
    }
    b = {
        "day_master_stem": "丙",
        "ming_gong_stars": ["貪狼"],
        "spouse_palace_stars": ["紫微"],
        "year_stem": "乙",
    }
    ziwei = score_ziwei_pair(a, b)
    assert "ming_pairing" in ziwei
    assert "spouse_cross" in ziwei
    assert "sihua_mutual" in ziwei


def test_dual_payload_has_overall_and_categories():
    payload = score_dual_compatibility(
        {"day_master_stem": "壬", "ming_gong_stars": ["紫微", "天府"]},
        {"day_master_stem": "丙", "ming_gong_stars": ["貪狼"]},
    )
    assert set(payload["categories"]) == set(CATEGORIES)
    assert "overall_score" in payload
    assert "summary_zh" in payload
