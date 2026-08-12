"""Structured deep-diff for engine golden comparisons (NS-21).

CI must fail on mismatch with a clear path-level report so domain experts
and engineers can see exactly which star/palace/pillar drifted.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Iterator


@dataclass(frozen=True, slots=True)
class DiffEntry:
    """One mismatched leaf in a nested expected vs actual structure."""

    path: str
    expected: Any
    actual: Any

    def format_line(self) -> str:
        return f"  {self.path}: expected={self.expected!r} actual={self.actual!r}"


def _is_mapping(value: Any) -> bool:
    return isinstance(value, dict)


def _is_sequence(value: Any) -> bool:
    return isinstance(value, (list, tuple))


def iter_diffs(
    expected: Any,
    actual: Any,
    *,
    path: str = "$",
) -> Iterator[DiffEntry]:
    """Yield :class:`DiffEntry` for every leaf mismatch.

    Dicts are compared by key union. Lists of scalars are compared as
    ordered sequences; lists of mappings keyed by ``name_zh`` / ``id`` /
    ``name`` are compared as maps when possible for stable star reports.
    """
    if _is_mapping(expected) and _is_mapping(actual):
        keys = sorted(set(expected) | set(actual), key=lambda k: str(k))
        for key in keys:
            child = f"{path}.{key}" if path != "$" else str(key)
            if key not in expected:
                yield DiffEntry(child, None, actual[key])
            elif key not in actual:
                yield DiffEntry(child, expected[key], None)
            else:
                yield from iter_diffs(expected[key], actual[key], path=child)
        return

    if _is_sequence(expected) and _is_sequence(actual):
        mapped = _try_keyed_list_diff(expected, actual, path=path)
        if mapped is not None:
            yield from mapped
            return
        if len(expected) != len(actual):
            yield DiffEntry(f"{path}.length", len(expected), len(actual))
        for idx, (exp_item, act_item) in enumerate(
            zip(expected, actual, strict=False)
        ):
            yield from iter_diffs(exp_item, act_item, path=f"{path}[{idx}]")
        if len(expected) > len(actual):
            for idx in range(len(actual), len(expected)):
                yield DiffEntry(f"{path}[{idx}]", expected[idx], None)
        elif len(actual) > len(expected):
            for idx in range(len(expected), len(actual)):
                yield DiffEntry(f"{path}[{idx}]", None, actual[idx])
        return

    if expected != actual:
        yield DiffEntry(path, expected, actual)


def _try_keyed_list_diff(
    expected: list | tuple,
    actual: list | tuple,
    *,
    path: str,
) -> Iterator[DiffEntry] | None:
    """Compare list-of-dict as id-keyed maps when a stable key exists."""
    if not expected and not actual:
        return iter(())
    sample = expected[0] if expected else actual[0]
    if not _is_mapping(sample):
        return None
    key_field = next(
        (k for k in ("name_zh", "id", "name", "star_id") if k in sample),
        None,
    )
    if key_field is None:
        return None

    def as_map(rows: list | tuple) -> dict[str, Any]:
        out: dict[str, Any] = {}
        for row in rows:
            if not _is_mapping(row) or key_field not in row:
                return {}
            out[str(row[key_field])] = row
        return out

    exp_map = as_map(expected)
    act_map = as_map(actual)
    if not exp_map and expected:
        return None
    if not act_map and actual:
        return None
    return iter_diffs(exp_map, act_map, path=path)


def format_diff_report(
    case_id: str,
    diffs: list[DiffEntry] | tuple[DiffEntry, ...],
    *,
    system: str = "chart",
) -> str:
    """Human-readable multi-line report for pytest / CI logs."""
    if not diffs:
        return f"VALIDATION OK [{system}] {case_id}"
    lines = [
        f"VALIDATION MISMATCH [{system}] {case_id}",
        f"  ({len(diffs)} difference(s))",
    ]
    # Cap huge reports but keep enough for palace/star debugging.
    limit = 80
    for entry in diffs[:limit]:
        lines.append(entry.format_line())
    if len(diffs) > limit:
        lines.append(f"  … and {len(diffs) - limit} more")
    return "\n".join(lines)
