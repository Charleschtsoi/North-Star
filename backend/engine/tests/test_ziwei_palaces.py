"""Unit tests for 紫微 命宮/身宮 + 十二宮 layout (NS-13).

Acceptance coverage
-------------------
1. 命宮 from lunar birth month + 時辰
2. 身宮 from lunar birth month + 時辰
3. Remaining 11 palaces arranged in sequence
4. Palace labels: 命宮、兄弟、夫妻、子女、財帛、疾厄、遷移、交友、事業、田宅、福德、父母
5. Golden tests vs reference charts
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from engine.calendar.stem_branch import BRANCHES_ZH, hour_branch_index
from engine.ziwei.palaces import (
    ALGORITHM_SOURCE,
    PALACE_NAMES_ZH,
    PalaceLayout,
    ZiWeiPalaceError,
    branch_to_palace_name,
    layout_palaces,
    locate_body_palace,
    locate_life_palace,
    month_palace_branch_index,
    palace_names_catalog,
    serialize_palace_layout,
    validate_palace_sequence,
)

_DATA = Path(__file__).resolve().parents[1] / "data" / "ziwei_palace_reference.json"


def _load_reference() -> dict:
    return json.loads(_DATA.read_text(encoding="utf-8"))


# ---------------------------------------------------------------------------
# Catalog / labels
# ---------------------------------------------------------------------------


class TestPalaceLabels:
    """AC: Palace labels match Product Spec order (繁體)."""

    def test_twelve_labels_exact_order(self) -> None:
        assert PALACE_NAMES_ZH == (
            "命宮",
            "兄弟",
            "夫妻",
            "子女",
            "財帛",
            "疾厄",
            "遷移",
            "交友",
            "事業",
            "田宅",
            "福德",
            "父母",
        )

    def test_validate_palace_sequence(self) -> None:
        assert validate_palace_sequence(PALACE_NAMES_ZH) is True
        assert validate_palace_sequence(["命宮", "兄弟"]) is False

    def test_catalog_matches_names(self) -> None:
        catalog = palace_names_catalog()
        assert len(catalog) == 12
        assert [row["name"] for row in catalog] == list(PALACE_NAMES_ZH)
        assert catalog[8]["domain"] == "career_public_work"


# ---------------------------------------------------------------------------
# 命宮 / 身宮 location
# ---------------------------------------------------------------------------


class TestLifeAndBodyLocation:
    """AC: 命宮 / 身宮 from lunar month + 時辰."""

    def test_month_palace_yin_starts_zhengyue(self) -> None:
        assert month_palace_branch_index(1) == BRANCHES_ZH.index("寅")
        assert month_palace_branch_index(2) == BRANCHES_ZH.index("卯")
        assert month_palace_branch_index(12) == BRANCHES_ZH.index("丑")

    def test_may_wu_ming_at_zi(self) -> None:
        # Textbook: 五月午時 → 命宮子宮
        assert locate_life_palace(5, hour_branch="午") == 0
        assert BRANCHES_ZH[locate_life_palace(5, hour_branch="午")] == "子"

    def test_may_wu_shen_same_palace(self) -> None:
        # 午時 → 命身同宮
        assert locate_body_palace(5, hour_branch="午") == 0

    def test_mar_wu_ming_at_xu(self) -> None:
        assert BRANCHES_ZH[locate_life_palace(3, hour_branch="午")] == "戌"
        assert BRANCHES_ZH[locate_body_palace(3, hour_branch="午")] == "戌"

    def test_sep_si_ming_si_shen_mao(self) -> None:
        assert BRANCHES_ZH[locate_life_palace(9, hour_branch="巳")] == "巳"
        assert BRANCHES_ZH[locate_body_palace(9, hour_branch="巳")] == "卯"

    def test_jan_zi_ming_shen_yin(self) -> None:
        assert locate_life_palace(1, hour_branch=0) == 2
        assert locate_body_palace(1, hour_branch=0) == 2

    def test_accepts_clock_hour(self) -> None:
        # 09:40 → 巳時
        assert hour_branch_index(9, 40) == BRANCHES_ZH.index("巳")
        ming_clock = locate_life_palace(9, hour=9, minute=40)
        ming_branch = locate_life_palace(9, hour_branch="巳")
        assert ming_clock == ming_branch

    def test_life_body_same_for_zi_and_wu_hours(self) -> None:
        for month in range(1, 13):
            for hour_br in (0, 6):  # 子 / 午
                ming = locate_life_palace(month, hour_branch=hour_br)
                shen = locate_body_palace(month, hour_branch=hour_br)
                assert ming == shen

    @pytest.mark.parametrize("bad_month", [0, 13, -1, 1.5, "九"])
    def test_invalid_lunar_month(self, bad_month: object) -> None:
        with pytest.raises(ZiWeiPalaceError):
            locate_life_palace(bad_month, hour_branch="子")  # type: ignore[arg-type]

    def test_invalid_hour_branch_char(self) -> None:
        with pytest.raises(ZiWeiPalaceError, match="Unknown"):
            locate_life_palace(1, hour_branch="甲")

    def test_missing_hour_input(self) -> None:
        with pytest.raises(ZiWeiPalaceError, match="Provide"):
            locate_life_palace(1)


# ---------------------------------------------------------------------------
# Twelve-palace sequence
# ---------------------------------------------------------------------------


class TestTwelvePalaceLayout:
    """AC: Remaining 11 palaces arranged in classical 逆行 sequence."""

    def test_layout_has_twelve_slots(self) -> None:
        layout = layout_palaces(9, hour_branch="巳")
        assert isinstance(layout, PalaceLayout)
        assert len(layout.palaces) == 12
        assert [p.name_zh for p in layout.palaces] == list(PALACE_NAMES_ZH)

    def test_life_flag_only_on_ming(self) -> None:
        layout = layout_palaces(3, hour_branch="午")
        life_slots = [p for p in layout.palaces if p.is_life]
        assert len(life_slots) == 1
        assert life_slots[0].index == 0
        assert life_slots[0].branch == "戌"

    def test_body_flag_matches_shen_position(self) -> None:
        layout = layout_palaces(9, hour_branch="巳")
        body_slots = [p for p in layout.palaces if p.is_body]
        assert len(body_slots) == 1
        assert body_slots[0].branch == "卯"
        assert body_slots[0].name_zh == "夫妻"  # 卯 is 夫妻 when 命在巳

    def test_reverse_sequence_from_ming(self) -> None:
        layout = layout_palaces(5, hour_branch="午")
        # 命在子: 子亥戌酉申未午巳辰卯寅丑
        assert [p.branch for p in layout.palaces] == list("子亥戌酉申未午巳辰卯寅丑")

    def test_all_branches_unique(self) -> None:
        layout = layout_palaces(8, hour_branch="辰")
        branches = [p.branch_index for p in layout.palaces]
        assert sorted(branches) == list(range(12))

    def test_ming_gong_position_property(self) -> None:
        layout = layout_palaces(9, hour_branch="巳")
        assert layout.ming_gong_position == 5
        assert layout.ming_gong_branch == "巳"
        assert layout.shen_gong_position == 3
        assert layout.life_body_same_palace is False

    def test_branch_to_palace_name(self) -> None:
        layout = layout_palaces(5, hour_branch="午")
        assert branch_to_palace_name(layout, 0) == "命宮"
        assert branch_to_palace_name(layout, BRANCHES_ZH.index("辰")) == "事業"


# ---------------------------------------------------------------------------
# Serialization
# ---------------------------------------------------------------------------


class TestSerialize:
    def test_serialize_keys(self) -> None:
        payload = serialize_palace_layout(layout_palaces(1, hour_branch="子"))
        assert payload["ming_gong_position"] == 2
        assert payload["ming_gong_branch"] == "寅"
        assert payload["shen_gong_position"] == 2
        assert payload["life_body_same_palace"] is True
        assert len(payload["palaces"]) == 12
        assert payload["palaces"][0]["name"] == "命宮"
        assert payload["palaces"][0]["is_life"] is True
        assert "寅上起正月" in payload["algorithm"]
        assert ALGORITHM_SOURCE

    def test_deterministic(self) -> None:
        a = serialize_palace_layout(layout_palaces(10, hour_branch="酉"))
        b = serialize_palace_layout(layout_palaces(10, hour_branch="酉"))
        assert a == b


# ---------------------------------------------------------------------------
# Golden reference charts
# ---------------------------------------------------------------------------


class TestGoldenReferenceCharts:
    """AC: Golden tests vs reference charts."""

    def test_reference_file_exists(self) -> None:
        assert _DATA.is_file()

    def test_reference_palace_order(self) -> None:
        ref = _load_reference()
        assert ref["palace_order"] == list(PALACE_NAMES_ZH)

    def test_all_reference_cases(self) -> None:
        ref = _load_reference()
        assert len(ref["cases"]) >= 10
        for case in ref["cases"]:
            layout = layout_palaces(
                case["lunar_month"],
                hour_branch=case["hour_branch"],
            )
            assert layout.ming_gong_position == case["ming_gong_position"], case["id"]
            assert layout.ming_gong_branch == case["ming_gong_branch"], case["id"]
            assert layout.shen_gong_position == case["shen_gong_position"], case["id"]
            assert layout.shen_gong_branch == case["shen_gong_branch"], case["id"]
            assert (
                BRANCHES_ZH[layout.month_palace_branch_index]
                == case["month_palace_branch"]
            ), case["id"]
            assert [p.branch for p in layout.palaces] == case["palace_branches"], case[
                "id"
            ]
            assert [p.name_zh for p in layout.palaces] == list(PALACE_NAMES_ZH)

    @pytest.mark.parametrize(
        "month,hour_br",
        [(m, h) for m in range(1, 13) for h in range(12)],
    )
    def test_full_month_hour_grid_invariants(self, month: int, hour_br: int) -> None:
        layout = layout_palaces(month, hour_branch=hour_br)
        assert 0 <= layout.ming_gong_position <= 11
        assert 0 <= layout.shen_gong_position <= 11
        assert len({p.branch_index for p in layout.palaces}) == 12
        assert layout.palaces[0].is_life is True
        # Inverse formula consistency
        assert layout.ming_gong_position == (
            layout.month_palace_branch_index - hour_br
        ) % 12
        assert layout.shen_gong_position == (
            layout.month_palace_branch_index + hour_br
        ) % 12


# ---------------------------------------------------------------------------
# Package export
# ---------------------------------------------------------------------------


class TestPackageExport:
    def test_ziwei_package_exports(self) -> None:
        from engine import ziwei

        assert ziwei.locate_life_palace(5, hour_branch="午") == 0
        assert ziwei.PALACE_NAMES_ZH[0] == "命宮"
