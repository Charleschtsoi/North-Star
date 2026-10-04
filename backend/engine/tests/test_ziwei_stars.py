"""Unit tests for ZWDS Star Distribution Engine (NS-57).

Acceptance coverage
-------------------
1. Major + minor stars distributed from lunar parameters
2. JSON details all 12 palaces and occupying stars (id, class, brightness, tags)
3. Includes malefics used in alerts (地劫, 地空, etc.)
4. Deterministic: same inputs → identical JSON
5. ≥24 full-chart snapshot tests
"""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from engine.bazi.chart import BirthInput, CalendarKind, Gender
from engine.validation.snapshot import normalize_birth_dict
from engine.ziwei.auxiliary_stars import (
    MALEFIC_STARS_ZH,
    MVP_STARS_ZH,
    PHASE2_MISC_STARS_ZH,
)
from engine.ziwei.major_stars import MAJOR_STARS_ZH
from engine.ziwei.palaces import PALACE_NAMES_ZH
from engine.ziwei.stars import (
    ALERT_MALEFICS_ZH,
    ALGORITHM_SOURCE,
    STAR_DISTRIBUTION_SCHEMA,
    ZiWeiStarDistributionError,
    distribute_stars,
    distribute_stars_from_birth,
    malefics_in_domains,
    serialize_star_distribution,
    star_catalog,
    stars_by_palace,
    to_chart_json_ziwei_stars,
)

_SNAPSHOTS = (
    Path(__file__).resolve().parents[1] / "data" / "ziwei_full_chart_snapshots.json"
)


def _load_snapshots() -> dict:
    return json.loads(_SNAPSHOTS.read_text(encoding="utf-8"))


def _mvp_star_names(payload: dict) -> dict[str, list[str]]:
    """Extract MVP star names per palace (exclude Phase-2 misc)."""
    mvp = set(MAJOR_STARS_ZH) | set(MVP_STARS_ZH)
    out: dict[str, list[str]] = {}
    for palace in payload["palaces"]:
        names = sorted(
            s["name_zh"] for s in palace["stars"] if s["name_zh"] in mvp
        )
        out[palace["name"]] = names
    return out


# ---------------------------------------------------------------------------
# Catalog / shape
# ---------------------------------------------------------------------------


class TestStarCatalog:
    def test_algorithm_mentions_ns57_pipeline(self) -> None:
        assert "NS-57" in ALGORITHM_SOURCE
        assert "地劫" in ALGORITHM_SOURCE or "輔煞" in ALGORITHM_SOURCE

    def test_alert_malefics_include_dijie_dikong(self) -> None:
        assert "地劫" in ALERT_MALEFICS_ZH
        assert "地空" in ALERT_MALEFICS_ZH
        for name in ALERT_MALEFICS_ZH:
            assert name in MALEFIC_STARS_ZH

    def test_star_catalog_lists_phase2(self) -> None:
        catalog = star_catalog()
        assert catalog["majors"] == list(MAJOR_STARS_ZH)
        assert set(catalog["phase2_misc"]) == set(PHASE2_MISC_STARS_ZH)


# ---------------------------------------------------------------------------
# AC1: Major + minor from lunar parameters
# ---------------------------------------------------------------------------


class TestDistributeFromLunar:
    """AC: Major + minor stars distributed from lunar parameters."""

    def test_places_fourteen_majors(self) -> None:
        dist = distribute_stars(
            lunar_month=6,
            lunar_day=19,
            hour_branch="未",
            year_stem="壬",
            year_branch="申",
        )
        major_names = {s.name_zh for s in dist.stars if s.star_class == "major"}
        assert major_names == set(MAJOR_STARS_ZH)

    def test_places_mvp_aux_and_malefics(self) -> None:
        dist = distribute_stars(
            lunar_month=6,
            lunar_day=19,
            hour_branch="未",
            year_stem="壬",
            year_branch="申",
        )
        names = {s.name_zh for s in dist.stars}
        for name in MVP_STARS_ZH:
            assert name in names

    def test_places_phase2_misc(self) -> None:
        dist = distribute_stars(
            lunar_month=9,
            lunar_day=24,
            hour_branch="巳",
            year_stem="戊",
            year_branch="辰",
        )
        misc = {s.name_zh for s in dist.stars if s.star_class == "misc"}
        assert misc == set(PHASE2_MISC_STARS_ZH)
        assert len(dist.stars) == 14 + 12 + 26  # majors + MVP + misc

    def test_include_misc_false_skips_phase2(self) -> None:
        dist = distribute_stars(
            lunar_month=6,
            lunar_day=19,
            hour_branch=7,
            year_stem=8,
            year_branch=8,
            include_misc=False,
        )
        assert all(s.star_class != "misc" for s in dist.stars)
        assert len(dist.stars) == 26

    def test_invalid_lunar_month_raises(self) -> None:
        with pytest.raises(ZiWeiStarDistributionError):
            distribute_stars(
                lunar_month=0,
                lunar_day=1,
                hour_branch=0,
                year_stem=0,
                year_branch=0,
            )


# ---------------------------------------------------------------------------
# AC2: JSON — 12 palaces with id / class / brightness / tags
# ---------------------------------------------------------------------------


class TestPalaceJsonShape:
    """AC: JSON details all 12 palaces and occupying stars."""

    def test_twelve_palaces_in_order(self) -> None:
        dist = distribute_stars(
            lunar_month=6,
            lunar_day=19,
            hour_branch="未",
            year_stem="壬",
            year_branch="申",
        )
        payload = serialize_star_distribution(dist)
        assert payload["schema"] == STAR_DISTRIBUTION_SCHEMA
        assert [p["name"] for p in payload["palaces"]] == list(PALACE_NAMES_ZH)

    def test_star_nodes_have_required_fields(self) -> None:
        dist = distribute_stars(
            lunar_month=6,
            lunar_day=19,
            hour_branch="未",
            year_stem="壬",
            year_branch="申",
        )
        payload = serialize_star_distribution(dist)
        required = {"id", "class", "brightness", "tags", "name_zh"}
        seen = 0
        for palace in payload["palaces"]:
            for star in palace["stars"]:
                assert required.issubset(star.keys())
                assert isinstance(star["id"], str) and star["id"]
                assert star["class"] in ("major", "auxiliary", "malefic", "misc")
                assert isinstance(star["tags"], list)
                seen += 1
        assert seen == len(dist.stars)

    def test_majors_have_brightness_levels(self) -> None:
        dist = distribute_stars(
            lunar_month=6,
            lunar_day=19,
            hour_branch="未",
            year_stem="壬",
            year_branch="申",
        )
        payload = serialize_star_distribution(dist)
        majors = [
            s
            for p in payload["palaces"]
            for s in p["stars"]
            if s["class"] == "major"
        ]
        assert len(majors) == 14
        for star in majors:
            assert star["brightness"] is not None
            assert "level" in star["brightness"]
            assert "level_zh" in star["brightness"]

    def test_to_chart_json_ziwei_stars_fragment(self) -> None:
        dist = distribute_stars(
            lunar_month=9,
            lunar_day=24,
            hour_branch="巳",
            year_stem="戊",
            year_branch="辰",
        )
        fragment = to_chart_json_ziwei_stars(dist)
        assert fragment["schema"] == "ziwei_stars"
        assert "palaces" in fragment
        assert len(fragment["palaces"]) == 12
        assert "malefics_by_domain" in fragment


# ---------------------------------------------------------------------------
# AC3: Malefics for alerts (地劫, 地空, …)
# ---------------------------------------------------------------------------


class TestAlertMalefics:
    """AC: Includes malefics used in alerts (地劫, 地空, etc.)."""

    def test_all_alert_malefics_present(self) -> None:
        dist = distribute_stars(
            lunar_month=9,
            lunar_day=24,
            hour_branch="巳",
            year_stem="戊",
            year_branch="辰",
        )
        names = {s.name_zh for s in dist.stars}
        for name in ALERT_MALEFICS_ZH:
            assert name in names

    def test_dijie_has_volatility_tags(self) -> None:
        dist = distribute_stars(
            lunar_month=9,
            lunar_day=24,
            hour_branch="巳",
            year_stem="戊",
            year_branch="辰",
        )
        dijie = next(s for s in dist.stars if s.name_zh == "地劫")
        assert dijie.star_class == "malefic"
        assert "wealth_breaking" in dijie.tags
        assert "structure_rupture" in dijie.tags
        assert "volatility" in dijie.tags

    def test_malefics_by_domain_maps_palaces(self) -> None:
        dist = distribute_stars(
            lunar_month=9,
            lunar_day=24,
            hour_branch="巳",
            year_stem="戊",
            year_branch="辰",
        )
        by_domain = malefics_in_domains(dist)
        assert by_domain  # at least one domain hosts a malefic
        flat = {s["name_zh"] for rows in by_domain.values() for s in rows}
        assert "地劫" in flat
        assert "地空" in flat

    def test_jordan_narrative_exposes_dijie_domain(self) -> None:
        """Jordan Singapore birth — 地劫 lands in a named domain for NS-58."""
        birth = BirthInput(
            calendar=CalendarKind.SOLAR,
            year=1988,
            month=11,
            day=3,
            hour=9,
            minute=18,
            gender=Gender.MALE,
            latitude=1.3521,
            longitude=103.8198,
            timezone_name="Asia/Singapore",
        )
        dist = distribute_stars_from_birth(birth)
        by_palace = stars_by_palace(dist)
        dijie_palace = next(
            name
            for name, stars in by_palace.items()
            if any(s.name_zh == "地劫" for s in stars)
        )
        assert dijie_palace in PALACE_NAMES_ZH
        payload = serialize_star_distribution(dist)
        assert any(
            s["name_zh"] == "地劫"
            for rows in payload["malefics_by_domain"].values()
            for s in rows
        )


# ---------------------------------------------------------------------------
# AC4: Determinism
# ---------------------------------------------------------------------------


class TestDeterminism:
    """AC: Deterministic — same inputs → identical JSON."""

    def test_serialize_stable(self) -> None:
        kwargs = dict(
            lunar_month=6,
            lunar_day=19,
            hour_branch="未",
            year_stem="壬",
            year_branch="申",
        )
        a = serialize_star_distribution(distribute_stars(**kwargs))
        b = serialize_star_distribution(distribute_stars(**kwargs))
        assert a == b

    def test_birth_path_stable(self) -> None:
        birth = BirthInput(
            calendar=CalendarKind.SOLAR,
            year=1992,
            month=7,
            day=18,
            hour=14,
            minute=5,
            gender=Gender.MALE,
            latitude=22.3193,
            longitude=114.1694,
            timezone_name="Asia/Hong_Kong",
        )
        a = serialize_star_distribution(distribute_stars_from_birth(birth))
        b = serialize_star_distribution(distribute_stars_from_birth(birth))
        assert a == b


# ---------------------------------------------------------------------------
# AC5: ≥24 full-chart snapshot tests
# ---------------------------------------------------------------------------


class TestFullChartSnapshots:
    """AC: ≥24 full-chart snapshot tests (reuse NS-21 goldens for MVP set)."""

    def test_snapshot_file_has_at_least_24(self) -> None:
        doc = _load_snapshots()
        assert len(doc["cases"]) >= 24

    @pytest.mark.parametrize(
        "case",
        _load_snapshots()["cases"],
        ids=lambda c: c["id"],
    )
    def test_snapshot_mvp_stars_match_golden(self, case: dict) -> None:
        birth = normalize_birth_dict(case["birth"])
        dist = distribute_stars_from_birth(birth, include_misc=True)
        payload = serialize_star_distribution(dist)

        # Palace anchors
        assert payload["ming_gong_position"] == case["expected"]["ming_gong_position"]
        assert payload["zi_wei_position"] == case["expected"]["zi_wei_position"]
        assert payload["wuxing_ju"]["number"] == case["expected"]["wuxing_ju_number"]

        # MVP star placement per palace matches golden (ignore Phase-2 misc)
        actual = _mvp_star_names(payload)
        for palace_name, expected_slot in case["expected"]["palaces"].items():
            assert actual[palace_name] == sorted(expected_slot["stars"]), (
                f"{case['id']} {palace_name}: "
                f"{actual[palace_name]} != {sorted(expected_slot['stars'])}"
            )

        # Alert malefics always present somewhere
        all_names = {
            s["name_zh"] for p in payload["palaces"] for s in p["stars"]
        }
        for name in ("地劫", "地空"):
            assert name in all_names

        # Star node shape on every palace
        for palace in payload["palaces"]:
            for star in palace["stars"]:
                assert "id" in star and "class" in star
                assert "brightness" in star and "tags" in star
