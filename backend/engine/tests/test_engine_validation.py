"""NS-21 — Engine validation suite vs reference charts.

Acceptance coverage
-------------------
1. ≥24 full-chart 紫微 snapshots (every star/palace)
2. ≥20 八字 reference cases
3. CI fails on mismatch with clear diff report
4. Process for adding golden cases with domain expert
   (see ``docs/engine/golden-cases.md``; tested via doc presence + regenerate)
"""

from __future__ import annotations

from pathlib import Path

import pytest

from engine.validation import (
    BAZI_MIN_CASES,
    ZIWEI_MIN_SNAPSHOTS,
    DiffEntry,
    assert_matches,
    format_diff_report,
    iter_diffs,
    load_bazi_references,
    load_ziwei_snapshots,
    validate_bazi_case,
    validate_ziwei_snapshot,
)
from engine.validation.snapshot import extract_ziwei_snapshot, normalize_birth_dict
from engine.ziwei.auxiliary_stars import MVP_STARS_ZH
from engine.ziwei.major_stars import MAJOR_STARS_ZH
from engine.ziwei.palaces import PALACE_NAMES_ZH

_REPO_ROOT = Path(__file__).resolve().parents[3]
_GOLDEN_DOC = _REPO_ROOT / "docs" / "engine" / "golden-cases.md"
_SNAPSHOTS_PATH = (
    Path(__file__).resolve().parents[1] / "data" / "ziwei_full_chart_snapshots.json"
)


# ---------------------------------------------------------------------------
# Diff reporter (AC3)
# ---------------------------------------------------------------------------


class TestDiffReporter:
    """Clear path-level diffs for CI logs."""

    def test_nested_mismatch_paths(self) -> None:
        diffs = list(
            iter_diffs(
                {"stars": {"紫微": {"branch_index": 1}}},
                {"stars": {"紫微": {"branch_index": 2}}},
            )
        )
        assert len(diffs) == 1
        assert diffs[0].path == "stars.紫微.branch_index"
        assert diffs[0].expected == 1
        assert diffs[0].actual == 2

    def test_format_report_header(self) -> None:
        report = format_diff_report(
            "alex_hk",
            [DiffEntry("stars.紫微.palace", "命宮", "财帛")],
            system="ziwei",
        )
        assert "VALIDATION MISMATCH [ziwei] alex_hk" in report
        assert "stars.紫微.palace" in report
        assert "expected='命宮'" in report

    def test_assert_matches_raises_with_report(self) -> None:
        with pytest.raises(AssertionError, match="VALIDATION MISMATCH"):
            assert_matches(
                "demo",
                [DiffEntry("year", "甲子", "乙丑")],
                system="bazi",
            )


# ---------------------------------------------------------------------------
# 紫微 full-chart snapshots (AC1)
# ---------------------------------------------------------------------------


class TestZiWeiFullChartSnapshots:
    """≥24 frozen charts covering every star × palace cell."""

    @pytest.fixture(scope="class")
    def doc(self) -> dict:
        return load_ziwei_snapshots()

    def test_minimum_snapshot_count(self, doc: dict) -> None:
        assert len(doc["cases"]) >= ZIWEI_MIN_SNAPSHOTS

    def test_file_exists_and_versioned(self, doc: dict) -> None:
        assert _SNAPSHOTS_PATH.is_file()
        assert doc["version"] == 1
        assert doc["schema"] == "ziwei_full_chart_snapshots"

    def test_each_case_covers_all_palaces_and_mvp_stars(self, doc: dict) -> None:
        required_stars = set(MAJOR_STARS_ZH) | set(MVP_STARS_ZH)
        for case in doc["cases"]:
            expected = case["expected"]
            assert set(expected["palaces"]) == set(PALACE_NAMES_ZH), case["id"]
            assert required_stars <= set(expected["stars"]), case["id"]
            # Every star lists a palace; every palace star appears in stars map.
            for name, star in expected["stars"].items():
                palace = star["palace"]
                assert name in expected["palaces"][palace]["stars"], (
                    f"{case['id']}: {name} missing from palace {palace}"
                )
            for palace_name, slot in expected["palaces"].items():
                for name in slot["stars"]:
                    assert expected["stars"][name]["palace"] == palace_name

    @pytest.mark.parametrize(
        "case",
        load_ziwei_snapshots()["cases"],
        ids=lambda c: c["id"],
    )
    def test_snapshot_matches_engine(self, case: dict) -> None:
        diffs = validate_ziwei_snapshot(case)
        assert_matches(case["id"], diffs, system="ziwei")

    def test_deterministic_double_cast(self, doc: dict) -> None:
        case = doc["cases"][0]
        birth = normalize_birth_dict(case["birth"])
        a = extract_ziwei_snapshot(birth)
        b = extract_ziwei_snapshot(birth)
        assert a == b


# ---------------------------------------------------------------------------
# 八字 reference cases (AC2)
# ---------------------------------------------------------------------------


class TestBaziReferenceValidation:
    """≥20 八字 cases with clear pillar diffs."""

    def test_minimum_case_count(self) -> None:
        assert len(load_bazi_references()) >= BAZI_MIN_CASES

    @pytest.mark.parametrize(
        "ref",
        load_bazi_references(),
        ids=lambda r: r["id"],
    )
    def test_pillars_match_reference(self, ref: dict) -> None:
        diffs = validate_bazi_case(ref)
        assert_matches(ref["id"], diffs, system="bazi")


# ---------------------------------------------------------------------------
# Golden-case process (AC4)
# ---------------------------------------------------------------------------


class TestGoldenCaseProcess:
    """Documented domain-expert workflow must live in-repo."""

    def test_process_doc_exists(self) -> None:
        assert _GOLDEN_DOC.is_file()
        text = _GOLDEN_DOC.read_text(encoding="utf-8")
        assert "domain expert" in text.lower() or "領域專家" in text
        assert "regenerate" in text.lower()
        assert "ziwei_full_chart_snapshots.json" in text
        assert "NS-21" in text

    def test_regenerate_module_importable(self) -> None:
        from engine.validation import regenerate

        assert callable(regenerate.build_document)
        assert callable(regenerate.main)
