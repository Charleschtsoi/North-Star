"""Unit tests for 紫微 宮干四化 (NS-49).

Acceptance coverage
-------------------
1. Compute palace-stem 四化 for all 12 palaces
2. Distinguish self-transformation vs inward from opposite palace
3. Overlay toggle / premium feature wiring (payload + entitlement key)
"""

from __future__ import annotations

import pytest

from engine.bazi.chart import BirthInput
from engine.calendar.stem_branch import BRANCHES_ZH, STEMS_ZH
from engine.ziwei.bureau import life_palace_stem_index
from engine.ziwei.chart import cast_ziwei_chart, serialize_ziwei_chart
from engine.ziwei.palace_sihua import (
    ALGORITHM_SOURCE,
    TRANSFORM_TYPE_ZH,
    ZiWeiPalaceSiHuaError,
    compute_palace_sihua,
    opposite_branch_index,
    serialize_palace_sihua,
)
from engine.ziwei.sihua import compute_sihua


def _stars_at(branch: int, *names: str) -> list[dict]:
    return [
        {"name_zh": n, "branch_index": branch, "id": n}
        for n in names
    ]


class TestOppositeBranch:
    def test_plus_six_mod_twelve(self) -> None:
        for br in range(12):
            assert opposite_branch_index(br) == (br + 6) % 12
            assert opposite_branch_index(opposite_branch_index(br)) == br

    def test_rejects_out_of_range(self) -> None:
        with pytest.raises(ZiWeiPalaceSiHuaError):
            opposite_branch_index(12)
        with pytest.raises(ZiWeiPalaceSiHuaError):
            opposite_branch_index(-1)


class TestAllTwelvePalaces:
    """AC: Compute palace-stem 四化 for all 12 palaces."""

    def test_twelve_slots_with_stems(self) -> None:
        # Bare stars — still yields 12 palace stem rows.
        chart = compute_palace_sihua("甲", [])
        assert len(chart.slots) == 12
        assert chart.year_stem == "甲"
        assert chart.school == "zhongzhou"
        for br, slot in enumerate(chart.slots):
            assert slot.branch_index == br
            assert slot.branch == BRANCHES_ZH[br]
            expected_stem = STEMS_ZH[life_palace_stem_index("甲", br)]
            assert slot.stem_zh == expected_stem
            assert len(slot.stem_transforms) == 4

    def test_stem_transforms_match_sihua_table(self) -> None:
        chart = compute_palace_sihua("壬", [])
        for slot in chart.slots:
            natal = compute_sihua(slot.stem_zh)
            names = [t["star_name_zh"] for t in slot.stem_transforms]
            assert names == [t.star_name_zh for t in natal.transforms]


class TestSelfVsInward:
    """AC: Distinguish self-transformation vs inward from opposite palace."""

    def test_self_when_star_in_same_palace(self) -> None:
        # 甲年 · 寅宮干 = 丙 → 化祿天同. Place 天同 on 寅 (branch 2).
        yin = 2
        assert STEMS_ZH[life_palace_stem_index("甲", yin)] == "丙"
        chart = compute_palace_sihua("甲", _stars_at(yin, "天同"))
        slot = chart.slots[yin]
        assert any(h.star_name_zh == "天同" and h.transform_type == "self" for h in slot.self_hits)
        assert all(h.type_zh == "自化" for h in slot.self_hits)

    def test_inward_from_opposite_palace_stem(self) -> None:
        # 甲年 · 寅(2) opposite 申(8). 申干 = 壬 → 化祿天梁.
        # Place 天梁 on 寅 → inward from 申.
        yin, shen = 2, 8
        assert opposite_branch_index(yin) == shen
        assert STEMS_ZH[life_palace_stem_index("甲", shen)] == "壬"
        chart = compute_palace_sihua("甲", _stars_at(yin, "天梁"))
        slot = chart.slots[yin]
        assert slot.self_hits == ()
        assert len(slot.inward_hits) == 1
        hit = slot.inward_hits[0]
        assert hit.star_name_zh == "天梁"
        assert hit.transform_type == "inward"
        assert hit.type_zh == "對宮飛入"
        assert hit.source_branch_index == shen
        assert hit.source_stem_zh == "壬"
        assert hit.kind == "lu"

    def test_self_and_inward_can_coexist(self) -> None:
        # 丙干 at 寅: 天同化祿; 壬干 at 申: 天梁化祿 — put both on 寅.
        yin = 2
        chart = compute_palace_sihua("甲", _stars_at(yin, "天同", "天梁"))
        slot = chart.slots[yin]
        self_names = {h.star_name_zh for h in slot.self_hits}
        inward_names = {h.star_name_zh for h in slot.inward_hits}
        assert "天同" in self_names
        assert "天梁" in inward_names


class TestSerializeAndChartGlue:
    def test_serialize_shape(self) -> None:
        chart = compute_palace_sihua("甲", _stars_at(2, "天同"))
        payload = serialize_palace_sihua(chart)
        assert payload["schema"] == "palace_sihua"
        assert payload["premium_feature"] == "gonggan_sihua"
        assert payload["types_zh"] == TRANSFORM_TYPE_ZH
        assert ALGORITHM_SOURCE in payload["algorithm"]
        assert len(payload["palaces"]) == 12
        assert "天同" in payload["by_star"]

    def test_full_chart_includes_palace_sihua(self) -> None:
        birth = BirthInput(
            calendar="solar",
            year=1990,
            month=5,
            day=15,
            hour=10,
            minute=0,
            gender="male",
            latitude=22.3,
            longitude=114.2,
            timezone_name="Asia/Hong_Kong",
        )
        payload = serialize_ziwei_chart(cast_ziwei_chart(birth))
        assert "palace_sihua" in payload
        ps = payload["palace_sihua"]
        assert len(ps["palaces"]) == 12
        assert ps["premium_feature"] == "gonggan_sihua"
        # Stars on palaces carry palace_sihua field (list or null).
        sample = payload["palaces"][0]["stars"]
        if sample:
            assert "palace_sihua" in sample[0]
