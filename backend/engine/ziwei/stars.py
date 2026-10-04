"""紫微 — ZWDS Star Distribution Engine (NS-57).

Product Spec §5.3 steps 4–9 / dual-engine vertical slice:

Compose NS-14→18 into one deterministic distribution pipeline so every
life domain carries its occupying stars for alerts + domain strategy
(NS-58):

    lunar params (or BirthInput)
      → 十二宮 anchor (NS-13/56)
      → 五行局 (NS-14)
      → 紫微 + 十四主星 (NS-15)
      → 輔星 / 煞星 incl. 地劫·地空 (NS-16)
      → 四化飛星 (NS-17)
      → 星曜亮度 (NS-18)
      → ``chart_json.ziwei.palaces[]`` with star nodes
         ``{id, class, brightness, tags, …}``

Jordan Matrix narrative: malefics such as 地劫 land in a domain so the
strategist can emit localized vulnerability JSON without recomputing
placements.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal, Mapping, Sequence

from engine.bazi.chart import BaziChart, BirthInput, cast_bazi_chart
from engine.calendar.stem_branch import BRANCHES_ZH, hour_branch_index
from engine.ziwei.auxiliary_stars import (
    AUXILIARY_STARS_ZH,
    MALEFIC_STARS_ZH,
    MALEFIC_TAGS,
    MVP_STARS_ZH,
    PHASE2_MISC_STARS_ZH,
    AuxiliaryStarChart,
    place_auxiliary_stars,
    serialize_auxiliary_stars,
)
from engine.ziwei.brightness import (
    annotate_major_stars,
    serialize_brightness,
    tag_stars_with_brightness,
)
from engine.ziwei.bureau import WuXingJu, determine_bureau, serialize_bureau
from engine.ziwei.major_stars import (
    MAJOR_STARS_ZH,
    MajorStarChart,
    place_major_stars,
    serialize_major_stars,
)
from engine.ziwei.palaces import (
    PALACE_NAMES_ZH,
    PalaceLayout,
    layout_palaces,
    serialize_palace_layout,
)
from engine.ziwei.sihua import (
    DEFAULT_SCHOOL,
    SiHuaChart,
    compute_sihua,
    serialize_sihua,
    tag_stars_with_sihua,
)

STAR_DISTRIBUTION_SCHEMA = "ziwei_star_distribution"
STAR_DISTRIBUTION_VERSION = 1

ALGORITHM_SOURCE = (
    "NS-57 ZWDS Star Distribution = "
    "NS-13/56 十二宮 + NS-14 五行局 + NS-15 十四主星 + "
    "NS-16 輔煞(地劫/地空…) + NS-17 四化 + NS-18 亮度 → "
    "chart_json.ziwei.palaces[]"
)

StarClass = Literal["major", "auxiliary", "malefic", "misc"]

# Phase-2 雜曜 IDs for JSON / LLM grounding (祿存 promoted from NS-16).
MISC_STAR_IDS: dict[str, str] = {
    "祿存": "lu_cun",
    "天馬": "tian_ma",
    "紅鸞": "hong_luan",
    "天喜": "tian_xi",
    "孤辰": "gu_chen",
    "寡宿": "gua_su",
    "華蓋": "hua_gai",
    "咸池": "xian_chi",
    "天空": "tian_kong",
    "天刑": "tian_xing",
    "天姚": "tian_yao",
    "解神": "jie_shen",
    "天哭": "tian_ku",
    "天虛": "tian_xu",
    "龍池": "long_chi",
    "鳳閣": "feng_ge",
    "三台": "san_tai",
    "八座": "ba_zuo",
    "恩光": "en_guang",
    "天貴": "tian_gui",
    "台輔": "tai_fu",
    "封誥": "feng_gao",
    "天官": "tian_guan",
    "天福": "tian_fu_misc",
    "截空": "jie_kong",
    "旬空": "xun_kong",
}

# Soft tags for misc stars used by domain alerts (not malefic severity).
MISC_STAR_TAGS: dict[str, tuple[str, ...]] = {
    "祿存": ("resource", "wealth_anchor"),
    "天馬": ("mobility", "travel"),
    "紅鸞": ("romance", "celebration"),
    "天喜": ("joy", "social_lift"),
    "孤辰": ("solitude", "independence"),
    "寡宿": ("withdrawal", "boundary"),
    "華蓋": ("refinement", "solitary_craft"),
    "咸池": ("desire", "attraction"),
    "天空": ("emptiness", "open_space"),
    "天刑": ("discipline", "constraint"),
    "天姚": ("charm", "allure"),
    "解神": ("relief", "resolution"),
    "天哭": ("grief_signal", "release"),
    "天虛": ("hollow", "reset"),
    "龍池": ("talent", "artistry"),
    "鳳閣": ("elegance", "presentation"),
    "三台": ("support", "elevation"),
    "八座": ("entourage", "backing"),
    "恩光": ("favor", "recognition"),
    "天貴": ("patronage", "status"),
    "台輔": ("aide", "counsel"),
    "封誥": ("title", "formal_honor"),
    "天官": ("office", "public_role"),
    "天福": ("blessing", "ease"),
    "截空": ("cutoff", "gap"),
    "旬空": ("void_span", "pause"),
}

# Malefics surfaced in NS-57/58 domain alerts (AC).
ALERT_MALEFICS_ZH: tuple[str, ...] = (
    "地劫",
    "地空",
    "擎羊",
    "陀羅",
    "火星",
    "鈴星",
)

# 年支 → 天馬 (驛馬)
_TIANMA_BY_YEAR_BRANCH: dict[int, int] = {
    # 寅午戌 → 申
    2: 8,
    6: 8,
    10: 8,
    # 申子辰 → 寅
    8: 2,
    0: 2,
    4: 2,
    # 巳酉丑 → 亥
    5: 11,
    9: 11,
    1: 11,
    # 亥卯未 → 巳
    11: 5,
    3: 5,
    7: 5,
}

# 年支三合 group → (孤辰, 寡宿, 華蓋, 咸池)
_YEAR_GROUP_MISC: dict[int, tuple[int, int, int, int]] = {
    # 寅卯辰
    2: (5, 1, 10, 3),  # 巳 丑 戌 卯
    3: (5, 1, 10, 3),
    4: (5, 1, 10, 3),
    # 巳午未
    5: (8, 4, 7, 6),  # 申 辰 未 午
    6: (8, 4, 7, 6),
    7: (8, 4, 7, 6),
    # 申酉戌
    8: (11, 7, 4, 9),  # 亥 未 辰 酉
    9: (11, 7, 4, 9),
    10: (11, 7, 4, 9),
    # 亥子丑
    11: (2, 10, 1, 0),  # 寅 戌 丑 子
    0: (2, 10, 1, 0),
    1: (2, 10, 1, 0),
}


class ZiWeiStarDistributionError(ValueError):
    """Invalid lunar / birth input for ZWDS star distribution."""


@dataclass(frozen=True, slots=True)
class DistributedStar:
    """One star node sitting in a palace / earthly-branch cell.

    Attributes
    ----------
    name_zh:
        Traditional Chinese star name.
    star_id:
        Stable snake_case id for JSON / LLM grounding.
    star_class:
        ``major`` / ``auxiliary`` / ``malefic`` / ``misc``.
    branch_index:
        Earthly-branch cell ``0–11`` (子…亥).
    branch:
        地支 character.
    tags:
        Severity / semantics tags (malefics + misc).
    brightness:
        Optional 廟旺…陷 payload (majors only when looked up).
    sihua:
        Optional birth-year 四化 payload.
    """

    name_zh: str
    star_id: str
    star_class: StarClass
    branch_index: int
    branch: str
    tags: tuple[str, ...] = ()
    brightness: Mapping[str, Any] | None = None
    sihua: Mapping[str, Any] | None = None

    def to_dict(self) -> dict[str, Any]:
        """Serialize for ``palaces[].stars[]`` (AC shape)."""
        return {
            "id": self.star_id,
            "name": self.name_zh,
            "name_zh": self.name_zh,
            "class": self.star_class,
            "branch_index": self.branch_index,
            "branch": self.branch,
            "brightness": (
                dict(self.brightness) if self.brightness is not None else None
            ),
            "tags": list(self.tags),
            "sihua": dict(self.sihua) if self.sihua is not None else None,
        }


@dataclass(frozen=True, slots=True)
class StarDistribution:
    """Full star map across the twelve domains (NS-57).

    Attributes
    ----------
    lunar_month / lunar_day:
        農曆 month ``1–12`` and day ``1–30``.
    hour_branch_index:
        時辰 branch index.
    year_stem_index / year_branch_index:
        Birth-year 干支 indices for 輔煞 + 四化.
    palaces:
        :class:`PalaceLayout` ring.
    bureau:
        五行局.
    majors / auxiliaries / sihua:
        Underlying NS-15…17 charts.
    stars:
        Flat list of all distributed star nodes (majors + MVP + misc).
    school:
        四化 school key.
    """

    lunar_month: int
    lunar_day: int
    hour_branch_index: int
    year_stem_index: int
    year_branch_index: int
    palaces: PalaceLayout
    bureau: WuXingJu
    majors: MajorStarChart
    auxiliaries: AuxiliaryStarChart
    sihua: SiHuaChart
    stars: tuple[DistributedStar, ...]
    school: str

    @property
    def ming_gong_position(self) -> int:
        """命宮 earthly-branch index."""
        return self.palaces.ming_gong_position

    @property
    def zi_wei_position(self) -> int:
        """紫微 earthly-branch index."""
        return self.majors.zi_wei_position

    @property
    def hour_branch(self) -> str:
        """時辰 地支 character."""
        return BRANCHES_ZH[self.hour_branch_index]


def _coerce_lunar_month(month: int) -> int:
    if not isinstance(month, int) or isinstance(month, bool):
        raise ZiWeiStarDistributionError(
            f"lunar_month must be int 1–12, got {month!r}"
        )
    if not 1 <= month <= 12:
        raise ZiWeiStarDistributionError(f"lunar_month must be 1–12, got {month}")
    return month


def _coerce_lunar_day(day: int) -> int:
    if not isinstance(day, int) or isinstance(day, bool):
        raise ZiWeiStarDistributionError(
            f"lunar_day must be int 1–30, got {day!r}"
        )
    if not 1 <= day <= 30:
        raise ZiWeiStarDistributionError(f"lunar_day must be 1–30, got {day}")
    return day


def _coerce_branch_index(branch: int | str, *, label: str) -> int:
    if isinstance(branch, str):
        if branch not in BRANCHES_ZH:
            raise ZiWeiStarDistributionError(f"Unknown {label}: {branch!r}")
        return BRANCHES_ZH.index(branch)
    if not isinstance(branch, int) or isinstance(branch, bool):
        raise ZiWeiStarDistributionError(
            f"{label} must be int 0–11 or 地支, got {branch!r}"
        )
    if not 0 <= branch <= 11:
        raise ZiWeiStarDistributionError(f"{label} index must be 0–11, got {branch}")
    return branch


def _coerce_stem_index(stem: int | str) -> int:
    from engine.calendar.stem_branch import STEMS_ZH

    if isinstance(stem, str):
        if stem not in STEMS_ZH:
            raise ZiWeiStarDistributionError(f"Unknown year stem: {stem!r}")
        return STEMS_ZH.index(stem)
    if not isinstance(stem, int) or isinstance(stem, bool):
        raise ZiWeiStarDistributionError(
            f"year_stem must be int 0–9 or 天干, got {stem!r}"
        )
    if not 0 <= stem <= 9:
        raise ZiWeiStarDistributionError(f"year_stem index must be 0–9, got {stem}")
    return stem


# ---------------------------------------------------------------------------
# Phase-2 雜曜 placement (deterministic classical / 中州 common)
# ---------------------------------------------------------------------------


def locate_hongluan(year_branch: int) -> int:
    """紅鸞: 卯上起子年，逆數至生年支."""
    return (3 - year_branch) % 12


def locate_tianxi(year_branch: int) -> int:
    """天喜: opposite palace of 紅鸞."""
    return (locate_hongluan(year_branch) + 6) % 12


def locate_tianma(year_branch: int) -> int:
    """天馬 (驛馬) from year 地支 三合."""
    return _TIANMA_BY_YEAR_BRANCH[year_branch]


def locate_guchen(year_branch: int) -> int:
    """孤辰 from year-branch group."""
    return _YEAR_GROUP_MISC[year_branch][0]


def locate_guasu(year_branch: int) -> int:
    """寡宿 from year-branch group."""
    return _YEAR_GROUP_MISC[year_branch][1]


def locate_huagai(year_branch: int) -> int:
    """華蓋 from year-branch 三合."""
    return _YEAR_GROUP_MISC[year_branch][2]


def locate_xianchi(year_branch: int) -> int:
    """咸池 from year-branch 三合."""
    return _YEAR_GROUP_MISC[year_branch][3]


def locate_tiankong_misc(year_branch: int) -> int:
    """天空: 戌上起子年，順數至生年支 (common 三合)."""
    return (10 + year_branch) % 12


def locate_tianxing(year_branch: int) -> int:
    """天刑: 酉上起子年，順數至生年支."""
    return (9 + year_branch) % 12


def locate_tianyao(year_branch: int) -> int:
    """天姚: 丑上起子年，順數至生年支."""
    return (1 + year_branch) % 12


def locate_jieshen(lunar_month: int) -> int:
    """解神: 申上起正月，隔一位順數至生月."""
    # Classical: 申酉戌亥子丑寅卯辰巳午未 for months 1–12
    return (8 + (lunar_month - 1)) % 12


def locate_tianku(year_branch: int) -> int:
    """天哭: 午上起子年，逆數至生年支."""
    return (6 - year_branch) % 12


def locate_tianxu(year_branch: int) -> int:
    """天虛: 午上起子年，順數至生年支."""
    return (6 + year_branch) % 12


def locate_longchi(year_branch: int) -> int:
    """龍池: 辰上起子年，順數至生年支."""
    return (4 + year_branch) % 12


def locate_fengge(year_branch: int) -> int:
    """鳳閣: 戌上起子年，逆數至生年支."""
    return (10 - year_branch) % 12


def locate_santai(zuofu_branch: int, lunar_day: int) -> int:
    """三台: 由左輔起，順數至生日 (day−1 steps)."""
    return (zuofu_branch + lunar_day - 1) % 12


def locate_bazuo(youbi_branch: int, lunar_day: int) -> int:
    """八座: 由右弼起，逆數至生日 (day−1 steps)."""
    return (youbi_branch - (lunar_day - 1)) % 12


def locate_enguang(wenchang_branch: int, lunar_day: int) -> int:
    """恩光: 由文昌起，順數至生日再退一."""
    return (wenchang_branch + lunar_day - 2) % 12


def locate_tiangui_misc(wenqu_branch: int, lunar_day: int) -> int:
    """天貴: 由文曲起，順數至生日再退一."""
    return (wenqu_branch + lunar_day - 2) % 12


def locate_taifu(hour_branch: int) -> int:
    """台輔: 午上起子時，順數至生時."""
    return (6 + hour_branch) % 12


def locate_fenggao(hour_branch: int) -> int:
    """封誥: 寅上起子時，順數至生時."""
    return (2 + hour_branch) % 12


# 年干 → 天官 / 天福 (common 中州)
_TIANGUAN: dict[int, int] = {
    0: 7,   # 甲→未
    1: 4,   # 乙→辰
    2: 5,   # 丙→巳
    3: 3,   # 丁→卯
    4: 7,   # 戊→未
    5: 9,   # 己→酉
    6: 11,  # 庚→亥
    7: 9,   # 辛→酉
    8: 10,  # 壬→戌
    9: 6,   # 癸→午
}

_TIANFU_MISC: dict[int, int] = {
    0: 2,   # 甲→寅
    1: 1,   # 乙→丑
    2: 11,  # 丙→亥
    3: 11,  # 丁→亥
    4: 3,   # 戊→卯
    5: 3,   # 己→卯
    6: 5,   # 庚→巳
    7: 5,   # 辛→巳
    8: 6,   # 壬→午
    9: 6,   # 癸→午
}

# 旬空: 甲子旬空戌亥 … keyed by year stem+branch pair via (year_ganzhi_index //)
# Approximate: from year branch group — 戌亥 / 申酉 / 午未 / 辰巳 / 寅卯 / 子丑
_XUNKONG_PAIR: dict[int, tuple[int, int]] = {
    # year branch mod mapping via stem-branch sexagenary position is ideal;
    # use year_branch // 2 style classical table on 地支 alone as MVP proxy:
    0: (10, 11),  # 子 → 戌亥 (甲子旬)
    1: (10, 11),
    2: (8, 9),
    3: (8, 9),
    4: (6, 7),
    5: (6, 7),
    6: (4, 5),
    7: (4, 5),
    8: (2, 3),
    9: (2, 3),
    10: (0, 1),
    11: (0, 1),
}


def _misc_node(name_zh: str, branch_index: int) -> DistributedStar:
    return DistributedStar(
        name_zh=name_zh,
        star_id=MISC_STAR_IDS[name_zh],
        star_class="misc",
        branch_index=branch_index,
        branch=BRANCHES_ZH[branch_index],
        tags=MISC_STAR_TAGS.get(name_zh, ()),
    )


def place_misc_stars(
    *,
    year_stem: int,
    year_branch: int,
    lunar_month: int,
    lunar_day: int,
    hour_branch: int,
    lu_cun_position: int,
    zuofu_branch: int,
    youbi_branch: int,
    wenchang_branch: int,
    wenqu_branch: int,
) -> list[DistributedStar]:
    """Place Phase-2 雜曜 with classical deterministic formulas.

    Includes 祿存 (promoted from NS-16 internal) plus the catalog in
    :data:`PHASE2_MISC_STARS_ZH`. 截空 mirrors 旬空 second void cell.
    """
    guchen, guasu, huagai, xianchi = _YEAR_GROUP_MISC[year_branch]
    xun_a, xun_b = _XUNKONG_PAIR[year_branch]
    nodes = [
        _misc_node("祿存", lu_cun_position),
        _misc_node("天馬", locate_tianma(year_branch)),
        _misc_node("紅鸞", locate_hongluan(year_branch)),
        _misc_node("天喜", locate_tianxi(year_branch)),
        _misc_node("孤辰", guchen),
        _misc_node("寡宿", guasu),
        _misc_node("華蓋", huagai),
        _misc_node("咸池", xianchi),
        _misc_node("天空", locate_tiankong_misc(year_branch)),
        _misc_node("天刑", locate_tianxing(year_branch)),
        _misc_node("天姚", locate_tianyao(year_branch)),
        _misc_node("解神", locate_jieshen(lunar_month)),
        _misc_node("天哭", locate_tianku(year_branch)),
        _misc_node("天虛", locate_tianxu(year_branch)),
        _misc_node("龍池", locate_longchi(year_branch)),
        _misc_node("鳳閣", locate_fengge(year_branch)),
        _misc_node("三台", locate_santai(zuofu_branch, lunar_day)),
        _misc_node("八座", locate_bazuo(youbi_branch, lunar_day)),
        _misc_node("恩光", locate_enguang(wenchang_branch, lunar_day)),
        _misc_node("天貴", locate_tiangui_misc(wenqu_branch, lunar_day)),
        _misc_node("台輔", locate_taifu(hour_branch)),
        _misc_node("封誥", locate_fenggao(hour_branch)),
        _misc_node("天官", _TIANGUAN[year_stem]),
        _misc_node("天福", _TIANFU_MISC[year_stem]),
        _misc_node("旬空", xun_a),
        _misc_node("截空", xun_b),
    ]
    # Ensure catalog coverage: every PHASE2 name has a node.
    placed_names = {n.name_zh for n in nodes}
    missing = [n for n in PHASE2_MISC_STARS_ZH if n not in placed_names]
    if missing:
        raise ZiWeiStarDistributionError(
            f"Missing Phase-2 misc placements: {missing}"
        )
    return nodes


def _star_rows_from_charts(
    majors: MajorStarChart,
    auxiliaries: AuxiliaryStarChart,
    sihua: SiHuaChart,
    misc: Sequence[DistributedStar],
) -> list[dict[str, Any]]:
    """Build tagged star dicts (majors + MVP aux/malefic + misc)."""
    majors_payload = serialize_major_stars(majors)["major_stars"]
    aux_payload = serialize_auxiliary_stars(auxiliaries)
    mvp_rows = aux_payload["auxiliary_stars"] + aux_payload["malefic_stars"]

    majors_tagged = tag_stars_with_sihua(majors_payload, sihua)
    majors_tagged = tag_stars_with_brightness(majors_tagged)
    mvp_tagged = tag_stars_with_sihua(mvp_rows, sihua)
    mvp_tagged = tag_stars_with_brightness(mvp_tagged)

    misc_rows = [
        {
            "id": m.star_id,
            "name": m.name_zh,
            "name_zh": m.name_zh,
            "class": m.star_class,
            "branch_index": m.branch_index,
            "branch": m.branch,
            "tags": list(m.tags),
        }
        for m in misc
    ]
    misc_tagged = tag_stars_with_sihua(misc_rows, sihua)
    misc_tagged = tag_stars_with_brightness(misc_tagged)
    return majors_tagged + mvp_tagged + misc_tagged


def _rows_to_distributed(rows: Sequence[Mapping[str, Any]]) -> tuple[DistributedStar, ...]:
    out: list[DistributedStar] = []
    for row in rows:
        name = str(row.get("name_zh") or row.get("name"))
        star_class = str(row.get("class") or "misc")
        tags_raw = row.get("tags") or ()
        if star_class == "malefic" and not tags_raw:
            tags_raw = MALEFIC_TAGS.get(name, ())
        brightness = row.get("brightness")
        sihua = row.get("sihua")
        out.append(
            DistributedStar(
                name_zh=name,
                star_id=str(row.get("id") or row.get("star_id")),
                star_class=star_class,  # type: ignore[arg-type]
                branch_index=int(row["branch_index"]),
                branch=str(row["branch"]),
                tags=tuple(tags_raw),
                brightness=brightness if isinstance(brightness, Mapping) else None,
                sihua=sihua if isinstance(sihua, Mapping) else None,
            )
        )
    return tuple(out)


def distribute_stars(
    *,
    lunar_month: int,
    lunar_day: int,
    hour_branch: int | str,
    year_stem: int | str,
    year_branch: int | str,
    school: str = DEFAULT_SCHOOL,
    custom_table: Mapping[str, Mapping[str, str]] | None = None,
    include_misc: bool = True,
) -> StarDistribution:
    """Distribute majors + minors from lunar parameters (NS-57).

    Parameters
    ----------
    lunar_month / lunar_day:
        農曆 month ``1–12`` and day ``1–30`` (閏月 use numeric month).
    hour_branch:
        時辰 index ``0–11`` or 地支.
    year_stem / year_branch:
        Birth-year 天干地支 (index or character).
    school / custom_table:
        四化派別 (default 中州派).
    include_misc:
        When True (default), also place Phase-2 雜曜 catalog.
    """
    month = _coerce_lunar_month(lunar_month)
    day = _coerce_lunar_day(lunar_day)
    hour_i = _coerce_branch_index(hour_branch, label="hour_branch")
    stem_i = _coerce_stem_index(year_stem)
    branch_i = _coerce_branch_index(year_branch, label="year_branch")

    try:
        palaces = layout_palaces(month, hour_branch=hour_i)
        bureau = determine_bureau(stem_i, palaces.ming_gong_position)
        majors = place_major_stars(bureau.number, day)
        auxiliaries = place_auxiliary_stars(
            year_stem=stem_i,
            year_branch=branch_i,
            lunar_month=month,
            hour_branch=hour_i,
        )
        sihua = compute_sihua(
            stem_i,
            school=school,
            custom_table=custom_table,
        )
    except Exception as exc:  # module-specific ValueErrors
        raise ZiWeiStarDistributionError(str(exc)) from exc

    misc: list[DistributedStar] = []
    if include_misc:
        misc = place_misc_stars(
            year_stem=stem_i,
            year_branch=branch_i,
            lunar_month=month,
            lunar_day=day,
            hour_branch=hour_i,
            lu_cun_position=auxiliaries.lu_cun_position,
            zuofu_branch=auxiliaries.stars["左輔"].branch_index,
            youbi_branch=auxiliaries.stars["右弼"].branch_index,
            wenchang_branch=auxiliaries.stars["文昌"].branch_index,
            wenqu_branch=auxiliaries.stars["文曲"].branch_index,
        )

    rows = _star_rows_from_charts(majors, auxiliaries, sihua, misc)
    stars = _rows_to_distributed(rows)
    return StarDistribution(
        lunar_month=month,
        lunar_day=day,
        hour_branch_index=hour_i,
        year_stem_index=stem_i,
        year_branch_index=branch_i,
        palaces=palaces,
        bureau=bureau,
        majors=majors,
        auxiliaries=auxiliaries,
        sihua=sihua,
        stars=stars,
        school=sihua.school,
    )


def distribute_stars_from_birth(
    birth: BirthInput,
    *,
    school: str = DEFAULT_SCHOOL,
    bazi: BaziChart | None = None,
    custom_table: Mapping[str, Mapping[str, str]] | None = None,
    include_misc: bool = True,
) -> StarDistribution:
    """Distribute stars from a full birth payload (TST → lunar → stars)."""
    chart_bazi = bazi or cast_bazi_chart(birth)
    lunar = chart_bazi.lunar_date
    tst = chart_bazi.true_solar.true_solar_datetime
    hour_br = hour_branch_index(tst.hour, tst.minute)
    year = chart_bazi.pillars.year.ganzhi
    return distribute_stars(
        lunar_month=lunar.month,
        lunar_day=lunar.day,
        hour_branch=hour_br,
        year_stem=year.stem_index,
        year_branch=year.branch_index,
        school=school,
        custom_table=custom_table,
        include_misc=include_misc,
    )


def stars_by_palace(
    distribution: StarDistribution,
) -> dict[str, list[DistributedStar]]:
    """Group distributed stars by palace name (命宮…父母)."""
    branch_to_palace = {
        slot.branch_index: slot.name_zh for slot in distribution.palaces.palaces
    }
    grouped: dict[str, list[DistributedStar]] = {n: [] for n in PALACE_NAMES_ZH}
    for star in distribution.stars:
        palace = branch_to_palace[star.branch_index]
        grouped[palace].append(star)
    return grouped


def malefics_in_domains(
    distribution: StarDistribution,
) -> dict[str, list[dict[str, Any]]]:
    """Return alert malefics keyed by palace domain (Jordan Matrix feed)."""
    by_palace = stars_by_palace(distribution)
    domain_of = {
        slot.name_zh: slot.domain for slot in distribution.palaces.palaces
    }
    out: dict[str, list[dict[str, Any]]] = {}
    for palace_name, stars in by_palace.items():
        hits = [
            s.to_dict()
            for s in stars
            if s.name_zh in ALERT_MALEFICS_ZH
        ]
        if hits:
            out[domain_of[palace_name]] = hits
    return out


def serialize_star_distribution(
    distribution: StarDistribution,
) -> dict[str, Any]:
    """Serialize full distribution for API / snapshot / LLM grounding.

    Each of the 12 palaces lists occupying stars with ``id``, ``class``,
    ``brightness``, and ``tags`` (NS-57 acceptance).
    """
    palaces_payload = serialize_palace_layout(distribution.palaces)
    majors_payload = serialize_major_stars(distribution.majors)
    aux_payload = serialize_auxiliary_stars(distribution.auxiliaries)
    sihua_payload = serialize_sihua(distribution.sihua)
    brightness_payload = serialize_brightness(
        annotate_major_stars(distribution.majors)
    )

    stars_by_branch: dict[int, list[dict[str, Any]]] = {i: [] for i in range(12)}
    for star in distribution.stars:
        stars_by_branch[star.branch_index].append(star.to_dict())

    palaces_with_stars: list[dict[str, Any]] = []
    for slot in palaces_payload["palaces"]:
        row = dict(slot)
        row["stars"] = list(stars_by_branch[int(slot["branch_index"])])
        palaces_with_stars.append(row)

    mvp_count = len(MAJOR_STARS_ZH) + len(MVP_STARS_ZH)
    misc_count = sum(1 for s in distribution.stars if s.star_class == "misc")

    return {
        "version": STAR_DISTRIBUTION_VERSION,
        "schema": STAR_DISTRIBUTION_SCHEMA,
        "algorithm": ALGORITHM_SOURCE,
        "calendar": "lunar_shichen",
        "sihua_school": distribution.school,
        "lunar_month": distribution.lunar_month,
        "lunar_day": distribution.lunar_day,
        "hour_branch": distribution.hour_branch,
        "hour_branch_index": distribution.hour_branch_index,
        "year_stem_index": distribution.year_stem_index,
        "year_branch_index": distribution.year_branch_index,
        "ming_gong_position": distribution.ming_gong_position,
        "shen_gong_position": distribution.palaces.shen_gong_position,
        "zi_wei_position": distribution.zi_wei_position,
        "wuxing_ju": serialize_bureau(distribution.bureau),
        "star_counts": {
            "major": len(MAJOR_STARS_ZH),
            "mvp_auxiliary": len(AUXILIARY_STARS_ZH),
            "mvp_malefic": len(MALEFIC_STARS_ZH),
            "misc": misc_count,
            "total": len(distribution.stars),
            "mvp_total": mvp_count,
        },
        "alert_malefics": list(ALERT_MALEFICS_ZH),
        "malefics_by_domain": malefics_in_domains(distribution),
        "palaces": palaces_with_stars,
        "major_stars": majors_payload["major_stars"],
        "auxiliary_stars": aux_payload["auxiliary_stars"],
        "malefic_stars": aux_payload["malefic_stars"],
        "sihua": sihua_payload,
        "brightness": brightness_payload,
        "layout": {
            "lunar_month": distribution.lunar_month,
            "lunar_day": distribution.lunar_day,
            "hour_branch": distribution.hour_branch,
            "ming_gong_branch": distribution.palaces.ming_gong_branch,
            "shen_gong_branch": distribution.palaces.shen_gong_branch,
        },
    }


def to_chart_json_ziwei_stars(distribution: StarDistribution) -> dict[str, Any]:
    """Build the star-filled fragment for ``charts.chart_json.ziwei``.

    Fills ``palaces[]`` with occupying stars — the NS-57 persistence
    contract for domain strategist / SwiftUI grid.
    """
    payload = serialize_star_distribution(distribution)
    return {
        "version": STAR_DISTRIBUTION_VERSION,
        "schema": "ziwei_stars",
        "calendar": "lunar_shichen",
        "algorithm": ALGORITHM_SOURCE,
        "sihua_school": payload["sihua_school"],
        "ming_gong_position": payload["ming_gong_position"],
        "shen_gong_position": payload["shen_gong_position"],
        "zi_wei_position": payload["zi_wei_position"],
        "wuxing_ju": payload["wuxing_ju"],
        "palaces": payload["palaces"],
        "malefics_by_domain": payload["malefics_by_domain"],
        "star_counts": payload["star_counts"],
        "layout": payload["layout"],
    }


def star_catalog() -> dict[str, Any]:
    """Document distributed star sets for API / docs."""
    return {
        "majors": list(MAJOR_STARS_ZH),
        "mvp_auxiliary": list(AUXILIARY_STARS_ZH),
        "mvp_malefic": list(MALEFIC_STARS_ZH),
        "alert_malefics": list(ALERT_MALEFICS_ZH),
        "phase2_misc": list(PHASE2_MISC_STARS_ZH),
        "misc_ids": dict(MISC_STAR_IDS),
        "notes": [
            "NS-57 composes NS-14…18 and places Phase-2 雜曜 deterministically.",
            "Malefics 地劫 / 地空 feed Jordan Matrix domain alerts (NS-58).",
            "Brightness applies to 十四主星; aux/malefic/misc get brightness null.",
        ],
    }
