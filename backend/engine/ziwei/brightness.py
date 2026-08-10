"""紫微 — 星曜亮度 lookup (NS-18).

Product Spec §2.2 / §5.3 step 9:
every major star has a brightness rating that changes with the
earthly-branch palace it occupies. Seven levels:

    廟 → 旺 → 得 → 利 → 平 → 不 → 陷

Algorithm
---------
Lookup ``(star_name_zh, branch_index)`` in the versioned classical
table (14 majors × 12 地支). Branch indices match the shared
stem-branch layer (``子=0`` … ``亥=11``).

The canonical table is the common 安星訣 / 三合-style matrix used by
widely verified open engines (e.g. iztro ``STARS_INFO``), which stores
brightness in 寅-first order; this module rotates it to 子-first so
callers reuse ``StarPlacement.branch_index`` from NS-15 without
conversion.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal, Mapping, Sequence

from engine.calendar.stem_branch import BRANCHES_ZH
from engine.ziwei.major_stars import (
    MAJOR_STAR_IDS,
    MAJOR_STARS_ZH,
    MajorStarChart,
    StarPlacement,
)

ALGORITHM_SOURCE = (
    "星曜亮度: 十四主星 × 十二地支查表 (廟旺得利平不陷); "
    "子=0…亥=11 (NS-18)"
)

# Bump when the classical matrix or level set changes.
TABLE_VERSION = 1

BrightnessLevel = Literal["miao", "wang", "de", "li", "ping", "bu", "xian"]

BRIGHTNESS_LEVELS: tuple[BrightnessLevel, ...] = (
    "miao",
    "wang",
    "de",
    "li",
    "ping",
    "bu",
    "xian",
)

BRIGHTNESS_LEVEL_ZH: dict[BrightnessLevel, str] = {
    "miao": "廟",
    "wang": "旺",
    "de": "得",
    "li": "利",
    "ping": "平",
    "bu": "不",
    "xian": "陷",
}

# Strongest → weakest rank for optional scoring / UI badges.
BRIGHTNESS_RANK: dict[BrightnessLevel, int] = {
    "miao": 6,
    "wang": 5,
    "de": 4,
    "li": 3,
    "ping": 2,
    "bu": 1,
    "xian": 0,
}

class ZiWeiBrightnessError(ValueError):
    """Invalid star / branch input for 星曜亮度 lookup."""


# Classical table in 寅-first order (安星訣 / iztro STARS_INFO), then
# rotated to 子-first below. Values are BrightnessLevel keys.
_YIN_FIRST_TABLE: dict[str, tuple[BrightnessLevel, ...]] = {
    "紫微": (
        "wang",
        "wang",
        "de",
        "wang",
        "miao",
        "miao",
        "wang",
        "wang",
        "de",
        "wang",
        "ping",
        "miao",
    ),
    "天機": (
        "de",
        "wang",
        "li",
        "ping",
        "miao",
        "xian",
        "de",
        "wang",
        "li",
        "ping",
        "miao",
        "xian",
    ),
    "太陽": (
        "wang",
        "miao",
        "wang",
        "wang",
        "wang",
        "de",
        "de",
        "xian",
        "bu",
        "xian",
        "xian",
        "bu",
    ),
    "武曲": (
        "de",
        "li",
        "miao",
        "ping",
        "wang",
        "miao",
        "de",
        "li",
        "miao",
        "ping",
        "wang",
        "miao",
    ),
    "天同": (
        "li",
        "ping",
        "ping",
        "miao",
        "xian",
        "bu",
        "wang",
        "ping",
        "ping",
        "miao",
        "wang",
        "bu",
    ),
    "廉貞": (
        "miao",
        "ping",
        "li",
        "xian",
        "ping",
        "li",
        "miao",
        "ping",
        "li",
        "xian",
        "ping",
        "li",
    ),
    "天府": (
        "miao",
        "de",
        "miao",
        "de",
        "wang",
        "miao",
        "de",
        "wang",
        "miao",
        "de",
        "miao",
        "miao",
    ),
    "太陰": (
        "wang",
        "xian",
        "xian",
        "xian",
        "bu",
        "bu",
        "li",
        "bu",
        "wang",
        "miao",
        "miao",
        "miao",
    ),
    "貪狼": (
        "ping",
        "li",
        "miao",
        "xian",
        "wang",
        "miao",
        "ping",
        "li",
        "miao",
        "xian",
        "wang",
        "miao",
    ),
    "巨門": (
        "miao",
        "miao",
        "xian",
        "wang",
        "wang",
        "bu",
        "miao",
        "miao",
        "xian",
        "wang",
        "wang",
        "bu",
    ),
    "天相": (
        "miao",
        "xian",
        "de",
        "de",
        "miao",
        "de",
        "miao",
        "xian",
        "de",
        "de",
        "miao",
        "miao",
    ),
    "天梁": (
        "miao",
        "miao",
        "miao",
        "xian",
        "miao",
        "wang",
        "xian",
        "de",
        "miao",
        "xian",
        "miao",
        "wang",
    ),
    "七殺": (
        "miao",
        "wang",
        "miao",
        "ping",
        "wang",
        "miao",
        "miao",
        "miao",
        "miao",
        "ping",
        "wang",
        "miao",
    ),
    "破軍": (
        "de",
        "xian",
        "wang",
        "ping",
        "miao",
        "wang",
        "de",
        "xian",
        "wang",
        "ping",
        "miao",
        "wang",
    ),
}


def _yin_first_to_zi_first(
    yin_first: tuple[BrightnessLevel, ...],
) -> tuple[BrightnessLevel, ...]:
    """Rotate 寅=0…丑=11 row → 子=0…亥=11.

    子 is index 10 and 丑 is index 11 in the 寅-first row, so
    ``zi[i] = yin[(i + 10) % 12]``.
    """
    if len(yin_first) != 12:
        raise ZiWeiBrightnessError(
            f"brightness row must have 12 cells, got {len(yin_first)}"
        )
    return tuple(yin_first[(i + 10) % 12] for i in range(12))


# star_name_zh → 12 brightness levels indexed by 子=0…亥=11
BRIGHTNESS_TABLE_ZI: dict[str, tuple[BrightnessLevel, ...]] = {
    name: _yin_first_to_zi_first(row) for name, row in _YIN_FIRST_TABLE.items()
}


@dataclass(frozen=True, slots=True)
class StarBrightness:
    """Brightness of one major star in one earthly-branch cell."""

    star_name_zh: str
    star_id: str
    branch_index: int
    branch: str
    level: BrightnessLevel
    level_zh: str
    rank: int

    def to_dict(self) -> dict[str, Any]:
        return {
            "star_id": self.star_id,
            "star_name": self.star_name_zh,
            "star_name_zh": self.star_name_zh,
            "branch_index": self.branch_index,
            "branch": self.branch,
            "level": self.level,
            "level_zh": self.level_zh,
            "rank": self.rank,
        }


@dataclass(frozen=True, slots=True)
class BrightnessChart:
    """Brightness overlay for all 14 majors in a placed chart."""

    table_version: int
    stars: Mapping[str, StarBrightness]

    def by_star_id(self) -> dict[str, StarBrightness]:
        return {b.star_id: b for b in self.stars.values()}


def brightness_levels_catalog() -> list[dict[str, Any]]:
    """Document the seven brightness levels (廟…陷)."""
    return [
        {
            "level": level,
            "level_zh": BRIGHTNESS_LEVEL_ZH[level],
            "rank": BRIGHTNESS_RANK[level],
        }
        for level in BRIGHTNESS_LEVELS
    ]


def brightness_table() -> dict[str, dict[str, str]]:
    """Return full 14×12 table keyed by star → branch → level_zh."""
    out: dict[str, dict[str, str]] = {}
    for name in MAJOR_STARS_ZH:
        row = BRIGHTNESS_TABLE_ZI[name]
        out[name] = {
            BRANCHES_ZH[i]: BRIGHTNESS_LEVEL_ZH[row[i]] for i in range(12)
        }
    return out


def _coerce_star_name(star: str) -> str:
    if not isinstance(star, str) or not star.strip():
        raise ZiWeiBrightnessError(f"star must be non-empty str, got {star!r}")
    name = star.strip()
    if name in MAJOR_STAR_IDS:
        return name
    # Accept stable snake_case ids.
    for zh, sid in MAJOR_STAR_IDS.items():
        if name == sid:
            return zh
    raise ZiWeiBrightnessError(
        f"unknown major star {star!r}; expected one of {list(MAJOR_STARS_ZH)}"
    )


def _coerce_branch_index(branch: int | str) -> int:
    if isinstance(branch, bool) or not isinstance(branch, (int, str)):
        raise ZiWeiBrightnessError(
            f"branch must be int 0–11 or 地支 character, got {branch!r}"
        )
    if isinstance(branch, int):
        if not 0 <= branch <= 11:
            raise ZiWeiBrightnessError(f"branch_index must be 0–11, got {branch}")
        return branch
    ch = branch.strip()
    if ch not in BRANCHES_ZH:
        raise ZiWeiBrightnessError(f"unknown earthly branch 地支: {branch!r}")
    return BRANCHES_ZH.index(ch)


def lookup_brightness(
    star: str,
    branch: int | str,
) -> StarBrightness:
    """Look up brightness for one major star at one 地支 cell.

    Parameters
    ----------
    star:
        Traditional Chinese name (``紫微``) or snake_case id (``zi_wei``).
    branch:
        Earthly-branch index ``0–11`` (子…亥) or character.
    """
    name = _coerce_star_name(star)
    idx = _coerce_branch_index(branch)
    level = BRIGHTNESS_TABLE_ZI[name][idx]
    return StarBrightness(
        star_name_zh=name,
        star_id=MAJOR_STAR_IDS[name],
        branch_index=idx,
        branch=BRANCHES_ZH[idx],
        level=level,
        level_zh=BRIGHTNESS_LEVEL_ZH[level],
        rank=BRIGHTNESS_RANK[level],
    )


def annotate_major_stars(chart: MajorStarChart) -> BrightnessChart:
    """Attach brightness to every star in a placed ``MajorStarChart``."""
    stars: dict[str, StarBrightness] = {}
    for name in MAJOR_STARS_ZH:
        placement: StarPlacement = chart.stars[name]
        stars[name] = lookup_brightness(name, placement.branch_index)
    return BrightnessChart(table_version=TABLE_VERSION, stars=stars)


def serialize_brightness(chart: BrightnessChart) -> dict[str, Any]:
    """Serialize brightness for ``chart_json.ziwei.brightness``.

    Includes table version, level catalog, per-star rows, and
    ``by_star_id`` for overlay / badge rendering.
    """
    rows = [chart.stars[name].to_dict() for name in MAJOR_STARS_ZH]
    return {
        "algorithm": ALGORITHM_SOURCE,
        "table_version": chart.table_version,
        "levels": brightness_levels_catalog(),
        "stars": rows,
        "by_star_id": {
            row["star_id"]: {
                "level": row["level"],
                "level_zh": row["level_zh"],
                "rank": row["rank"],
                "branch": row["branch"],
                "branch_index": row["branch_index"],
            }
            for row in rows
        },
    }


def tag_stars_with_brightness(
    stars: Sequence[Mapping[str, Any]],
    *,
    name_key: str = "name_zh",
    id_key: str = "id",
    branch_key: str = "branch_index",
) -> list[dict[str, Any]]:
    """Return star dicts tagged with ``brightness`` for chart JSON.

    Matching prefers ``id`` / ``star_id``, then ``name_zh`` / ``name``.
    Requires a branch index (or ``branch`` 地支) on each star row.
    Non-major / missing rows receive ``brightness: null``.
    """
    tagged: list[dict[str, Any]] = []
    for raw in stars:
        row = dict(raw)
        star_id = row.get(id_key) or row.get("star_id")
        name = row.get(name_key) or row.get("name")
        branch = row.get(branch_key)
        if branch is None:
            branch = row.get("branch")
        resolved_name: str | None = None
        if isinstance(star_id, str):
            for zh, sid in MAJOR_STAR_IDS.items():
                if star_id == sid:
                    resolved_name = zh
                    break
        if resolved_name is None and isinstance(name, str) and name in MAJOR_STAR_IDS:
            resolved_name = name
        if resolved_name is None or branch is None:
            row["brightness"] = None
            tagged.append(row)
            continue
        try:
            bright = lookup_brightness(resolved_name, branch)  # type: ignore[arg-type]
        except ZiWeiBrightnessError:
            row["brightness"] = None
            tagged.append(row)
            continue
        row["brightness"] = {
            "level": bright.level,
            "level_zh": bright.level_zh,
            "rank": bright.rank,
            "table_version": TABLE_VERSION,
        }
        tagged.append(row)
    return tagged
