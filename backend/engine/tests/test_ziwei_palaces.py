"""Unit tests for 紫微 命宮/身宮 + 十二宮 layout (NS-13) + lunar matrix (NS-56).

Acceptance coverage
-------------------
NS-13:
1. 命宮 from lunar birth month + 時辰
2. 身宮 from lunar birth month + 時辰
3. Remaining 11 palaces arranged in sequence
4. Palace labels: 命宮、兄弟、夫妻、子女、財帛、疾厄、遷移、交友、事業、田宅、福德、父母
5. Golden tests vs reference charts

NS-56:
1. Accurately converts TST → Lunar date (閏月-safe)
2. Anchors Destiny Palace (命宮) index 0–11
3. Populates remaining 11 life domains in correct sequence (兄弟…父母)
4. Writes ming_gong_position on charts
5. Golden tests vs reference 排盤 apps
"""

from __future__ import annotations

import json
from datetime import date, datetime
from pathlib import Path

import pytest

from engine.calendar.stem_branch import BRANCHES_ZH, hour_branch_index
from engine.ziwei.palaces import (
    ALGORITHM_SOURCE,
    PALACE_DOMAIN_KEYS,
    PALACE_NAMES_ZH,
    LunarMatrixError,
    Palace,
    PalaceLayout,
    ZiWeiPalaceError,
    branch_to_palace_name,
    build_lunar_matrix_from_tst,
    charts_fields_from_matrix,
    layout_palaces,
    locate_body_palace,
    locate_life_palace,
    month_palace_branch_index,
    palace_names_catalog,
    serialize_lunar_matrix,
    serialize_palace_layout,
    to_chart_json_ziwei_palaces,
    tst_to_lunar,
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


# ---------------------------------------------------------------------------
# NS-56 — Lunar matrix: TST → 農曆 → Destiny Palace
# ---------------------------------------------------------------------------


class TestPalaceEnum:
    """AC (tech): Palace enum + product domain labels for UI/LLM."""

    def test_twelve_palaces_ordered(self) -> None:
        ordered = Palace.ordered()
        assert len(ordered) == 12
        assert [p.name_zh for p in ordered] == list(PALACE_NAMES_ZH)
        assert [p.domain for p in ordered] == list(PALACE_DOMAIN_KEYS)

    def test_career_domain_key(self) -> None:
        assert Palace.SHIYE.index == 8
        assert Palace.SHIYE.name_zh == "事業"
        assert Palace.SHIYE.domain == "career_public_work"

    def test_from_index(self) -> None:
        assert Palace.from_index(0) is Palace.MING
        with pytest.raises(ZiWeiPalaceError):
            Palace.from_index(12)


class TestTstToLunar:
    """AC: Accurately converts TST → Lunar date (閏月-safe)."""

    def test_jordan_singapore_tst(self) -> None:
        # Jordan Matrix fixture: TST 1988-11-03 09:18 → 農曆1988年九月廿四
        lunar = tst_to_lunar(datetime(1988, 11, 3, 9, 18))
        assert (lunar.year, lunar.month, lunar.day, lunar.is_leap) == (
            1988,
            9,
            24,
            False,
        )
        assert "閏" not in lunar.traditional_label()
        assert "九月廿四" in lunar.traditional_label()

    def test_leap_month_preserved(self) -> None:
        # 2020-05-23 TST date → 閏四月初一
        lunar = tst_to_lunar(datetime(2020, 5, 23, 12, 0))
        assert lunar.is_leap is True
        assert lunar.month == 4
        assert lunar.day == 1
        assert "閏四月" in lunar.traditional_label()

    def test_non_leap_same_month_number(self) -> None:
        lunar = tst_to_lunar(date(2020, 4, 23))
        assert lunar.is_leap is False
        assert lunar.month == 4

    def test_out_of_range_raises(self) -> None:
        with pytest.raises(LunarMatrixError):
            tst_to_lunar(datetime(1899, 1, 1, 0, 0))


class TestLunarMatrixFromTst:
    """AC: Anchors 命宮 0–11; populates 兄弟…父母; writes ming_gong_position."""

    def test_jordan_anchors_destiny_palace(self) -> None:
        matrix = build_lunar_matrix_from_tst(datetime(1988, 11, 3, 9, 18))
        assert matrix.shichen == "巳"
        assert 0 <= matrix.ming_gong_position <= 11
        assert matrix.ming_gong_position == 5  # 巳
        assert matrix.layout.ming_gong_branch == "巳"
        assert matrix.shen_gong_position == 3  # 卯
        assert [p.name_zh for p in matrix.layout.palaces] == list(PALACE_NAMES_ZH)
        # Remaining domains after 命宮 start with 兄弟…
        assert matrix.layout.palaces[1].name_zh == "兄弟"
        assert matrix.layout.palaces[-1].name_zh == "父母"

    def test_leap_month_uses_numeric_month_for_anming(self) -> None:
        # 閏四月 and 四月 share month=4 → same 安命 when 時辰 matches
        leap = build_lunar_matrix_from_tst(
            datetime(2020, 5, 23, 12, 0), hour_branch="午"
        )
        non_leap = build_lunar_matrix_from_tst(
            datetime(2020, 4, 23, 12, 0), hour_branch="午"
        )
        assert leap.lunar.is_leap is True
        assert non_leap.lunar.is_leap is False
        assert leap.lunar.month == non_leap.lunar.month == 4
        assert leap.ming_gong_position == non_leap.ming_gong_position
        assert [p.branch for p in leap.layout.palaces] == [
            p.branch for p in non_leap.layout.palaces
        ]

    def test_writes_ming_gong_position_on_charts_fields(self) -> None:
        matrix = build_lunar_matrix_from_tst(datetime(1988, 11, 3, 9, 18))
        fields = charts_fields_from_matrix(matrix)
        assert fields == {"ming_gong_position": matrix.ming_gong_position}
        assert isinstance(fields["ming_gong_position"], int)
        assert 0 <= fields["ming_gong_position"] <= 11

    def test_chart_json_ziwei_palace_fragment(self) -> None:
        matrix = build_lunar_matrix_from_tst(datetime(1988, 11, 3, 9, 18))
        ziwei = to_chart_json_ziwei_palaces(matrix)
        assert ziwei["ming_gong_position"] == 5
        assert ziwei["lunar"]["is_leap"] is False
        assert len(ziwei["palaces"]) == 12
        assert ziwei["palaces"][0]["name"] == "命宮"
        assert ziwei["palaces"][0]["domain"] == "self_destiny"
        assert ziwei["palaces"][8]["name"] == "事業"
        assert ziwei["layout"]["hour_branch"] == "巳"

    def test_serialize_includes_palace_enum(self) -> None:
        matrix = build_lunar_matrix_from_tst(datetime(1990, 1, 1, 0, 30))
        payload = serialize_lunar_matrix(matrix)
        assert payload["schema"] == "ziwei_lunar_matrix"
        assert payload["calendar"] == "lunar_shichen"
        assert len(payload["palace_enum"]) == 12
        assert payload["palace_enum"][8]["domain"] == "career_public_work"
        assert "NS-56" in payload["algorithm"]

    def test_deterministic(self) -> None:
        tst = datetime(2000, 6, 15, 14, 20)
        a = serialize_lunar_matrix(build_lunar_matrix_from_tst(tst))
        b = serialize_lunar_matrix(build_lunar_matrix_from_tst(tst))
        assert a == b

    def test_rejects_non_datetime(self) -> None:
        with pytest.raises(LunarMatrixError, match="datetime"):
            build_lunar_matrix_from_tst(date(1988, 11, 3))  # type: ignore[arg-type]


class TestNs56GoldenReferenceApps:
    """AC: Golden tests vs reference 排盤 apps (lunar month + 時辰 tables)."""

    def test_reference_cases_via_lunar_month_path(self) -> None:
        ref = _load_reference()
        assert len(ref["cases"]) >= 10
        for case in ref["cases"]:
            # Simulate TST already reduced to lunar month + 時辰 (排盤 apps).
            layout = layout_palaces(
                case["lunar_month"],
                hour_branch=case["hour_branch"],
            )
            assert layout.ming_gong_position == case["ming_gong_position"], case["id"]
            assert [p.name_zh for p in layout.palaces] == list(PALACE_NAMES_ZH)

    def test_tst_path_matches_direct_layout_for_known_solar(self) -> None:
        # Known solar→lunar pairs; 時辰 from clock must match layout_palaces.
        cases = [
            # (TST datetime, expected lunar month, hour_branch)
            (datetime(1988, 11, 3, 9, 18), 9, "巳"),
            (datetime(2020, 5, 23, 11, 30), 4, "午"),  # 閏四月, 午時
            (datetime(2024, 2, 10, 0, 30), 1, "子"),  # 春節
        ]
        for tst, month, hour_br in cases:
            matrix = build_lunar_matrix_from_tst(tst)
            assert matrix.lunar.month == month
            direct = layout_palaces(month, hour_branch=hour_br)
            assert matrix.ming_gong_position == direct.ming_gong_position
            assert matrix.shichen == hour_br
            assert [p.branch for p in matrix.layout.palaces] == [
                p.branch for p in direct.palaces
            ]

    def test_may_wu_textbook_via_matrix_hour_override(self) -> None:
        # Textbook 五月午時 → 命宮子 — feed any TST date in a 五月 window.
        # 2024-06-06 ≈ 農曆五月 (verify), force hour 午.
        lunar = tst_to_lunar(datetime(2024, 6, 16, 12, 0))
        assert lunar.month == 5
        matrix = build_lunar_matrix_from_tst(
            datetime(2024, 6, 16, 12, 0), hour_branch="午"
        )
        assert matrix.ming_gong_position == 0
        assert matrix.layout.ming_gong_branch == "子"
