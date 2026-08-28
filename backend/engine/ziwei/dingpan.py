"""定盤輔助 — adjacent 時辰 chart comparison (NS-23).

Product Spec §3.1 / §10: 紫微 is extremely sensitive to birth time; being off
by one 時辰 can relocate 命宮 and reshuffle 命宮主星. This module builds the
current 時辰 chart plus its immediate neighbors so the user can self-verify
before confirming a chart (onboarding + Profile re-entry).
"""

from __future__ import annotations

from dataclasses import dataclass, replace
from typing import Any, Literal, Sequence

from engine.bazi.chart import BirthInput
from engine.calendar.stem_branch import BRANCHES_ZH, hour_branch_index
from engine.ziwei.sihua import DEFAULT_SCHOOL

ALGORITHM_SOURCE = (
    "定盤輔助: cast dual charts for current ±1 時辰 at representative hours; "
    "diff 命宮 branch + 命宮主星 (NS-23)"
)

# Representative civil hours matching iOS ``Shichen.representativeHour``
# (first hour of each 時辰 window; 子 = 23).
SHICHEN_REPRESENTATIVE_HOURS: tuple[int, ...] = (
    23,  # 子
    1,  # 丑
    3,  # 寅
    5,  # 卯
    7,  # 辰
    9,  # 巳
    11,  # 午
    13,  # 未
    15,  # 申
    17,  # 酉
    19,  # 戌
    21,  # 亥
)

Offset = Literal[-1, 0, 1]


class DingpanError(ValueError):
    """Invalid input or failed 定盤輔助 comparison."""


@dataclass(frozen=True, slots=True)
class DingpanVariant:
    """One 時辰 candidate in the 定盤輔助 strip."""

    offset: int
    shichen_index: int
    shichen_branch: str
    hour: int
    minute: int
    ming_gong_branch: str
    ming_gong_stars: tuple[str, ...]
    shen_gong_branch: str
    wuxing_ju: str | None
    day_master: str
    identity_summary: str
    is_current: bool
    ming_gong_changed: bool
    ming_stars_changed: bool
    ming_stars_added: tuple[str, ...]
    ming_stars_removed: tuple[str, ...]


def adjacent_shichen_indices(center_index: int) -> tuple[int, int, int]:
    """Return (previous, current, next) 時辰 indices wrapping 子↔亥."""
    if not isinstance(center_index, int) or isinstance(center_index, bool):
        raise DingpanError(f"center_index must be int 0–11, got {center_index!r}")
    if not 0 <= center_index <= 11:
        raise DingpanError(f"center_index must be 0–11, got {center_index}")
    prev_i = (center_index - 1) % 12
    next_i = (center_index + 1) % 12
    return prev_i, center_index, next_i


def representative_hour_for_shichen(shichen_index: int) -> int:
    """Civil hour used when casting a 時辰-level candidate chart."""
    if not 0 <= shichen_index <= 11:
        raise DingpanError(f"shichen_index must be 0–11, got {shichen_index}")
    return SHICHEN_REPRESENTATIVE_HOURS[shichen_index]


def _star_diff(
    baseline: Sequence[str],
    candidate: Sequence[str],
) -> tuple[bool, tuple[str, ...], tuple[str, ...]]:
    base_set = set(baseline)
    cand_set = set(candidate)
    added = tuple(sorted(cand_set - base_set))
    removed = tuple(sorted(base_set - cand_set))
    changed = base_set != cand_set
    return changed, added, removed


def _summarize_dual(payload: dict[str, Any]) -> dict[str, Any]:
    identity = payload.get("identity") or {}
    ziwei = payload.get("ziwei") or {}
    layout = ziwei.get("layout") or {}
    return {
        "ming_gong_branch": layout.get("ming_gong_branch")
        or BRANCHES_ZH[int(ziwei.get("ming_gong_position", 0))],
        "ming_gong_stars": tuple(identity.get("ming_gong_stars") or ziwei.get("ming_gong_stars") or []),
        "shen_gong_branch": layout.get("shen_gong_branch")
        or BRANCHES_ZH[int(ziwei.get("shen_gong_position", 0))],
        "wuxing_ju": identity.get("wuxing_ju")
        or (ziwei.get("wuxing_ju") or {}).get("name_zh"),
        "day_master": identity.get("day_master") or "",
        "identity_summary": identity.get("summary") or "",
    }


def compare_adjacent_shichen(
    birth: BirthInput,
    *,
    sihua_school: str = DEFAULT_SCHOOL,
) -> dict[str, Any]:
    """Build current + adjacent 時辰 dual-chart summaries with 命宮 diffs.

    Parameters
    ----------
    birth:
        Onboarding / profile birth payload (same as ``POST /charts/generate``).
    sihua_school:
        四化派別 forwarded to the dual-chart caster.

    Returns
    -------
    dict
        Serializable 定盤輔助 payload with three variants and highlight flags.
    """
    # Lazy import avoids circular import: dual → ziwei.chart → ziwei.__init__ → dingpan.
    from engine.dual import DualChartError, generate_dual_chart

    try:
        center_index = hour_branch_index(birth.hour, birth.minute)
    except Exception as exc:  # StemBranchError
        raise DingpanError(str(exc)) from exc

    prev_i, cur_i, next_i = adjacent_shichen_indices(center_index)
    plan: list[tuple[Offset, int]] = [(-1, prev_i), (0, cur_i), (1, next_i)]

    cast_rows: list[dict[str, Any]] = []
    for offset, shichen_i in plan:
        hour = representative_hour_for_shichen(shichen_i)
        # Keep the user's exact minute only on the current 時辰 when they
        # provided exact time; neighbors always use the representative hour.
        minute = birth.minute if offset == 0 else 0
        if offset == 0:
            hour = birth.hour
        variant_birth = replace(birth, hour=hour, minute=minute)
        try:
            dual = generate_dual_chart(variant_birth, sihua_school=sihua_school)
        except DualChartError as exc:
            raise DingpanError(str(exc)) from exc
        summary = _summarize_dual(dual)
        cast_rows.append(
            {
                "offset": offset,
                "shichen_index": shichen_i,
                "shichen_branch": BRANCHES_ZH[shichen_i],
                "hour": hour,
                "minute": minute,
                **summary,
            }
        )

    baseline = next(row for row in cast_rows if row["offset"] == 0)
    variants: list[DingpanVariant] = []
    for row in cast_rows:
        stars_changed, added, removed = _star_diff(
            baseline["ming_gong_stars"], row["ming_gong_stars"]
        )
        ming_changed = row["ming_gong_branch"] != baseline["ming_gong_branch"]
        variants.append(
            DingpanVariant(
                offset=int(row["offset"]),
                shichen_index=int(row["shichen_index"]),
                shichen_branch=str(row["shichen_branch"]),
                hour=int(row["hour"]),
                minute=int(row["minute"]),
                ming_gong_branch=str(row["ming_gong_branch"]),
                ming_gong_stars=tuple(row["ming_gong_stars"]),
                shen_gong_branch=str(row["shen_gong_branch"]),
                wuxing_ju=row["wuxing_ju"],
                day_master=str(row["day_master"]),
                identity_summary=str(row["identity_summary"]),
                is_current=row["offset"] == 0,
                ming_gong_changed=ming_changed,
                ming_stars_changed=stars_changed,
                ming_stars_added=added,
                ming_stars_removed=removed,
            )
        )

    return serialize_dingpan(variants, center_index=center_index)


def serialize_dingpan(
    variants: list[DingpanVariant],
    *,
    center_index: int,
) -> dict[str, Any]:
    """Serialize 定盤輔助 for API / SwiftUI consumers."""
    return {
        "schema": "dingpan_assist",
        "version": 1,
        "algorithm": ALGORITHM_SOURCE,
        "center_shichen_index": center_index,
        "center_shichen_branch": BRANCHES_ZH[center_index],
        "variants": [
            {
                "offset": v.offset,
                "shichen_index": v.shichen_index,
                "shichen_branch": v.shichen_branch,
                "hour": v.hour,
                "minute": v.minute,
                "ming_gong_branch": v.ming_gong_branch,
                "ming_gong_stars": list(v.ming_gong_stars),
                "shen_gong_branch": v.shen_gong_branch,
                "wuxing_ju": v.wuxing_ju,
                "day_master": v.day_master,
                "identity_summary": v.identity_summary,
                "is_current": v.is_current,
                "changes": {
                    "ming_gong_changed": v.ming_gong_changed,
                    "ming_stars_changed": v.ming_stars_changed,
                    "ming_stars_added": list(v.ming_stars_added),
                    "ming_stars_removed": list(v.ming_stars_removed),
                },
            }
            for v in variants
        ],
    }
