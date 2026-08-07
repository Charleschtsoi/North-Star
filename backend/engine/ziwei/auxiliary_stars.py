"""紫微 — 輔星 / 煞星 placement (NS-16).

Product Spec §2.2 / Tech Spec ``auxiliary_stars``:
place the MVP auspicious auxiliaries (輔星) and malefics (煞星) that add
nuance beyond the fourteen majors. Full 雜曜 (≥100 nodes) lands in
Phase 2 / NS-57 — this module documents that split explicitly.

Algorithm (classical 安星訣 / 中州 common)
-----------------------------------------
Inputs: birth-year 天干地支, lunar month (1–12), 時辰 branch (子=0…亥=11).

輔星
~~~~
1. **左輔:** 辰上起正月，順數至生月 → ``(4 + month − 1) % 12``
2. **右弼:** 戌上起正月，逆數至生月 → ``(10 − (month − 1)) % 12``
3. **文昌:** 戌上起子時，逆數至生時 → ``(10 − hour) % 12``
4. **文曲:** 辰上起子時，順數至生時 → ``(4 + hour) % 12``
5. **天魁 / 天鉞:** year-stem lookup (甲戊庚→丑/未, 乙己→子/申,
   丙丁→亥/酉, 壬癸→卯/巳, 辛→午/寅)

煞星
~~~~
6. **祿存** (internal): year-stem → 寅卯巳午巳午申酉亥子
7. **擎羊:** 祿存顺一位；**陀羅:** 祿存逆一位
8. **火星 / 鈴星:** year-branch 三合 group start + 順數時辰
9. **地劫:** 亥上起子時順數；**地空:** 亥上起子時逆數

Branch indices match the shared stem-branch layer (``子=0`` … ``亥=11``).
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal, Mapping

from engine.calendar.stem_branch import BRANCHES_ZH, STEMS_ZH

ALGORITHM_SOURCE = (
    "年月时安辅煞: 左辅右弼(月) 文昌文曲(时) 魁钺羊陀(年干) "
    "火铃(年支三合+时) 空劫(亥起时) (NS-16)"
)

StarClass = Literal["auxiliary", "malefic"]

# ---------------------------------------------------------------------------
# MVP catalogs (Traditional Chinese) — Product Spec §2.2 / NS-16 AC
# ---------------------------------------------------------------------------

AUXILIARY_STARS_ZH: tuple[str, ...] = (
    "左輔",
    "右弼",
    "文昌",
    "文曲",
    "天魁",
    "天鉞",
)

MALEFIC_STARS_ZH: tuple[str, ...] = (
    "擎羊",
    "陀羅",
    "火星",
    "鈴星",
    "地空",
    "地劫",
)

MVP_STARS_ZH: tuple[str, ...] = AUXILIARY_STARS_ZH + MALEFIC_STARS_ZH

# Phase 2 雜曜 — documented for AC; not placed by this module.
PHASE2_MISC_STARS_ZH: tuple[str, ...] = (
    "祿存",  # computed for 羊陀; exposed as star node in Phase 2
    "天馬",
    "紅鸞",
    "天喜",
    "孤辰",
    "寡宿",
    "華蓋",
    "咸池",
    "天空",
    "天刑",
    "天姚",
    "解神",
    "天哭",
    "天虛",
    "龍池",
    "鳳閣",
    "三台",
    "八座",
    "恩光",
    "天貴",
    "台輔",
    "封誥",
    "天官",
    "天福",
    "截空",
    "旬空",
)

AUXILIARY_STAR_IDS: dict[str, str] = {
    "左輔": "zuo_fu",
    "右弼": "you_bi",
    "文昌": "wen_chang",
    "文曲": "wen_qu",
    "天魁": "tian_kui",
    "天鉞": "tian_yue",
}

MALEFIC_STAR_IDS: dict[str, str] = {
    "擎羊": "qing_yang",
    "陀羅": "tuo_luo",
    "火星": "huo_xing",
    "鈴星": "ling_xing",
    "地空": "di_kong",
    "地劫": "di_jie",
}

STAR_IDS: dict[str, str] = {**AUXILIARY_STAR_IDS, **MALEFIC_STAR_IDS}

# 辰 / 戌 / 亥 anchors
_CHEN = 4
_XU = 10
_HAI = 11

# 年干 → (天魁 branch index, 天鉞 branch index)
_TIANKUI_TIANYUE: dict[int, tuple[int, int]] = {
    0: (1, 7),   # 甲 → 丑 / 未
    1: (0, 8),   # 乙 → 子 / 申
    2: (11, 9),  # 丙 → 亥 / 酉
    3: (11, 9),  # 丁 → 亥 / 酉
    4: (1, 7),   # 戊 → 丑 / 未
    5: (0, 8),   # 己 → 子 / 申
    6: (1, 7),   # 庚 → 丑 / 未
    7: (6, 2),   # 辛 → 午 / 寅
    8: (3, 5),   # 壬 → 卯 / 巳
    9: (3, 5),   # 癸 → 卯 / 巳
}

# 年干 → 祿存 branch index (羊陀 anchor; Phase 2 star)
_LUCUN: dict[int, int] = {
    0: 2,   # 甲 → 寅
    1: 3,   # 乙 → 卯
    2: 5,   # 丙 → 巳
    3: 6,   # 丁 → 午
    4: 5,   # 戊 → 巳
    5: 6,   # 己 → 午
    6: 8,   # 庚 → 申
    7: 9,   # 辛 → 酉
    8: 11,  # 壬 → 亥
    9: 0,   # 癸 → 子
}

# 年支 → (火星 start, 鈴星 start) by 三合局
# 寅午戌 / 申子辰 / 巳酉丑 / 亥卯未
_HUO_LING_START: dict[int, tuple[int, int]] = {
    # 寅午戌
    2: (1, 3),   # 寅 → 火丑 铃卯
    6: (1, 3),   # 午
    10: (1, 3),  # 戌
    # 申子辰
    8: (2, 10),  # 申 → 火寅 铃戌
    0: (2, 10),  # 子
    4: (2, 10),  # 辰
    # 巳酉丑
    5: (3, 10),  # 巳 → 火卯 铃戌
    9: (3, 10),  # 酉
    1: (3, 10),  # 丑
    # 亥卯未
    11: (9, 10),  # 亥 → 火酉 铃戌
    3: (9, 10),   # 卯
    7: (9, 10),   # 未
}

# Product tags for malefics used in Jordan Matrix alerts (NS-57/58).
MALEFIC_TAGS: dict[str, tuple[str, ...]] = {
    "擎羊": ("force", "conflict", "breakthrough"),
    "陀羅": ("entanglement", "delay", "stubborn_resistance"),
    "火星": ("impulse", "burnout", "sudden_heat"),
    "鈴星": ("shock", "alarm", "abrupt_signal"),
    "地空": ("void", "dissolution", "unmoored_plans"),
    "地劫": ("wealth_breaking", "structure_rupture", "volatility"),
}


class ZiWeiAuxiliaryStarError(ValueError):
    """Invalid year stem/branch, lunar month, or 時辰 for 輔煞 placement."""


@dataclass(frozen=True, slots=True)
class AuxStarPlacement:
    """One 輔星 or 煞星 on an earthly-branch cell.

    Attributes
    ----------
    name_zh:
        Traditional Chinese star name.
    star_id:
        Stable snake_case identifier for JSON / LLM grounding.
    star_class:
        ``auxiliary`` (輔星) or ``malefic`` (煞星).
    branch_index:
        Earthly-branch cell ``0–11`` (子…亥).
    branch:
        Earthly-branch character (地支).
    tags:
        Optional severity / semantics tags (malefics).
    """

    name_zh: str
    star_id: str
    star_class: StarClass
    branch_index: int
    branch: str
    tags: tuple[str, ...] = ()


@dataclass(frozen=True, slots=True)
class AuxiliaryStarChart:
    """Complete MVP 輔星 + 煞星 layout for one birth profile.

    Attributes
    ----------
    year_stem_index / year_branch_index:
        Birth-year 干支 indices.
    lunar_month:
        農曆 month ``1–12``.
    hour_branch_index:
        時辰 branch index ``0–11``.
    lu_cun_position:
        Internal 祿存 branch index used to place 擎羊 / 陀羅.
    stars:
        Mapping of Chinese star name → placement (MVP twelve only).
    """

    year_stem_index: int
    year_branch_index: int
    lunar_month: int
    hour_branch_index: int
    lu_cun_position: int
    stars: Mapping[str, AuxStarPlacement]

    @property
    def year_stem(self) -> str:
        """年干 character."""
        return STEMS_ZH[self.year_stem_index]

    @property
    def year_branch(self) -> str:
        """年支 character."""
        return BRANCHES_ZH[self.year_branch_index]

    @property
    def hour_branch(self) -> str:
        """時辰 地支 character."""
        return BRANCHES_ZH[self.hour_branch_index]

    @property
    def lu_cun_branch(self) -> str:
        """祿存 地支 (Phase 2 star; exposed for validation)."""
        return BRANCHES_ZH[self.lu_cun_position]


def _coerce_stem_index(stem: int | str) -> int:
    if isinstance(stem, str):
        if stem not in STEMS_ZH:
            raise ZiWeiAuxiliaryStarError(f"Unknown year stem: {stem!r}")
        return STEMS_ZH.index(stem)
    if not isinstance(stem, int) or isinstance(stem, bool):
        raise ZiWeiAuxiliaryStarError(f"year_stem must be int 0–9 or 天干, got {stem!r}")
    if not 0 <= stem <= 9:
        raise ZiWeiAuxiliaryStarError(f"year_stem index must be 0–9, got {stem}")
    return stem


def _coerce_branch_index(branch: int | str, *, label: str) -> int:
    if isinstance(branch, str):
        if branch not in BRANCHES_ZH:
            raise ZiWeiAuxiliaryStarError(f"Unknown {label} branch: {branch!r}")
        return BRANCHES_ZH.index(branch)
    if not isinstance(branch, int) or isinstance(branch, bool):
        raise ZiWeiAuxiliaryStarError(
            f"{label} must be int 0–11 or 地支, got {branch!r}"
        )
    if not 0 <= branch <= 11:
        raise ZiWeiAuxiliaryStarError(f"{label} index must be 0–11, got {branch}")
    return branch


def _coerce_lunar_month(lunar_month: int) -> int:
    if not isinstance(lunar_month, int) or isinstance(lunar_month, bool):
        raise ZiWeiAuxiliaryStarError(
            f"lunar_month must be int 1–12, got {lunar_month!r}"
        )
    if not 1 <= lunar_month <= 12:
        raise ZiWeiAuxiliaryStarError(f"lunar_month must be 1–12, got {lunar_month}")
    return lunar_month


def locate_zuofu(lunar_month: int) -> int:
    """Return 左輔 branch index: 辰上起正月，順數至生月."""
    month = _coerce_lunar_month(lunar_month)
    return (_CHEN + month - 1) % 12


def locate_youbi(lunar_month: int) -> int:
    """Return 右弼 branch index: 戌上起正月，逆數至生月."""
    month = _coerce_lunar_month(lunar_month)
    return (_XU - (month - 1)) % 12


def locate_wenchang(hour_branch: int | str) -> int:
    """Return 文昌 branch index: 戌上起子時，逆數至生時."""
    hour = _coerce_branch_index(hour_branch, label="hour_branch")
    return (_XU - hour) % 12


def locate_wenqu(hour_branch: int | str) -> int:
    """Return 文曲 branch index: 辰上起子時，順數至生時."""
    hour = _coerce_branch_index(hour_branch, label="hour_branch")
    return (_CHEN + hour) % 12


def locate_tiankui_tianyue(year_stem: int | str) -> tuple[int, int]:
    """Return ``(天魁, 天鉞)`` branch indices from year stem."""
    stem = _coerce_stem_index(year_stem)
    return _TIANKUI_TIANYUE[stem]


def locate_lucun(year_stem: int | str) -> int:
    """Return 祿存 branch index from year stem (羊陀 anchor)."""
    stem = _coerce_stem_index(year_stem)
    return _LUCUN[stem]


def locate_qingyang(year_stem: int | str) -> int:
    """Return 擎羊 branch index: 祿存顺一位."""
    return (locate_lucun(year_stem) + 1) % 12


def locate_tuoluo(year_stem: int | str) -> int:
    """Return 陀羅 branch index: 祿存逆一位."""
    return (locate_lucun(year_stem) - 1) % 12


def locate_huoxing_lingxing(
    year_branch: int | str,
    hour_branch: int | str,
) -> tuple[int, int]:
    """Return ``(火星, 鈴星)`` branch indices from year branch + 時辰."""
    yb = _coerce_branch_index(year_branch, label="year_branch")
    hour = _coerce_branch_index(hour_branch, label="hour_branch")
    huo_start, ling_start = _HUO_LING_START[yb]
    return (huo_start + hour) % 12, (ling_start + hour) % 12


def locate_dikong(hour_branch: int | str) -> int:
    """Return 地空 branch index: 亥上起子時，逆數至生時."""
    hour = _coerce_branch_index(hour_branch, label="hour_branch")
    return (_HAI - hour) % 12


def locate_dijie(hour_branch: int | str) -> int:
    """Return 地劫 branch index: 亥上起子時，順數至生時."""
    hour = _coerce_branch_index(hour_branch, label="hour_branch")
    return (_HAI + hour) % 12


def _placement(
    name_zh: str,
    star_class: StarClass,
    branch_index: int,
) -> AuxStarPlacement:
    tags = MALEFIC_TAGS.get(name_zh, ())
    return AuxStarPlacement(
        name_zh=name_zh,
        star_id=STAR_IDS[name_zh],
        star_class=star_class,
        branch_index=branch_index,
        branch=BRANCHES_ZH[branch_index],
        tags=tags,
    )


def place_auxiliary_stars(
    *,
    year_stem: int | str,
    year_branch: int | str,
    lunar_month: int,
    hour_branch: int | str,
) -> AuxiliaryStarChart:
    """Place all MVP 輔星 + 煞星 for a birth profile.

    Parameters
    ----------
    year_stem:
        Birth-year heavenly stem index ``0–9`` or 天干 character.
    year_branch:
        Birth-year earthly branch index ``0–11`` or 地支 character.
    lunar_month:
        Lunar calendar birth month ``1–12`` (閏月 use numeric month).
    hour_branch:
        時辰 branch index ``0–11`` or 地支 character.
    """
    stem_i = _coerce_stem_index(year_stem)
    branch_i = _coerce_branch_index(year_branch, label="year_branch")
    month = _coerce_lunar_month(lunar_month)
    hour_i = _coerce_branch_index(hour_branch, label="hour_branch")

    kui, yue = locate_tiankui_tianyue(stem_i)
    huo, ling = locate_huoxing_lingxing(branch_i, hour_i)
    lu = locate_lucun(stem_i)

    stars: dict[str, AuxStarPlacement] = {
        "左輔": _placement("左輔", "auxiliary", locate_zuofu(month)),
        "右弼": _placement("右弼", "auxiliary", locate_youbi(month)),
        "文昌": _placement("文昌", "auxiliary", locate_wenchang(hour_i)),
        "文曲": _placement("文曲", "auxiliary", locate_wenqu(hour_i)),
        "天魁": _placement("天魁", "auxiliary", kui),
        "天鉞": _placement("天鉞", "auxiliary", yue),
        "擎羊": _placement("擎羊", "malefic", (lu + 1) % 12),
        "陀羅": _placement("陀羅", "malefic", (lu - 1) % 12),
        "火星": _placement("火星", "malefic", huo),
        "鈴星": _placement("鈴星", "malefic", ling),
        "地空": _placement("地空", "malefic", locate_dikong(hour_i)),
        "地劫": _placement("地劫", "malefic", locate_dijie(hour_i)),
    }
    ordered = {name: stars[name] for name in MVP_STARS_ZH}
    return AuxiliaryStarChart(
        year_stem_index=stem_i,
        year_branch_index=branch_i,
        lunar_month=month,
        hour_branch_index=hour_i,
        lu_cun_position=lu,
        stars=ordered,
    )


def stars_by_branch(chart: AuxiliaryStarChart) -> dict[int, list[str]]:
    """Group MVP 輔煞 names by earthly-branch index."""
    grouped: dict[int, list[str]] = {i: [] for i in range(12)}
    for name in MVP_STARS_ZH:
        grouped[chart.stars[name].branch_index].append(name)
    return grouped


def serialize_auxiliary_stars(chart: AuxiliaryStarChart) -> dict[str, Any]:
    """Serialize MVP 輔星 / 煞星 for ``chart_json.ziwei``.

    Includes ``lu_cun_position`` for debugging 羊陀 and the documented
    Phase 2 雜曜 catalog (names only — not placed).
    """
    by_branch = stars_by_branch(chart)
    return {
        "algorithm": ALGORITHM_SOURCE,
        "year_stem": chart.year_stem,
        "year_stem_index": chart.year_stem_index,
        "year_branch": chart.year_branch,
        "year_branch_index": chart.year_branch_index,
        "lunar_month": chart.lunar_month,
        "hour_branch": chart.hour_branch,
        "hour_branch_index": chart.hour_branch_index,
        "lu_cun_position": chart.lu_cun_position,
        "lu_cun_branch": chart.lu_cun_branch,
        "auxiliary_stars": [
            {
                "id": chart.stars[name].star_id,
                "name": name,
                "name_zh": name,
                "class": "auxiliary",
                "branch_index": chart.stars[name].branch_index,
                "branch": chart.stars[name].branch,
            }
            for name in AUXILIARY_STARS_ZH
        ],
        "malefic_stars": [
            {
                "id": chart.stars[name].star_id,
                "name": name,
                "name_zh": name,
                "class": "malefic",
                "branch_index": chart.stars[name].branch_index,
                "branch": chart.stars[name].branch,
                "tags": list(chart.stars[name].tags),
            }
            for name in MALEFIC_STARS_ZH
        ],
        "by_branch": {str(i): list(names) for i, names in by_branch.items()},
        "mvp_set": list(MVP_STARS_ZH),
        "phase2_misc_stars": list(PHASE2_MISC_STARS_ZH),
    }


def star_set_catalog() -> dict[str, Any]:
    """Document MVP vs Phase 2 雜曜 sets (NS-16 acceptance)."""
    return {
        "mvp_auxiliary": [
            {"id": AUXILIARY_STAR_IDS[n], "name_zh": n, "class": "auxiliary"}
            for n in AUXILIARY_STARS_ZH
        ],
        "mvp_malefic": [
            {
                "id": MALEFIC_STAR_IDS[n],
                "name_zh": n,
                "class": "malefic",
                "tags": list(MALEFIC_TAGS.get(n, ())),
            }
            for n in MALEFIC_STARS_ZH
        ],
        "phase2_misc": [
            {"name_zh": n, "phase": 2, "placed_in_mvp": False}
            for n in PHASE2_MISC_STARS_ZH
        ],
        "notes": [
            "MVP places 6 輔星 + 6 煞星 listed in Product Spec §2.2 / NS-16.",
            "祿存 is computed for 擎羊/陀羅 but deferred as a visible node to Phase 2.",
            "Remaining 雜曜 (≥100 total with majors) ship with NS-57 star distribution.",
        ],
    }
