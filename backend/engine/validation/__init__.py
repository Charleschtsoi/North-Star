"""Engine validation suite against frozen reference charts (NS-21).

Provides:
- Structured deep-diff reporting for CI failures
- Full 紫微 chart snapshots (every star × palace)
- 八字 reference case validation helpers
"""

from engine.validation.diff import DiffEntry, format_diff_report, iter_diffs
from engine.validation.snapshot import (
    bazi_expected_pillars,
    extract_bazi_actual,
    extract_ziwei_snapshot,
    normalize_birth_dict,
)
from engine.validation.suite import (
    BAZI_MIN_CASES,
    ZIWEI_MIN_SNAPSHOTS,
    assert_matches,
    load_bazi_references,
    load_ziwei_snapshots,
    validate_bazi_case,
    validate_ziwei_snapshot,
)

__all__ = [
    "BAZI_MIN_CASES",
    "ZIWEI_MIN_SNAPSHOTS",
    "DiffEntry",
    "assert_matches",
    "bazi_expected_pillars",
    "extract_bazi_actual",
    "extract_ziwei_snapshot",
    "format_diff_report",
    "iter_diffs",
    "load_bazi_references",
    "load_ziwei_snapshots",
    "normalize_birth_dict",
    "validate_bazi_case",
    "validate_ziwei_snapshot",
]
