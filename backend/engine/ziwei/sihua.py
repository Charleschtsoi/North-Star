"""紫微 — 四化飛星 (NS-17).

Product Spec §2.2 / §5.5 / Tech Spec ``four_transformations``:
map birth-year 天干 → 化祿 / 化權 / 化科 / 化忌 and tag the affected
stars for ``chart_json.ziwei.sihua``.

Algorithm (中州派 default)
--------------------------
The year heavenly stem selects four stars (majors or MVP auxiliaries):

=======  ====  ====  ====  ====
天干     化祿   化權   化科   化忌
=======  ====  ====  ====  ====
甲       廉貞   破軍   武曲   太陽
乙       天機   天梁   紫微   太陰
丙       天同   天機   文昌   廉貞
丁       太陰   天同   天機   巨門
戊       貪狼   太陰   右弼   天機
己       武曲   貪狼   天梁   文曲
庚       太陽   武曲   太陰   天同
辛       巨門   太陽   文曲   文昌
壬       天梁   紫微   左輔   武曲
癸       破軍   巨門   太陰   貪狼
=======  ====  ====  ====  ====

School setting
--------------
``school="zhongzhou"`` (中州派) is the MVP default and the only table
implemented here. ``sanhe`` (三合派) and ``custom`` are registered for
settings / charts column ``sihua_school`` but raise until NS-48.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal, Mapping, Sequence

from engine.calendar.stem_branch import STEMS_ZH
from engine.ziwei.auxiliary_stars import AUXILIARY_STAR_IDS
from engine.ziwei.major_stars import MAJOR_STAR_IDS

ALGORITHM_SOURCE = (
    "本命四化: 生年天干查中州派祿權科忌表; "
    "tag stars in chart_json.ziwei.sihua (NS-17)"
)

SiHuaKind = Literal["lu", "quan", "ke", "ji"]
SchoolId = Literal["zhongzhou", "sanhe", "custom"]

SIHUA_KINDS: tuple[SiHuaKind, ...] = ("lu", "quan", "ke", "ji")

SIHUA_KIND_ZH: dict[SiHuaKind, str] = {
    "lu": "化祿",
    "quan": "化權",
    "ke": "化科",
    "ji": "化忌",
}

# Charts column / JSON school keys (match ``Chart.sihua_school``).
DEFAULT_SCHOOL: SchoolId = "zhongzhou"

SCHOOL_META: dict[str, dict[str, Any]] = {
    "zhongzhou": {
        "id": "zhongzhou",
        "name_zh": "中州派",
        "phase": 1,
        "implemented": True,
        "notes": "MVP default — Product Spec §5.5",
    },
    "sanhe": {
        "id": "sanhe",
        "name_zh": "三合派",
        "phase": 2,
        "implemented": False,
        "notes": "Phase 2 / NS-48 — alternate 四化 for some 天干",
    },
    "custom": {
        "id": "custom",
        "name_zh": "自訂",
        "phase": 2,
        "implemented": False,
        "notes": "Phase 2 / NS-48 — user-defined stem→star map",
    },
}

# Star name → stable id (majors + MVP auxiliaries that appear in 四化).
_STAR_IDS: dict[str, str] = {
    **MAJOR_STAR_IDS,
    **AUXILIARY_STAR_IDS,
}

# 中州派: stem index 0–9 → (化祿, 化權, 化科, 化忌) star names.
ZHONGZHOU_TABLE_ZH: tuple[tuple[str, str, str, str], ...] = (
    ("廉貞", "破軍", "武曲", "太陽"),  # 甲
    ("天機", "天梁", "紫微", "太陰"),  # 乙
    ("天同", "天機", "文昌", "廉貞"),  # 丙
    ("太陰", "天同", "天機", "巨門"),  # 丁
    ("貪狼", "太陰", "右弼", "天機"),  # 戊
    ("武曲", "貪狼", "天梁", "文曲"),  # 己
    ("太陽", "武曲", "太陰", "天同"),  # 庚
    ("巨門", "太陽", "文曲", "文昌"),  # 辛
    ("天梁", "紫微", "左輔", "武曲"),  # 壬
    ("破軍", "巨門", "太陰", "貪狼"),  # 癸
)


class ZiWeiSiHuaError(ValueError):
    """Invalid 四化 input or unsupported school."""


@dataclass(frozen=True, slots=True)
class SiHuaTransform:
    """One of 化祿 / 化權 / 化科 / 化忌 for a birth-year stem."""

    kind: SiHuaKind
    kind_zh: str
    star_name_zh: str
    star_id: str

    def to_dict(self) -> dict[str, Any]:
        return {
            "kind": self.kind,
            "kind_zh": self.kind_zh,
            "star_id": self.star_id,
            "star_name": self.star_name_zh,
            "star_name_zh": self.star_name_zh,
        }


@dataclass(frozen=True, slots=True)
class SiHuaChart:
    """Birth-year 四化 result for one school."""

    year_stem_index: int
    school: str
    transforms: tuple[SiHuaTransform, ...]

    @property
    def year_stem(self) -> str:
        return STEMS_ZH[self.year_stem_index]

    @property
    def school_zh(self) -> str:
        meta = SCHOOL_META.get(self.school)
        return str(meta["name_zh"]) if meta else self.school

    def by_kind(self) -> dict[SiHuaKind, SiHuaTransform]:
        return {t.kind: t for t in self.transforms}

    def by_star_name(self) -> dict[str, SiHuaTransform]:
        return {t.star_name_zh: t for t in self.transforms}

    def by_star_id(self) -> dict[str, SiHuaTransform]:
        return {t.star_id: t for t in self.transforms}


def _coerce_stem_index(year_stem: int | str) -> int:
    if isinstance(year_stem, bool) or not isinstance(year_stem, (int, str)):
        raise ZiWeiSiHuaError(
            f"year_stem must be int 0–9 or 天干 character, got {year_stem!r}"
        )
    if isinstance(year_stem, int):
        if not 0 <= year_stem <= 9:
            raise ZiWeiSiHuaError(f"year_stem index must be 0–9, got {year_stem}")
        return year_stem
    stem = year_stem.strip()
    if stem not in STEMS_ZH:
        raise ZiWeiSiHuaError(f"unknown year_stem 天干: {year_stem!r}")
    return STEMS_ZH.index(stem)


def _coerce_school(school: str | None) -> str:
    if school is None or school == "":
        return DEFAULT_SCHOOL
    if not isinstance(school, str):
        raise ZiWeiSiHuaError(f"school must be str, got {school!r}")
    key = school.strip().lower()
    # Accept Traditional Chinese labels from settings UI.
    aliases = {
        "zhongzhou": "zhongzhou",
        "中州派": "zhongzhou",
        "中州": "zhongzhou",
        "sanhe": "sanhe",
        "三合派": "sanhe",
        "三合": "sanhe",
        "custom": "custom",
        "自訂": "custom",
    }
    if key not in aliases and school.strip() not in aliases:
        raise ZiWeiSiHuaError(
            f"unknown sihua school {school!r}; "
            f"known: {sorted(SCHOOL_META)}"
        )
    return aliases.get(key, aliases[school.strip()])


def zhongzhou_table() -> dict[str, dict[SiHuaKind, str]]:
    """Return the full 中州派 stem → 祿權科忌 star-name map."""
    out: dict[str, dict[SiHuaKind, str]] = {}
    for i, stem in enumerate(STEMS_ZH):
        lu, quan, ke, ji = ZHONGZHOU_TABLE_ZH[i]
        out[stem] = {"lu": lu, "quan": quan, "ke": ke, "ji": ji}
    return out


def school_catalog() -> dict[str, Any]:
    """Document available 四化派別 (MVP + Phase 2 placeholders)."""
    return {
        "default": DEFAULT_SCHOOL,
        "schools": [dict(meta) for meta in SCHOOL_META.values()],
        "notes": [
            "MVP computes only 中州派 (zhongzhou).",
            "三合派 / 自訂 ship with NS-48 settings; school key is still stored.",
        ],
    }


def compute_sihua(
    year_stem: int | str,
    *,
    school: str | None = None,
) -> SiHuaChart:
    """Compute birth-year 四化 for a heavenly stem.

    Parameters
    ----------
    year_stem:
        Birth-year 天干 index ``0–9`` or character (甲…癸).
    school:
        ``zhongzhou`` (default), or Phase 2 ``sanhe`` / ``custom``.
        Unsupported schools raise ``ZiWeiSiHuaError``.
    """
    stem_i = _coerce_stem_index(year_stem)
    school_id = _coerce_school(school)
    meta = SCHOOL_META[school_id]
    if not meta["implemented"]:
        raise ZiWeiSiHuaError(
            f"sihua school {school_id!r} ({meta['name_zh']}) is Phase "
            f"{meta['phase']} — not implemented in NS-17; default is "
            f"{DEFAULT_SCHOOL!r}"
        )

    names = ZHONGZHOU_TABLE_ZH[stem_i]
    transforms: list[SiHuaTransform] = []
    for kind, name_zh in zip(SIHUA_KINDS, names, strict=True):
        star_id = _STAR_IDS.get(name_zh)
        if star_id is None:
            raise ZiWeiSiHuaError(
                f"四化 star {name_zh!r} has no registered star_id"
            )
        transforms.append(
            SiHuaTransform(
                kind=kind,
                kind_zh=SIHUA_KIND_ZH[kind],
                star_name_zh=name_zh,
                star_id=star_id,
            )
        )
    return SiHuaChart(
        year_stem_index=stem_i,
        school=school_id,
        transforms=tuple(transforms),
    )


def serialize_sihua(chart: SiHuaChart) -> dict[str, Any]:
    """Serialize 四化 for ``chart_json.ziwei.sihua``.

    Shape matches ``DUAL_CHART_JSON_EXAMPLE`` plus tagging helpers:
    ``school``, ``school_zh``, ``year_stem``, ``transforms[]``, and
    ``by_star`` / ``by_kind`` indexes for overlay toggles.
    """
    by_kind = {
        t.kind: {
            "star_id": t.star_id,
            "star_name_zh": t.star_name_zh,
            "kind_zh": t.kind_zh,
        }
        for t in chart.transforms
    }
    by_star = {
        t.star_id: {
            "kind": t.kind,
            "kind_zh": t.kind_zh,
            "star_name_zh": t.star_name_zh,
        }
        for t in chart.transforms
    }
    return {
        "algorithm": ALGORITHM_SOURCE,
        "school": chart.school,
        "school_zh": chart.school_zh,
        "year_stem": chart.year_stem,
        "year_stem_index": chart.year_stem_index,
        "transforms": [t.to_dict() for t in chart.transforms],
        "by_kind": by_kind,
        "by_star": by_star,
        "phase2_schools": [
            meta["id"]
            for meta in SCHOOL_META.values()
            if not meta["implemented"]
        ],
    }


def tag_stars_with_sihua(
    stars: Sequence[Mapping[str, Any]],
    chart: SiHuaChart,
    *,
    name_key: str = "name_zh",
    id_key: str = "id",
) -> list[dict[str, Any]]:
    """Return star dicts tagged with birth-year 四化 when applicable.

    Matching prefers ``id`` / ``star_id``, then ``name_zh`` / ``name``.
    Untagged stars receive ``sihua: null``.
    """
    by_id = chart.by_star_id()
    by_name = chart.by_star_name()
    tagged: list[dict[str, Any]] = []
    for raw in stars:
        row = dict(raw)
        star_id = row.get(id_key) or row.get("star_id")
        name = row.get(name_key) or row.get("name")
        hit: SiHuaTransform | None = None
        if isinstance(star_id, str) and star_id in by_id:
            hit = by_id[star_id]
        elif isinstance(name, str) and name in by_name:
            hit = by_name[name]
        if hit is None:
            row["sihua"] = None
        else:
            row["sihua"] = {
                "kind": hit.kind,
                "kind_zh": hit.kind_zh,
                "school": chart.school,
            }
        tagged.append(row)
    return tagged
