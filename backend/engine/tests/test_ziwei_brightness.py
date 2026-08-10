"""Unit tests for 紫微 星曜亮度 lookup (NS-18).

Acceptance coverage
-------------------
1. Brightness for 14 majors × 12 palaces
2. Levels: 廟/旺/得/利/平/不/陷
3. Included in chart serialization
4. Table data versioned + tested
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from engine.calendar.stem_branch import BRANCHES_ZH
from engine.ziwei.brightness import (
    ALGORITHM_SOURCE,
    BRIGHTNESS_LEVEL_ZH,
    BRIGHTNESS_LEVELS,
    BRIGHTNESS_RANK,
    BRIGHTNESS_TABLE_ZI,
    TABLE_VERSION,
    ZiWeiBrightnessError,
    annotate_major_stars,
    brightness_levels_catalog,
    brightness_table,
    lookup_brightness,
    serialize_brightness,
    tag_stars_with_brightness,
)
from engine.ziwei.major_stars import MAJOR_STAR_IDS, MAJOR_STARS_ZH, place_major_stars

_DATA = Path(__file__).resolve().parents[1] / "data" / "ziwei_brightness_reference.json"


def _load_reference() -> dict:
    return json.loads(_DATA.read_text(encoding="utf-8"))


# ---------------------------------------------------------------------------
# AC1: Brightness for 14 majors × 12 palaces
# ---------------------------------------------------------------------------


class TestFourteenByTwelve:
    """AC: Brightness for 14 majors × 12 palaces."""

    def test_table_covers_all_majors_and_branches(self) -> None:
        table = brightness_table()
        assert list(table.keys()) == list(MAJOR_STARS_ZH)
        for name in MAJOR_STARS_ZH:
            assert list(table[name].keys()) == list(BRANCHES_ZH)
            assert len(BRIGHTNESS_TABLE_ZI[name]) == 12

    def test_lookup_all_168_cells_match_fixture(self) -> None:
        ref = _load_reference()["table_by_star_zi"]
        for name in MAJOR_STARS_ZH:
            for i, branch in enumerate(BRANCHES_ZH):
                bright = lookup_brightness(name, i)
                assert bright.level_zh == ref[name][branch]
                assert bright.branch == branch
                assert bright.star_id == MAJOR_STAR_IDS[name]

    def test_branch_character_and_index_agree(self) -> None:
        for i, branch in enumerate(BRANCHES_ZH):
            a = lookup_brightness("紫微", i)
            b = lookup_brightness("紫微", branch)
            assert a == b

    def test_star_id_lookup(self) -> None:
        bright = lookup_brightness("zi_wei", "午")
        assert bright.star_name_zh == "紫微"
        assert bright.level_zh == "廟"

    def test_annotate_placed_chart(self) -> None:
        majors = place_major_stars(bureau_number=3, lunar_day=15)
        chart = annotate_major_stars(majors)
        assert len(chart.stars) == 14
        for name in MAJOR_STARS_ZH:
            placed = majors.stars[name]
            bright = chart.stars[name]
            assert bright.branch_index == placed.branch_index
            assert bright.level_zh == lookup_brightness(
                name, placed.branch_index
            ).level_zh


# ---------------------------------------------------------------------------
# AC2: Levels 廟/旺/得/利/平/不/陷
# ---------------------------------------------------------------------------


class TestSevenLevels:
    """AC: Levels 廟/旺/得/利/平/不/陷."""

    def test_level_catalog_order_and_zh(self) -> None:
        catalog = brightness_levels_catalog()
        assert [c["level"] for c in catalog] == list(BRIGHTNESS_LEVELS)
        assert [c["level_zh"] for c in catalog] == [
            "廟",
            "旺",
            "得",
            "利",
            "平",
            "不",
            "陷",
        ]
        assert BRIGHTNESS_RANK["miao"] > BRIGHTNESS_RANK["xian"]

    def test_every_level_appears_in_table(self) -> None:
        seen = {BRIGHTNESS_TABLE_ZI[n][i] for n in MAJOR_STARS_ZH for i in range(12)}
        assert seen == set(BRIGHTNESS_LEVELS)

    def test_spot_checks_from_fixture(self) -> None:
        for sc in _load_reference()["spot_checks"]:
            bright = lookup_brightness(sc["star"], sc["branch"])
            assert bright.level_zh == sc["level_zh"], sc

    def test_invalid_star_or_branch_raises(self) -> None:
        with pytest.raises(ZiWeiBrightnessError):
            lookup_brightness("文昌", "子")
        with pytest.raises(ZiWeiBrightnessError):
            lookup_brightness("紫微", "乾")
        with pytest.raises(ZiWeiBrightnessError):
            lookup_brightness("紫微", 12)


# ---------------------------------------------------------------------------
# AC3: Included in chart serialization
# ---------------------------------------------------------------------------


class TestChartSerialization:
    """AC: Included in chart serialization."""

    def test_serialize_shape(self) -> None:
        majors = place_major_stars(5, 1)
        chart = annotate_major_stars(majors)
        payload = serialize_brightness(chart)
        assert payload["algorithm"] == ALGORITHM_SOURCE
        assert payload["table_version"] == TABLE_VERSION
        assert len(payload["stars"]) == 14
        assert len(payload["by_star_id"]) == 14
        assert len(payload["levels"]) == 7
        for row in payload["stars"]:
            assert set(row) >= {
                "star_id",
                "star_name_zh",
                "branch_index",
                "branch",
                "level",
                "level_zh",
                "rank",
            }
            assert row["level_zh"] == BRIGHTNESS_LEVEL_ZH[row["level"]]

    def test_tag_major_star_rows(self) -> None:
        majors = place_major_stars(4, 22)
        rows = [
            {
                "id": majors.stars[name].star_id,
                "name_zh": name,
                "branch_index": majors.stars[name].branch_index,
            }
            for name in MAJOR_STARS_ZH
        ]
        tagged = tag_stars_with_brightness(rows)
        assert all(t["brightness"] is not None for t in tagged)
        assert all(t["brightness"]["table_version"] == TABLE_VERSION for t in tagged)
        # Aux / unknown → null
        mixed = tag_stars_with_brightness(
            [{"id": "wen_chang", "name_zh": "文昌", "branch_index": 0}]
        )
        assert mixed[0]["brightness"] is None


# ---------------------------------------------------------------------------
# AC4: Table data versioned + tested
# ---------------------------------------------------------------------------


class TestVersionedTable:
    """AC: Table data versioned + tested."""

    def test_fixture_version_matches_module(self) -> None:
        ref = _load_reference()
        assert ref["version"] == TABLE_VERSION
        assert ref["story"] == "NS-18"
        assert ref["version"] >= 1

    def test_yin_source_rotation_consistent(self) -> None:
        """寅-first source row rotated to 子-first matches lookup."""
        ref = _load_reference()
        yin_order = ref["branch_order_yin_source"]
        assert yin_order[0] == "寅" and yin_order[-1] == "丑"
        for name in MAJOR_STARS_ZH:
            yin_row = ref["table_by_star_yin_source"][name]
            for i, branch in enumerate(BRANCHES_ZH):
                # 子-first index i ↔ 寅-first index (i + 10) % 12
                yin_branch = yin_order[(i + 10) % 12]
                assert yin_row[yin_branch] == ref["table_by_star_zi"][name][branch]

    def test_deterministic_same_inputs(self) -> None:
        a = serialize_brightness(annotate_major_stars(place_major_stars(2, 8)))
        b = serialize_brightness(annotate_major_stars(place_major_stars(2, 8)))
        assert a == b
