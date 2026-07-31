"""Stem-branch layer — 天干地支 + 納音五行 (shared by 八字 and 紫微).

Product Spec §5.2 places a Stem-Branch Layer above the calendar engine so
year / month / day / hour pillars and 納音 stay consistent for both engines.

Inputs
------
Callers should pass a **corrected** birth datetime (真太陽時 from NS-07).
Year and month pillars resolve against 北京時間 節氣 boundaries (NS-06);
the hour pillar uses the same clock's 時辰.

Algorithm sources
-----------------
- Year 干支: solar year anchored at 立春; ``(year - 4) % 60`` sexagenary index
- Month 干支: opening 節 → 地支; 天干 via 五虎遁 from year stem
- Day 干支: 壽星天文曆 via ``sxtwl`` (same engine as NS-05 / NS-06)
- Hour 干支: 時辰 branch + 五鼠遁 from day stem
- 納音: classic 60 甲子 → element table
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
from enum import Enum
from typing import Any, Literal, Mapping
from zoneinfo import ZoneInfo

import sxtwl

from engine.calendar.solar_terms import (
    BEIJING_TZ,
    YEAR_MAX,
    YEAR_MIN,
    SolarTermError,
    month_pillar_jie,
    solar_terms_for_year,
)

ALGORITHM_SOURCE = (
    "立春/節 boundaries (NS-06) + 五虎遁/五鼠遁 + "
    "壽星天文曆 day 干支 via sxtwl + classic 納音 table"
)

# ---------------------------------------------------------------------------
# Catalogs (Traditional Chinese)
# ---------------------------------------------------------------------------

STEMS_ZH: tuple[str, ...] = (
    "甲",
    "乙",
    "丙",
    "丁",
    "戊",
    "己",
    "庚",
    "辛",
    "壬",
    "癸",
)

BRANCHES_ZH: tuple[str, ...] = (
    "子",
    "丑",
    "寅",
    "卯",
    "辰",
    "巳",
    "午",
    "未",
    "申",
    "酉",
    "戌",
    "亥",
)

# Stem / branch → 五行 (stem uses yin/yang pair mapping).
STEM_ELEMENT_ZH: tuple[str, ...] = (
    "木",
    "木",
    "火",
    "火",
    "土",
    "土",
    "金",
    "金",
    "水",
    "水",
)

BRANCH_ELEMENT_ZH: tuple[str, ...] = (
    "水",  # 子
    "土",  # 丑
    "木",  # 寅
    "木",  # 卯
    "土",  # 辰
    "火",  # 巳
    "火",  # 午
    "土",  # 未
    "金",  # 申
    "金",  # 酉
    "土",  # 戌
    "水",  # 亥
)

# UI metadata — ink-wash friendly palette (not purple/default AI chrome).
ELEMENT_COLORS: dict[str, dict[str, str]] = {
    "木": {
        "key": "wood",
        "name_zh": "木",
        "name_en": "Wood",
        "hex": "#2F6B4F",
    },
    "火": {
        "key": "fire",
        "name_zh": "火",
        "name_en": "Fire",
        "hex": "#C41E3A",  # 硃紅
    },
    "土": {
        "key": "earth",
        "name_zh": "土",
        "name_en": "Earth",
        "hex": "#C2A15A",
    },
    "金": {
        "key": "metal",
        "name_zh": "金",
        "name_en": "Metal",
        "hex": "#D4AF37",  # gold accent
    },
    "水": {
        "key": "water",
        "name_zh": "水",
        "name_en": "Water",
        "hex": "#1B3A4B",
    },
}

# 節 index (壽星 order) → month 地支 index. 立春→寅 … 小寒→丑.
_JIE_TO_BRANCH: dict[int, int] = {
    3: 2,  # 立春 → 寅
    5: 3,  # 驚蟄 → 卯
    7: 4,  # 清明 → 辰
    9: 5,  # 立夏 → 巳
    11: 6,  # 芒種 → 午
    13: 7,  # 小暑 → 未
    15: 8,  # 立秋 → 申
    17: 9,  # 白露 → 酉
    19: 10,  # 寒露 → 戌
    21: 11,  # 立冬 → 亥
    23: 0,  # 大雪 → 子
    1: 1,  # 小寒 → 丑
}

# 五虎遁: year stem index → 寅-month stem index.
_YEAR_STEM_TO_YIN_MONTH_STEM: dict[int, int] = {
    0: 2,  # 甲 → 丙寅
    5: 2,  # 己 → 丙寅
    1: 4,  # 乙 → 戊寅
    6: 4,  # 庚 → 戊寅
    2: 6,  # 丙 → 庚寅
    7: 6,  # 辛 → 庚寅
    3: 8,  # 丁 → 壬寅
    8: 8,  # 壬 → 壬寅
    4: 0,  # 戊 → 甲寅
    9: 0,  # 癸 → 甲寅
}

# 五鼠遁: day stem index → 子-hour stem index.
_DAY_STEM_TO_ZI_HOUR_STEM: dict[int, int] = {
    0: 0,  # 甲 → 甲子
    5: 0,  # 己 → 甲子
    1: 2,  # 乙 → 丙子
    6: 2,  # 庚 → 丙子
    2: 4,  # 丙 → 戊子
    7: 4,  # 辛 → 戊子
    3: 6,  # 丁 → 庚子
    8: 6,  # 壬 → 庚子
    4: 8,  # 戊 → 壬子
    9: 8,  # 癸 → 壬子
}

# 納音 names for 甲子…癸亥 (index 0–59). Paired; even/odd share one 納音.
NAYIN_NAMES_ZH: tuple[str, ...] = (
    "海中金",
    "海中金",
    "爐中火",
    "爐中火",
    "大林木",
    "大林木",
    "路旁土",
    "路旁土",
    "劍鋒金",
    "劍鋒金",
    "山頭火",
    "山頭火",
    "澗下水",
    "澗下水",
    "城頭土",
    "城頭土",
    "白蠟金",
    "白蠟金",
    "楊柳木",
    "楊柳木",
    "泉中水",
    "泉中水",
    "屋上土",
    "屋上土",
    "霹靂火",
    "霹靂火",
    "松柏木",
    "松柏木",
    "長流水",
    "長流水",
    "沙中金",
    "沙中金",
    "山下火",
    "山下火",
    "平地木",
    "平地木",
    "壁上土",
    "壁上土",
    "金箔金",
    "金箔金",
    "覆燈火",
    "覆燈火",
    "天河水",
    "天河水",
    "大驛土",
    "大驛土",
    "釵釧金",
    "釵釧金",
    "桑柘木",
    "桑柘木",
    "大溪水",
    "大溪水",
    "沙中土",
    "沙中土",
    "天上火",
    "天上火",
    "石榴木",
    "石榴木",
    "大海水",
    "大海水",
)

NAYIN_ELEMENT_ZH: tuple[str, ...] = (
    "金",
    "金",
    "火",
    "火",
    "木",
    "木",
    "土",
    "土",
    "金",
    "金",
    "火",
    "火",
    "水",
    "水",
    "土",
    "土",
    "金",
    "金",
    "木",
    "木",
    "水",
    "水",
    "土",
    "土",
    "火",
    "火",
    "木",
    "木",
    "水",
    "水",
    "金",
    "金",
    "火",
    "火",
    "木",
    "木",
    "土",
    "土",
    "金",
    "金",
    "火",
    "火",
    "水",
    "水",
    "土",
    "土",
    "金",
    "金",
    "木",
    "木",
    "水",
    "水",
    "土",
    "土",
    "火",
    "火",
    "木",
    "木",
    "水",
    "水",
)

ZiPolicy = Literal["unified", "split"]


class StemBranchError(ValueError):
    """Invalid datetime or index for stem-branch / 納音 lookup."""


class PillarKind(str, Enum):
    """Which of the four pillars (四柱) a 干支 pair belongs to."""

    YEAR = "year"  # 年柱
    MONTH = "month"  # 月柱
    DAY = "day"  # 日柱
    HOUR = "hour"  # 時柱


@dataclass(frozen=True, slots=True)
class GanZhi:
    """One 干支 pair with indexes and Traditional Chinese labels.

    Attributes
    ----------
    stem_index:
        0–9 for 甲…癸.
    branch_index:
        0–11 for 子…亥.
    """

    stem_index: int
    branch_index: int

    def __post_init__(self) -> None:
        if not 0 <= self.stem_index <= 9:
            raise StemBranchError(f"stem_index out of range: {self.stem_index}")
        if not 0 <= self.branch_index <= 11:
            raise StemBranchError(
                f"branch_index out of range: {self.branch_index}"
            )

    @property
    def stem(self) -> str:
        """Heavenly Stem character (天干)."""
        return STEMS_ZH[self.stem_index]

    @property
    def branch(self) -> str:
        """Earthly Branch character (地支)."""
        return BRANCHES_ZH[self.branch_index]

    @property
    def label(self) -> str:
        """Combined 干支 label (e.g. ``壬申``)."""
        return f"{self.stem}{self.branch}"

    @property
    def sexagenary_index(self) -> int:
        """0–59 index in the 六十甲子 cycle (甲子 = 0)."""
        # Solve n ≡ stem (mod 10), n ≡ branch (mod 12).
        for n in range(60):
            if n % 10 == self.stem_index and n % 12 == self.branch_index:
                return n
        raise StemBranchError(f"Invalid 干支 pair: {self.label}")

    @property
    def stem_element(self) -> str:
        """五行 of the heavenly stem."""
        return STEM_ELEMENT_ZH[self.stem_index]

    @property
    def branch_element(self) -> str:
        """五行 of the earthly branch."""
        return BRANCH_ELEMENT_ZH[self.branch_index]


@dataclass(frozen=True, slots=True)
class Nayin:
    """納音五行 for one 六十甲子 position."""

    name_zh: str
    element_zh: str
    sexagenary_index: int

    @property
    def element_meta(self) -> dict[str, str]:
        """Element color / naming metadata for serializers."""
        return dict(ELEMENT_COLORS[self.element_zh])


@dataclass(frozen=True, slots=True)
class Pillar:
    """One of the four pillars with optional 納音."""

    kind: PillarKind
    ganzhi: GanZhi
    nayin: Nayin

    @property
    def label(self) -> str:
        return self.ganzhi.label


@dataclass(frozen=True, slots=True)
class FourPillars:
    """年/月/日/時 四柱 from a corrected birth datetime."""

    year: Pillar
    month: Pillar
    day: Pillar
    hour: Pillar
    datetime_beijing: datetime
    zi_policy: ZiPolicy

    def pillars(self) -> tuple[Pillar, Pillar, Pillar, Pillar]:
        return self.year, self.month, self.day, self.hour


# ---------------------------------------------------------------------------
# Low-level helpers
# ---------------------------------------------------------------------------


def _validate_year(year: int) -> None:
    if year < YEAR_MIN or year > YEAR_MAX:
        raise StemBranchError(
            f"Year {year} out of supported range {YEAR_MIN}–{YEAR_MAX}"
        )


def _as_beijing(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=BEIJING_TZ)
    return dt.astimezone(BEIJING_TZ)


def ganzhi_from_sexagenary_index(index: int) -> GanZhi:
    """Build 干支 from a 0–59 六十甲子 index (甲子 = 0)."""
    if not 0 <= index <= 59:
        raise StemBranchError(f"sexagenary index must be 0–59, got {index}")
    return GanZhi(stem_index=index % 10, branch_index=index % 12)


def sexagenary_index_for_year(solar_year: int) -> int:
    """六十甲子 index for the 八字 solar year beginning at 立春.

    1984 甲子 → index 0; formula ``(year - 4) % 60``.
    """
    _validate_year(solar_year)
    return (solar_year - 4) % 60


def solar_year_at(dt: datetime) -> int:
    """Return the 八字 solar year containing ``dt`` (changes at 立春)."""
    instant = _as_beijing(dt)
    _validate_year(instant.year)
    # 立春 of civil year Y opens solar year Y; before that, still Y-1.
    try:
        lichun = next(
            t for t in solar_terms_for_year(instant.year) if t.name_zh == "立春"
        )
    except (StopIteration, SolarTermError) as exc:
        raise StemBranchError(
            f"Cannot resolve 立春 for {instant.year}"
        ) from exc

    if instant < lichun.at:
        year = instant.year - 1
    else:
        year = instant.year
    _validate_year(year)
    return year


def year_ganzhi(dt: datetime) -> GanZhi:
    """年柱 干支 from corrected datetime (立春 boundary)."""
    return ganzhi_from_sexagenary_index(sexagenary_index_for_year(solar_year_at(dt)))


def month_ganzhi(dt: datetime, year_stem_index: int | None = None) -> GanZhi:
    """月柱 干支 from opening 節 + 五虎遁.

    Parameters
    ----------
    dt:
        Corrected birth datetime.
    year_stem_index:
        Optional override; defaults to the year stem at ``dt``.
    """
    instant = _as_beijing(dt)
    jie = month_pillar_jie(instant)
    try:
        branch_index = _JIE_TO_BRANCH[jie.index]
    except KeyError as exc:
        raise StemBranchError(
            f"節 index {jie.index} ({jie.name_zh}) is not a month opener"
        ) from exc

    if year_stem_index is None:
        year_stem_index = year_ganzhi(instant).stem_index
    yin_stem = _YEAR_STEM_TO_YIN_MONTH_STEM[year_stem_index]
    # 寅 = branch 2 → offset 0 within the month cycle.
    offset = (branch_index - 2) % 12
    stem_index = (yin_stem + offset) % 10
    return GanZhi(stem_index=stem_index, branch_index=branch_index)


def day_ganzhi(dt: datetime, *, zi_policy: ZiPolicy = "unified") -> GanZhi:
    """日柱 干支 via 壽星 / sxtwl for the Beijing calendar date.

    When ``zi_policy='split'`` (早晚子時), times in 23:00–23:59 use the
    **next** civil day's day pillar (晚子歸次日). ``unified`` keeps midnight
    as the day boundary (common consumer default).
    """
    instant = _as_beijing(dt)
    y, m, d = instant.year, instant.month, instant.day
    if zi_policy == "split" and instant.hour == 23:
        # Advance one calendar day for 晚子時.
        nxt = sxtwl.fromSolar(y, m, d).after(1)
        y, m, d = nxt.getSolarYear(), nxt.getSolarMonth(), nxt.getSolarDay()
    elif zi_policy not in ("unified", "split"):
        raise StemBranchError(f"Unknown zi_policy: {zi_policy!r}")

    _validate_year(y)
    gz = sxtwl.fromSolar(y, m, d).getDayGZ()
    return GanZhi(stem_index=int(gz.tg), branch_index=int(gz.dz))


def hour_branch_index(hour: int, minute: int = 0) -> int:
    """Map clock time to 時辰 地支 index (子=0 … 亥=11).

    Boundaries are at odd hours: 23–01 子, 01–03 丑, …, 21–23 亥.
    Exact odd-hour marks (01:00, 03:00, …) open the new 時辰.
    """
    if not 0 <= hour <= 23:
        raise StemBranchError(f"hour must be 0–23, got {hour}")
    if not 0 <= minute <= 59:
        raise StemBranchError(f"minute must be 0–59, got {minute}")
    # Shift so 00:00–00:59 stay in 子; 23:00–23:59 also 子.
    total_minutes = hour * 60 + minute
    # 子: 23:00–00:59 → treat 23:00 as start by wrapping after +60.
    shifted = (total_minutes + 60) % (24 * 60)
    return shifted // 120  # 2-hour branches


def hour_ganzhi(
    dt: datetime,
    *,
    day_stem_index: int | None = None,
    zi_policy: ZiPolicy = "unified",
) -> GanZhi:
    """時柱 干支 via 五鼠遁 from the day stem.

    For ``zi_policy='split'`` at 23:xx, the day stem is taken from the next
    civil day (matches 晚子 / sxtwl ``isZaoWanZiShi=True``).
    """
    instant = _as_beijing(dt)
    if day_stem_index is None:
        day_stem_index = day_ganzhi(instant, zi_policy=zi_policy).stem_index
    branch_index = hour_branch_index(instant.hour, instant.minute)
    zi_stem = _DAY_STEM_TO_ZI_HOUR_STEM[day_stem_index]
    stem_index = (zi_stem + branch_index) % 10
    return GanZhi(stem_index=stem_index, branch_index=branch_index)


def nayin_for(ganzhi: GanZhi) -> Nayin:
    """納音五行 lookup for a 干支 pair."""
    idx = ganzhi.sexagenary_index
    return Nayin(
        name_zh=NAYIN_NAMES_ZH[idx],
        element_zh=NAYIN_ELEMENT_ZH[idx],
        sexagenary_index=idx,
    )


def nayin_for_sexagenary_index(index: int) -> Nayin:
    """納音 lookup by 0–59 六十甲子 index."""
    gz = ganzhi_from_sexagenary_index(index)
    return nayin_for(gz)


def _pillar(kind: PillarKind, gz: GanZhi) -> Pillar:
    return Pillar(kind=kind, ganzhi=gz, nayin=nayin_for(gz))


def compute_four_pillars(
    dt: datetime,
    *,
    zi_policy: ZiPolicy = "unified",
) -> FourPillars:
    """Compute 年/月/日/時 干支 from a corrected birth datetime.

    Shared entry point for 八字 and 紫微 engines (Product Spec §5.2).
    """
    instant = _as_beijing(dt)
    _validate_year(instant.year)

    y = year_ganzhi(instant)
    m = month_ganzhi(instant, year_stem_index=y.stem_index)
    d = day_ganzhi(instant, zi_policy=zi_policy)
    h = hour_ganzhi(instant, day_stem_index=d.stem_index, zi_policy=zi_policy)

    return FourPillars(
        year=_pillar(PillarKind.YEAR, y),
        month=_pillar(PillarKind.MONTH, m),
        day=_pillar(PillarKind.DAY, d),
        hour=_pillar(PillarKind.HOUR, h),
        datetime_beijing=instant,
        zi_policy=zi_policy,
    )


# Friendly alias matching story vocabulary.
four_pillars = compute_four_pillars


def _stem_payload(gz: GanZhi) -> dict[str, Any]:
    elem = gz.stem_element
    return {
        "index": gz.stem_index,
        "zh": gz.stem,
        "element_zh": elem,
        "element": ELEMENT_COLORS[elem],
    }


def _branch_payload(gz: GanZhi) -> dict[str, Any]:
    elem = gz.branch_element
    return {
        "index": gz.branch_index,
        "zh": gz.branch,
        "element_zh": elem,
        "element": ELEMENT_COLORS[elem],
    }


def _nayin_payload(nayin: Nayin) -> dict[str, Any]:
    return {
        "name_zh": nayin.name_zh,
        "element_zh": nayin.element_zh,
        "sexagenary_index": nayin.sexagenary_index,
        "element": nayin.element_meta,
    }


def _pillar_payload(pillar: Pillar) -> dict[str, Any]:
    gz = pillar.ganzhi
    return {
        "kind": pillar.kind.value,
        "label": pillar.label,
        "stem": _stem_payload(gz),
        "branch": _branch_payload(gz),
        "nayin": _nayin_payload(pillar.nayin),
        "sexagenary_index": gz.sexagenary_index,
    }


def serialize_ganzhi(gz: GanZhi) -> dict[str, Any]:
    """JSON-friendly stem/branch dict with element color metadata."""
    return {
        "label": gz.label,
        "stem": _stem_payload(gz),
        "branch": _branch_payload(gz),
        "nayin": _nayin_payload(nayin_for(gz)),
        "sexagenary_index": gz.sexagenary_index,
    }


def serialize_four_pillars(pillars: FourPillars) -> dict[str, Any]:
    """API/serializer payload for 四柱 + 納音 + element colors.

    Suitable for FastAPI response models and SwiftUI decoding. Element
    colors live under each stem/branch/nayin ``element`` object.
    """
    return {
        "version": 1,
        "algorithm": ALGORITHM_SOURCE,
        "zi_policy": pillars.zi_policy,
        "datetime_beijing": pillars.datetime_beijing.isoformat(),
        "element_colors": {k: dict(v) for k, v in ELEMENT_COLORS.items()},
        "pillars": {
            "year": _pillar_payload(pillars.year),
            "month": _pillar_payload(pillars.month),
            "day": _pillar_payload(pillars.day),
            "hour": _pillar_payload(pillars.hour),
        },
        "labels": {
            "year": pillars.year.label,
            "month": pillars.month.label,
            "day": pillars.day.label,
            "hour": pillars.hour.label,
        },
    }


def element_colors_catalog() -> Mapping[str, Mapping[str, str]]:
    """Return the shared 五行 color metadata catalog (read-only view)."""
    return ELEMENT_COLORS
