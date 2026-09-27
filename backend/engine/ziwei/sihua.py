"""紫微 — 四化飛星 (NS-17) + 派別配置 (NS-48).

Product Spec §2.2 / §5.5 / Tech Spec ``four_transformations``:
map birth-year 天干 → 化祿 / 化權 / 化科 / 化忌 and tag the affected
stars for ``chart_json.ziwei.sihua``.

Algorithm (中州派 default — NS-17)
----------------------------------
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

School setting (NS-48)
----------------------
``school="zhongzhou"`` (中州派) remains the Product Spec §5.5 default.
``sanhe`` (三合派) differs for 戊 / 庚 / 壬 化科 only (太陽 / 天府 / 天府).
``custom`` uses a caller-supplied stem → 祿權科忌 map (Profile settings).
"""

from __future__ import annotations

from copy import deepcopy
from dataclasses import dataclass
from typing import Any, Literal, Mapping, Sequence

from engine.calendar.stem_branch import STEMS_ZH
from engine.ziwei.auxiliary_stars import AUXILIARY_STAR_IDS
from engine.ziwei.major_stars import MAJOR_STAR_IDS

ALGORITHM_SOURCE = (
    "本命四化: 生年天干查派別祿權科忌表; "
    "tag stars in chart_json.ziwei.sihua (NS-17/NS-48)"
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
        "notes": "Product Spec §5.5 default — NS-17 table",
    },
    "sanhe": {
        "id": "sanhe",
        "name_zh": "三合派",
        "phase": 2,
        "implemented": True,
        "notes": (
            "NS-48 — alternate 化科 for 戊(太陽)/庚(天府)/壬(天府); "
            "祿權忌 match 中州派"
        ),
    },
    "custom": {
        "id": "custom",
        "name_zh": "自訂",
        "phase": 2,
        "implemented": True,
        "notes": "NS-48 — user-defined stem→star map via Profile settings",
    },
}

# Star name → stable id (majors + MVP auxiliaries that appear in 四化).
_STAR_IDS: dict[str, str] = {
    **MAJOR_STAR_IDS,
    **AUXILIARY_STAR_IDS,
}

# Stars selectable in custom 四化 mapping UI (majors + 輔星 used by tables).
CUSTOM_MAPPABLE_STARS_ZH: tuple[str, ...] = tuple(
    sorted(_STAR_IDS.keys(), key=lambda n: (0 if n in MAJOR_STAR_IDS else 1, n))
)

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

# 三合派 (NS-48): same as 中州派 except 戊/庚/壬 化科.
# Product Spec §5.5 — "Alternative 四化 for some 天干".
SANHE_TABLE_ZH: tuple[tuple[str, str, str, str], ...] = (
    ("廉貞", "破軍", "武曲", "太陽"),  # 甲
    ("天機", "天梁", "紫微", "太陰"),  # 乙
    ("天同", "天機", "文昌", "廉貞"),  # 丙
    ("太陰", "天同", "天機", "巨門"),  # 丁
    ("貪狼", "太陰", "太陽", "天機"),  # 戊 — 科: 太陽 (≠ 右弼)
    ("武曲", "貪狼", "天梁", "文曲"),  # 己
    ("太陽", "武曲", "天府", "天同"),  # 庚 — 科: 天府 (≠ 太陰)
    ("巨門", "太陽", "文曲", "文昌"),  # 辛
    ("天梁", "紫微", "天府", "武曲"),  # 壬 — 科: 天府 (≠ 左輔)
    ("破軍", "巨門", "太陰", "貪狼"),  # 癸
)

# Stem indices where 三合派 differs from 中州派 (化科 only).
SANHE_DIVERGENT_STEMS: tuple[str, ...] = ("戊", "庚", "壬")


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


def _table_tuple_to_map(
    table: Sequence[tuple[str, str, str, str]],
) -> dict[str, dict[SiHuaKind, str]]:
    out: dict[str, dict[SiHuaKind, str]] = {}
    for i, stem in enumerate(STEMS_ZH):
        lu, quan, ke, ji = table[i]
        out[stem] = {"lu": lu, "quan": quan, "ke": ke, "ji": ji}
    return out


def zhongzhou_table() -> dict[str, dict[SiHuaKind, str]]:
    """Return the full 中州派 stem → 祿權科忌 star-name map."""
    return _table_tuple_to_map(ZHONGZHOU_TABLE_ZH)


def sanhe_table() -> dict[str, dict[SiHuaKind, str]]:
    """Return the full 三合派 stem → 祿權科忌 star-name map (NS-48)."""
    return _table_tuple_to_map(SANHE_TABLE_ZH)


def default_custom_table() -> dict[str, dict[SiHuaKind, str]]:
    """Seed custom mapping from 中州派 (Profile 「自訂」 starting point)."""
    return zhongzhou_table()


def normalize_custom_table(
    custom_table: Mapping[str, Mapping[str, str]] | None,
) -> dict[str, dict[SiHuaKind, str]]:
    """Validate and normalize a user-defined 四化 table.

    Requires all 10 天干 and all four kinds; star names must be registered.
    """
    if custom_table is None:
        raise ZiWeiSiHuaError(
            "custom sihua school requires sihua_custom_table "
            "(stem → {lu,quan,ke,ji})"
        )
    if not isinstance(custom_table, Mapping):
        raise ZiWeiSiHuaError("sihua_custom_table must be a mapping")

    normalized: dict[str, dict[SiHuaKind, str]] = {}
    for stem in STEMS_ZH:
        if stem not in custom_table:
            raise ZiWeiSiHuaError(
                f"sihua_custom_table missing stem {stem!r}"
            )
        row = custom_table[stem]
        if not isinstance(row, Mapping):
            raise ZiWeiSiHuaError(
                f"sihua_custom_table[{stem!r}] must be a mapping"
            )
        entry: dict[SiHuaKind, str] = {}
        for kind in SIHUA_KINDS:
            # Accept English keys (lu) or Chinese (化祿).
            raw = row.get(kind)
            if raw is None:
                raw = row.get(SIHUA_KIND_ZH[kind])
            if not isinstance(raw, str) or not raw.strip():
                raise ZiWeiSiHuaError(
                    f"sihua_custom_table[{stem!r}] missing {kind}/{SIHUA_KIND_ZH[kind]}"
                )
            name_zh = raw.strip()
            if name_zh not in _STAR_IDS:
                raise ZiWeiSiHuaError(
                    f"unknown 四化 star {name_zh!r} for {stem}{SIHUA_KIND_ZH[kind]}"
                )
            entry[kind] = name_zh
        if len(set(entry.values())) != 4:
            raise ZiWeiSiHuaError(
                f"sihua_custom_table[{stem!r}] must use four distinct stars"
            )
        normalized[stem] = entry
    return normalized


def school_catalog() -> dict[str, Any]:
    """Document available 四化派別 (中州派 / 三合派 / 自訂)."""
    return {
        "default": DEFAULT_SCHOOL,
        "schools": [dict(meta) for meta in SCHOOL_META.values()],
        "sanhe_divergent_stems": list(SANHE_DIVERGENT_STEMS),
        "custom_mappable_stars_zh": list(CUSTOM_MAPPABLE_STARS_ZH),
        "notes": [
            "Default remains 中州派 (zhongzhou) — Product Spec §5.5.",
            "三合派 differs for 戊/庚/壬 化科 (NS-48).",
            "自訂 accepts a full stem→祿權科忌 map from Profile settings.",
        ],
    }


def _names_for_school(
    school_id: str,
    stem_i: int,
    *,
    custom_table: Mapping[str, Mapping[str, str]] | None,
) -> tuple[str, str, str, str]:
    if school_id == "zhongzhou":
        return ZHONGZHOU_TABLE_ZH[stem_i]
    if school_id == "sanhe":
        return SANHE_TABLE_ZH[stem_i]
    # custom
    table = normalize_custom_table(custom_table)
    stem = STEMS_ZH[stem_i]
    row = table[stem]
    return row["lu"], row["quan"], row["ke"], row["ji"]


def compute_sihua(
    year_stem: int | str,
    *,
    school: str | None = None,
    custom_table: Mapping[str, Mapping[str, str]] | None = None,
) -> SiHuaChart:
    """Compute birth-year 四化 for a heavenly stem.

    Parameters
    ----------
    year_stem:
        Birth-year 天干 index ``0–9`` or character (甲…癸).
    school:
        ``zhongzhou`` (default), ``sanhe``, or ``custom``.
    custom_table:
        Required when ``school="custom"`` — full 10-stem map.
    """
    stem_i = _coerce_stem_index(year_stem)
    school_id = _coerce_school(school)
    meta = SCHOOL_META[school_id]
    if not meta["implemented"]:
        raise ZiWeiSiHuaError(
            f"sihua school {school_id!r} ({meta['name_zh']}) is not implemented"
        )

    names = _names_for_school(
        school_id, stem_i, custom_table=custom_table
    )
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
            if meta["phase"] >= 2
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


def clone_table(
    table: Mapping[str, Mapping[str, str]],
) -> dict[str, dict[str, str]]:
    """Deep-copy a stem→kinds map for safe mutation in settings UI."""
    return deepcopy({stem: dict(row) for stem, row in table.items()})
