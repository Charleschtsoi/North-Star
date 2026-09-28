"""紫微 — 宮干四化 advanced overlay (NS-49 / Product Spec §5.3 step 12).

Beyond birth-year 生年四化, each of the twelve palaces carries a heavenly
stem via 五虎遁. That palace stem yields its own 祿權科忌:

* **自化 (self)** — the palace stem transforms a star sitting *in* that
  same palace.
* **對宮飛入 (inward)** — the *opposite* palace's stem (地支 +6)
  transforms a star into this palace.

School tables reuse NS-17 / NS-48 (中州派 default, 三合派, 自訂).
Premium feature key: ``gonggan_sihua``.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal, Mapping, Sequence

from engine.calendar.stem_branch import BRANCHES_ZH, STEMS_ZH
from engine.ziwei.bureau import life_palace_stem_index
from engine.ziwei.palaces import PALACE_NAMES_ZH
from engine.ziwei.sihua import (
    DEFAULT_SCHOOL,
    SIHUA_KIND_ZH,
    SIHUA_KINDS,
    SiHuaKind,
    compute_sihua,
)

ALGORITHM_SOURCE = (
    "宮干四化: 五虎遁宮干 → 祿權科忌; "
    "自化 = 本宮干化本宮星; 對宮飛入 = 對宮干化入本宮 (NS-49)"
)

TransformType = Literal["self", "inward"]

TRANSFORM_TYPE_ZH: dict[TransformType, str] = {
    "self": "自化",
    "inward": "對宮飛入",
}


class ZiWeiPalaceSiHuaError(ValueError):
    """Invalid 宮干四化 input."""


@dataclass(frozen=True, slots=True)
class PalaceSiHuaHit:
    """One 祿/權/科/忌 mark attributed to self or inward."""

    kind: SiHuaKind
    kind_zh: str
    star_name_zh: str
    star_id: str
    transform_type: TransformType
    type_zh: str
    source_stem_zh: str
    source_branch_index: int
    source_branch: str

    def to_dict(self) -> dict[str, Any]:
        return {
            "kind": self.kind,
            "kind_zh": self.kind_zh,
            "star_id": self.star_id,
            "star_name_zh": self.star_name_zh,
            "type": self.transform_type,
            "type_zh": self.type_zh,
            "source_stem_zh": self.source_stem_zh,
            "source_branch_index": self.source_branch_index,
            "source_branch": self.source_branch,
        }


@dataclass(frozen=True, slots=True)
class PalaceSiHuaSlot:
    """宮干四化 result for one earthly-branch cell."""

    branch_index: int
    branch: str
    palace_index: int
    palace_name_zh: str
    stem_index: int
    stem_zh: str
    opposite_branch_index: int
    opposite_stem_zh: str
    stem_transforms: tuple[dict[str, Any], ...]
    self_hits: tuple[PalaceSiHuaHit, ...]
    inward_hits: tuple[PalaceSiHuaHit, ...]

    def to_dict(self) -> dict[str, Any]:
        return {
            "branch_index": self.branch_index,
            "branch": self.branch,
            "palace_index": self.palace_index,
            "palace_name_zh": self.palace_name_zh,
            "stem_index": self.stem_index,
            "stem_zh": self.stem_zh,
            "opposite_branch_index": self.opposite_branch_index,
            "opposite_stem_zh": self.opposite_stem_zh,
            "stem_transforms": list(self.stem_transforms),
            "self": [h.to_dict() for h in self.self_hits],
            "inward": [h.to_dict() for h in self.inward_hits],
        }


@dataclass(frozen=True, slots=True)
class PalaceSiHuaChart:
    """Full 十二宮 宮干四化 overlay."""

    year_stem_index: int
    school: str
    slots: tuple[PalaceSiHuaSlot, ...]

    @property
    def year_stem(self) -> str:
        return STEMS_ZH[self.year_stem_index]


def opposite_branch_index(branch_index: int) -> int:
    """Return the 對宮 earthly-branch index (地支 +6 mod 12)."""
    if not isinstance(branch_index, int) or isinstance(branch_index, bool):
        raise ZiWeiPalaceSiHuaError(
            f"branch_index must be int 0–11, got {branch_index!r}"
        )
    if not 0 <= branch_index <= 11:
        raise ZiWeiPalaceSiHuaError(
            f"branch_index must be 0–11, got {branch_index}"
        )
    return (branch_index + 6) % 12


def _star_names_at_branch(
    stars: Sequence[Mapping[str, Any]],
    branch_index: int,
) -> set[str]:
    names: set[str] = set()
    for star in stars:
        br = star.get("branch_index")
        if br is None:
            continue
        try:
            bi = int(br)
        except (TypeError, ValueError):
            continue
        if bi != branch_index:
            continue
        name = star.get("name_zh") or star.get("name") or star.get("star_name_zh")
        if isinstance(name, str) and name.strip():
            names.add(name.strip())
    return names


def _palace_name_by_branch(
    palaces: Sequence[Mapping[str, Any]] | None,
) -> dict[int, tuple[int, str]]:
    """Map branch_index → (palace_index, name_zh)."""
    out: dict[int, tuple[int, str]] = {}
    if palaces:
        for slot in palaces:
            br = slot.get("branch_index")
            if br is None:
                continue
            try:
                bi = int(br)
            except (TypeError, ValueError):
                continue
            idx = int(slot.get("index", bi))
            name = str(slot.get("name") or slot.get("name_zh") or "")
            if name:
                out[bi] = (idx, name)
    if len(out) == 12:
        return out
    # Fallback: assume 命宮 at branch 0 naming is unavailable — use ring by index.
    # Callers should pass a real layout; this keeps tests with bare stars workable.
    for i, name in enumerate(PALACE_NAMES_ZH):
        out.setdefault(i, (i, name))
    return out


def compute_palace_sihua(
    year_stem: int | str,
    stars: Sequence[Mapping[str, Any]],
    *,
    palaces: Sequence[Mapping[str, Any]] | None = None,
    school: str | None = None,
    custom_table: Mapping[str, Mapping[str, str]] | None = None,
) -> PalaceSiHuaChart:
    """Compute 宮干四化 for all 12 earthly-branch cells.

    Parameters
    ----------
    year_stem:
        Birth-year 天干 (drives 五虎遁 palace stems).
    stars:
        Placed stars with ``branch_index`` + ``name_zh`` (majors + 輔煞).
    palaces:
        Optional palace layout rows (for domain names / indices).
    school / custom_table:
        Same 四化派別 options as birth-year 四化 (NS-48).
    """
    # Resolve year stem via compute_sihua (validates + school).
    natal = compute_sihua(year_stem, school=school, custom_table=custom_table)
    year_i = natal.year_stem_index
    school_id = natal.school
    name_by_br = _palace_name_by_branch(palaces)

    # Precompute stem 四化 per branch.
    stem_charts: dict[int, Any] = {}
    for br in range(12):
        stem_i = life_palace_stem_index(year_i, br)
        stem_charts[br] = compute_sihua(
            stem_i, school=school_id, custom_table=custom_table
        )

    slots: list[PalaceSiHuaSlot] = []
    for br in range(12):
        opp = opposite_branch_index(br)
        own = stem_charts[br]
        opp_chart = stem_charts[opp]
        stars_here = _star_names_at_branch(stars, br)
        palace_index, palace_name = name_by_br.get(br, (br, BRANCHES_ZH[br]))

        stem_transforms = tuple(t.to_dict() for t in own.transforms)

        self_hits: list[PalaceSiHuaHit] = []
        for t in own.transforms:
            if t.star_name_zh in stars_here:
                self_hits.append(
                    PalaceSiHuaHit(
                        kind=t.kind,
                        kind_zh=t.kind_zh,
                        star_name_zh=t.star_name_zh,
                        star_id=t.star_id,
                        transform_type="self",
                        type_zh=TRANSFORM_TYPE_ZH["self"],
                        source_stem_zh=own.year_stem,
                        source_branch_index=br,
                        source_branch=BRANCHES_ZH[br],
                    )
                )

        inward_hits: list[PalaceSiHuaHit] = []
        for t in opp_chart.transforms:
            if t.star_name_zh in stars_here:
                inward_hits.append(
                    PalaceSiHuaHit(
                        kind=t.kind,
                        kind_zh=t.kind_zh,
                        star_name_zh=t.star_name_zh,
                        star_id=t.star_id,
                        transform_type="inward",
                        type_zh=TRANSFORM_TYPE_ZH["inward"],
                        source_stem_zh=opp_chart.year_stem,
                        source_branch_index=opp,
                        source_branch=BRANCHES_ZH[opp],
                    )
                )

        slots.append(
            PalaceSiHuaSlot(
                branch_index=br,
                branch=BRANCHES_ZH[br],
                palace_index=palace_index,
                palace_name_zh=palace_name,
                stem_index=own.year_stem_index,
                stem_zh=own.year_stem,
                opposite_branch_index=opp,
                opposite_stem_zh=opp_chart.year_stem,
                stem_transforms=stem_transforms,
                self_hits=tuple(self_hits),
                inward_hits=tuple(inward_hits),
            )
        )

    return PalaceSiHuaChart(
        year_stem_index=year_i,
        school=school_id,
        slots=tuple(slots),
    )


def serialize_palace_sihua(chart: PalaceSiHuaChart) -> dict[str, Any]:
    """Serialize for ``chart_json.ziwei.palace_sihua``."""
    by_star: dict[str, list[dict[str, Any]]] = {}
    for slot in chart.slots:
        for hit in (*slot.self_hits, *slot.inward_hits):
            row = hit.to_dict()
            row["palace_branch_index"] = slot.branch_index
            row["palace_name_zh"] = slot.palace_name_zh
            by_star.setdefault(hit.star_name_zh, []).append(row)

    return {
        "algorithm": ALGORITHM_SOURCE,
        "schema": "palace_sihua",
        "version": 1,
        "school": chart.school,
        "year_stem": chart.year_stem,
        "year_stem_index": chart.year_stem_index,
        "kinds_zh": [SIHUA_KIND_ZH[k] for k in SIHUA_KINDS],
        "types_zh": dict(TRANSFORM_TYPE_ZH),
        "palaces": [s.to_dict() for s in chart.slots],
        "by_star": by_star,
        "premium_feature": "gonggan_sihua",
    }


def tag_stars_with_palace_sihua(
    stars: Sequence[Mapping[str, Any]],
    chart: PalaceSiHuaChart,
    *,
    name_key: str = "name_zh",
) -> list[dict[str, Any]]:
    """Attach ``palace_sihua`` hit lists onto star dicts (self + inward)."""
    by_star: dict[str, list[dict[str, Any]]] = {}
    for slot in chart.slots:
        for hit in (*slot.self_hits, *slot.inward_hits):
            row = hit.to_dict()
            row["palace_branch_index"] = slot.branch_index
            row["palace_name_zh"] = slot.palace_name_zh
            by_star.setdefault(hit.star_name_zh, []).append(row)

    tagged: list[dict[str, Any]] = []
    for raw in stars:
        row = dict(raw)
        name = row.get(name_key) or row.get("name")
        if isinstance(name, str) and name in by_star:
            row["palace_sihua"] = by_star[name]
        else:
            row["palace_sihua"] = None
        tagged.append(row)
    return tagged


__all__ = [
    "ALGORITHM_SOURCE",
    "TRANSFORM_TYPE_ZH",
    "PalaceSiHuaChart",
    "PalaceSiHuaHit",
    "PalaceSiHuaSlot",
    "ZiWeiPalaceSiHuaError",
    "compute_palace_sihua",
    "opposite_branch_index",
    "serialize_palace_sihua",
    "tag_stars_with_palace_sihua",
]
