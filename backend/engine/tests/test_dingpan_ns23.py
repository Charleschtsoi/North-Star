"""Unit tests for 定盤輔助 adjacent 時辰 comparison (NS-23).

Acceptance coverage
-------------------
1. Show current + adjacent 時辰 variants
2. Highlight what changes (命宮 / key stars)
3. User can confirm selected chart (hour/minute from chosen variant)
4. Payload re-usable from Profile (same birth → same variants)
"""

from __future__ import annotations

import pytest

from engine.bazi.chart import BirthInput, CalendarKind, Gender
from engine.calendar.stem_branch import BRANCHES_ZH, hour_branch_index
from engine.ziwei.dingpan import (
    ALGORITHM_SOURCE,
    SHICHEN_REPRESENTATIVE_HOURS,
    DingpanError,
    adjacent_shichen_indices,
    compare_adjacent_shichen,
    representative_hour_for_shichen,
)


def _hk_birth(*, hour: int = 12, minute: int = 0) -> BirthInput:
    return BirthInput(
        calendar=CalendarKind.SOLAR,
        year=1990,
        month=5,
        day=15,
        hour=hour,
        minute=minute,
        gender=Gender.FEMALE,
        latitude=22.3193,
        longitude=114.1694,
        timezone_name="Asia/Hong_Kong",
    )


class TestAdjacentShichen:
    def test_wraps_around_zi_and_hai(self) -> None:
        assert adjacent_shichen_indices(0) == (11, 0, 1)
        assert adjacent_shichen_indices(11) == (10, 11, 0)
        assert adjacent_shichen_indices(6) == (5, 6, 7)

    def test_rejects_out_of_range(self) -> None:
        with pytest.raises(DingpanError):
            adjacent_shichen_indices(12)
        with pytest.raises(DingpanError):
            adjacent_shichen_indices(-1)

    def test_representative_hours_match_ios_shichen(self) -> None:
        assert len(SHICHEN_REPRESENTATIVE_HOURS) == 12
        assert SHICHEN_REPRESENTATIVE_HOURS[0] == 23  # 子
        assert SHICHEN_REPRESENTATIVE_HOURS[6] == 11  # 午
        assert representative_hour_for_shichen(7) == 13  # 未


class TestCompareAdjacentShichen:
    """AC: current + adjacent variants with 命宮 / star highlights."""

    def test_returns_three_variants_centered_on_current(self) -> None:
        payload = compare_adjacent_shichen(_hk_birth(hour=12))
        assert payload["schema"] == "dingpan_assist"
        assert payload["version"] == 1
        assert ALGORITHM_SOURCE in payload["algorithm"]
        variants = payload["variants"]
        assert len(variants) == 3
        assert [v["offset"] for v in variants] == [-1, 0, 1]
        assert variants[1]["is_current"] is True
        assert variants[0]["is_current"] is False
        center = hour_branch_index(12, 0)
        assert payload["center_shichen_index"] == center
        assert payload["center_shichen_branch"] == BRANCHES_ZH[center]
        assert variants[1]["shichen_branch"] == BRANCHES_ZH[center]
        assert variants[0]["shichen_branch"] == BRANCHES_ZH[(center - 1) % 12]
        assert variants[2]["shichen_branch"] == BRANCHES_ZH[(center + 1) % 12]

    def test_highlights_ming_gong_or_star_changes_vs_current(self) -> None:
        payload = compare_adjacent_shichen(_hk_birth(hour=14, minute=0))
        current = payload["variants"][1]
        assert current["changes"]["ming_gong_changed"] is False
        assert current["changes"]["ming_stars_changed"] is False
        assert current["ming_gong_branch"]
        assert isinstance(current["ming_gong_stars"], list)

        neighbors = [payload["variants"][0], payload["variants"][2]]
        # At least one neighbor should differ in 命宮 branch or 命宮主星
        # for a typical mid-day birth (時辰 shift relocates 命宮).
        changed = any(
            n["changes"]["ming_gong_changed"] or n["changes"]["ming_stars_changed"]
            for n in neighbors
        )
        assert changed, "expected adjacent 時辰 to alter 命宮 or 命宮主星"
        for n in neighbors:
            if n["changes"]["ming_gong_changed"]:
                assert n["ming_gong_branch"] != current["ming_gong_branch"]
            if n["changes"]["ming_stars_changed"]:
                assert set(n["ming_gong_stars"]) != set(current["ming_gong_stars"])
                added = set(n["changes"]["ming_stars_added"])
                removed = set(n["changes"]["ming_stars_removed"])
                assert added or removed

    def test_confirm_selection_exposes_hour_minute(self) -> None:
        """AC: user can confirm selected chart — variants carry clock fields."""
        payload = compare_adjacent_shichen(_hk_birth(hour=11, minute=20))
        current = payload["variants"][1]
        assert current["hour"] == 11
        assert current["minute"] == 20
        prev_v = payload["variants"][0]
        next_v = payload["variants"][2]
        assert prev_v["minute"] == 0
        assert next_v["minute"] == 0
        assert 0 <= prev_v["hour"] <= 23
        assert 0 <= next_v["hour"] <= 23
        # Confirming a neighbor means adopting its hour/minute for birth.
        confirmed = next_v
        assert confirmed["shichen_index"] == (current["shichen_index"] + 1) % 12

    def test_profile_reentry_deterministic(self) -> None:
        """AC: re-accessible from Profile — same birth → identical payload."""
        birth = _hk_birth(hour=9, minute=0)
        a = compare_adjacent_shichen(birth)
        b = compare_adjacent_shichen(birth)
        assert a == b

    def test_wraps_zi_shichen_neighbors(self) -> None:
        payload = compare_adjacent_shichen(_hk_birth(hour=23, minute=30))
        assert payload["center_shichen_branch"] == "子"
        assert [v["shichen_branch"] for v in payload["variants"]] == ["亥", "子", "丑"]
