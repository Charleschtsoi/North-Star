"""Load goldens and assert engine output with CI-friendly diffs (NS-21)."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from engine.validation.diff import DiffEntry, format_diff_report, iter_diffs
from engine.validation.snapshot import (
    bazi_expected_pillars,
    extract_bazi_actual,
    extract_ziwei_snapshot,
    normalize_birth_dict,
)

_DATA = Path(__file__).resolve().parents[1] / "data"
_ZIWEI_SNAPSHOTS = _DATA / "ziwei_full_chart_snapshots.json"
_BAZI_REFERENCES = _DATA / "bazi_reference_charts.json"

ZIWEI_MIN_SNAPSHOTS = 24
BAZI_MIN_CASES = 20


def load_ziwei_snapshots() -> dict[str, Any]:
    """Load frozen full-chart 紫微 goldens."""
    return json.loads(_ZIWEI_SNAPSHOTS.read_text(encoding="utf-8"))


def load_bazi_references() -> list[dict[str, Any]]:
    """Load NS-09 八字 reference cases (≥20)."""
    return json.loads(_BAZI_REFERENCES.read_text(encoding="utf-8"))


def validate_ziwei_snapshot(case: dict[str, Any]) -> list[DiffEntry]:
    """Compare live engine output to one frozen 紫微 golden."""
    birth = normalize_birth_dict(case["birth"])
    school = case.get("sihua_school") or case["expected"].get(
        "sihua_school", "zhongzhou"
    )
    actual = extract_ziwei_snapshot(birth, school=school)
    expected = case["expected"]
    return list(iter_diffs(expected, actual))


def validate_bazi_case(ref: dict[str, Any]) -> list[DiffEntry]:
    """Compare live 四柱 labels to a reference row."""
    birth = normalize_birth_dict(ref)
    actual = extract_bazi_actual(birth)
    expected = bazi_expected_pillars(ref)
    return list(iter_diffs(expected, actual))


def assert_matches(
    case_id: str,
    diffs: list[DiffEntry],
    *,
    system: str,
) -> None:
    """Fail with a multi-line VALIDATION MISMATCH report when diffs exist."""
    if diffs:
        raise AssertionError(format_diff_report(case_id, diffs, system=system))
