"""紫微 — 命宮 / 身宮定位 + 十二宮 layout (NS-13) + lunar matrix (NS-56).

Product Spec §5.3 steps 2–3 / Tech Spec §4.3 ``palace_calculator``:
locate the Life Palace (命宮) and Body Palace (身宮) from lunar birth
month + 時辰, then arrange the remaining eleven domains in classical
逆行 sequence around the chart ring.

NS-56 vertical slice (Jordan — Matrix of Domains)
-------------------------------------------------
ZWDS placement is **lunar domain forecasting**, not BaZi elemental load:

    真太陽時 (TST) → solar_to_lunar() (閏月-safe)
      → 命宮 / 身宮 from lunar month + 時辰
      → ring of 12 life domains
      → ``charts.ming_gong_position`` + ``chart_json.ziwei`` palace fragment

Algorithm (三合 / 中州 classical)
---------------------------------
1. **月令宮:** 寅上起正月，順數至生月
2. **命宮:** 從月令宮起子時，**逆數**至生時
3. **身宮:** 從月令宮起子時，**順數**至生時
4. **十二宮:** 自命宮起逆布 — 命宮、兄弟、夫妻、子女、財帛、疾厄、
   遷移、交友、事業、田宅、福德、父母

Branch indices match the shared stem-branch layer (``子=0`` … ``亥=11``).
``ming_gong_position`` / ``shen_gong_position`` are those branch indices
(charts table stores 命宮 as ``ming_gong_position``).

閏月: use the intercalary month's numeric month (1–12); leap flag does
not shift the month step used for 安命身.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from enum import Enum
from typing import Any, Mapping, Sequence

from engine.calendar.lunar import (
    LunarConversionError,
    LunarDate,
    solar_to_lunar,
)
from engine.calendar.stem_branch import BRANCHES_ZH, hour_branch_index

ALGORITHM_SOURCE = (
    "寅上起正月順數至生月；月上起子時逆數生時=命宮、順數生時=身宮；"
    "自命宮逆布十二宮 (NS-13)"
)

LUNAR_MATRIX_ALGORITHM = (
    "NS-56 ZWDS Lunar Matrix = TST→solar_to_lunar(閏月-safe)→"
    "命宮/身宮+十二宮逆布; charts.ming_gong_position = 地支 index 子=0…亥=11"
)

LUNAR_MATRIX_SCHEMA = "ziwei_lunar_matrix"
LUNAR_MATRIX_VERSION = 1

# Canonical Traditional Chinese palace labels (Product Spec §2.2 / NS-13 AC).
PALACE_NAMES_ZH: tuple[str, ...] = (
    "命宮",
    "兄弟",
    "夫妻",
    "子女",
    "財帛",
    "疾厄",
    "遷移",
    "交友",
    "事業",
    "田宅",
    "福德",
    "父母",
)

# Product / LLM domain keys aligned with Jordan Matrix doc (NS-56 narrative).
PALACE_DOMAIN_KEYS: tuple[str, ...] = (
    "self_destiny",
    "peers_siblings",
    "partnership",
    "creativity_lineage",
    "wealth_assets",
    "body_stress",
    "movement_external",
    "network_social",
    "career_public_work",
    "home_property",
    "inner_bandwidth",
    "mentors_authority",
)

PALACE_NAMES_EN: tuple[str, ...] = (
    "Life",
    "Siblings",
    "Spouse",
    "Children",
    "Wealth",
    "Health",
    "Travel",
    "Friends",
    "Career",
    "Property",
    "Fortune",
    "Parents",
)

# 寅 = branch index 2 — lunar month 1 starts here.
_YIN_BRANCH_INDEX = 2


class Palace(Enum):
    """十二宮 enum with Traditional Chinese labels + product domain keys.

    Domain keys match the Jordan Matrix brief (NS-56) for UI / LLM copy.
    ``index`` is the domain sequence position (命宮=0 … 父母=11), distinct
    from ``ming_gong_position`` which stores the earthly-branch cell.
    """

    MING = (0, "命宮", "Life", "self_destiny")
    XIONGDI = (1, "兄弟", "Siblings", "peers_siblings")
    FUQI = (2, "夫妻", "Spouse", "partnership")
    ZINU = (3, "子女", "Children", "creativity_lineage")
    CAIBO = (4, "財帛", "Wealth", "wealth_assets")
    JIE = (5, "疾厄", "Health", "body_stress")
    QIANYI = (6, "遷移", "Travel", "movement_external")
    JIAOYOU = (7, "交友", "Friends", "network_social")
    SHIYE = (8, "事業", "Career", "career_public_work")
    TIANZHAI = (9, "田宅", "Property", "home_property")
    FUDE = (10, "福德", "Fortune", "inner_bandwidth")
    FUMU = (11, "父母", "Parents", "mentors_authority")

    def __init__(
        self,
        index: int,
        name_zh: str,
        name_en: str,
        domain: str,
    ) -> None:
        self.index = index
        self.name_zh = name_zh
        self.name_en = name_en
        self.domain = domain

    @classmethod
    def ordered(cls) -> tuple[Palace, ...]:
        """Return palaces in canonical 命→父母 domain order."""
        return tuple(sorted(cls, key=lambda p: p.index))

    @classmethod
    def from_index(cls, index: int) -> Palace:
        """Look up a palace by domain index ``0–11``."""
        for palace in cls:
            if palace.index == index:
                return palace
        raise ZiWeiPalaceError(f"Palace index must be 0–11, got {index}")


class ZiWeiPalaceError(ValueError):
    """Invalid lunar month / 時辰 input for palace location."""


class LunarMatrixError(ZiWeiPalaceError):
    """Invalid TST / lunar conversion for the ZWDS lunar matrix (NS-56)."""


@dataclass(frozen=True, slots=True)
class PalaceSlot:
    """One cell on the 十二宮 ring.

    Attributes
    ----------
    index:
        Domain sequence index ``0`` = 命宮 … ``11`` = 父母.
    name_zh:
        Traditional Chinese palace label.
    name_en:
        Short English label for UI / LLM.
    domain:
        Stable product domain key.
    branch_index:
        Earthly-branch cell ``0–11`` (子…亥) where this palace sits.
    branch:
        Earthly-branch character (地支).
    is_life:
        True when this slot is 命宮.
    is_body:
        True when this slot is also 身宮 (may coincide with 命宮).
    """

    index: int
    name_zh: str
    name_en: str
    domain: str
    branch_index: int
    branch: str
    is_life: bool
    is_body: bool


@dataclass(frozen=True, slots=True)
class PalaceLayout:
    """Complete 命宮 / 身宮 anchors plus the twelve-palace ring.

    Attributes
    ----------
    lunar_month:
        農曆 month number ``1–12`` used for 安命.
    hour_branch_index:
        時辰 branch index ``0–11``.
    ming_gong_position:
        命宮 earthly-branch index (charts.ming_gong_position).
    shen_gong_position:
        身宮 earthly-branch index.
    month_palace_branch_index:
        Intermediate 月令宮 branch index (寅 + month − 1).
    palaces:
        Twelve :class:`PalaceSlot` values in domain order (命→父母).
    """

    lunar_month: int
    hour_branch_index: int
    ming_gong_position: int
    shen_gong_position: int
    month_palace_branch_index: int
    palaces: tuple[PalaceSlot, ...]

    @property
    def ming_gong_branch(self) -> str:
        """命宮 地支 character."""
        return BRANCHES_ZH[self.ming_gong_position]

    @property
    def shen_gong_branch(self) -> str:
        """身宮 地支 character."""
        return BRANCHES_ZH[self.shen_gong_position]

    @property
    def life_body_same_palace(self) -> bool:
        """True when 命身同宮."""
        return self.ming_gong_position == self.shen_gong_position


def _validate_lunar_month(lunar_month: int) -> None:
    if not isinstance(lunar_month, int) or isinstance(lunar_month, bool):
        raise ZiWeiPalaceError(f"lunar_month must be int 1–12, got {lunar_month!r}")
    if not 1 <= lunar_month <= 12:
        raise ZiWeiPalaceError(f"lunar_month must be 1–12, got {lunar_month}")


def _validate_hour_branch_index(index: int) -> None:
    if not isinstance(index, int) or isinstance(index, bool):
        raise ZiWeiPalaceError(
            f"hour_branch_index must be int 0–11, got {index!r}"
        )
    if not 0 <= index <= 11:
        raise ZiWeiPalaceError(f"hour_branch_index must be 0–11, got {index}")


def _coerce_hour_branch_index(
    *,
    hour_branch: int | str | None = None,
    hour: int | None = None,
    minute: int = 0,
) -> int:
    """Resolve 時辰 index from branch index/character or clock time."""
    if hour_branch is not None:
        if isinstance(hour_branch, str):
            if hour_branch not in BRANCHES_ZH:
                raise ZiWeiPalaceError(f"Unknown 時辰 branch: {hour_branch!r}")
            return BRANCHES_ZH.index(hour_branch)
        _validate_hour_branch_index(hour_branch)
        return hour_branch
    if hour is not None:
        try:
            return hour_branch_index(hour, minute)
        except ValueError as exc:
            raise ZiWeiPalaceError(str(exc)) from exc
    raise ZiWeiPalaceError("Provide hour_branch (index/char) or clock hour")


def month_palace_branch_index(lunar_month: int) -> int:
    """Return 月令宮 branch index: 寅上起正月，順數至生月."""
    _validate_lunar_month(lunar_month)
    return (_YIN_BRANCH_INDEX + lunar_month - 1) % 12


def locate_life_palace(
    lunar_month: int,
    *,
    hour_branch: int | str | None = None,
    hour: int | None = None,
    minute: int = 0,
) -> int:
    """Locate 命宮 branch index from lunar month + 時辰.

    Formula: ``(寅 + month - 1 - hour_branch) mod 12``.
    """
    month_br = month_palace_branch_index(lunar_month)
    hour_br = _coerce_hour_branch_index(
        hour_branch=hour_branch, hour=hour, minute=minute
    )
    return (month_br - hour_br) % 12


def locate_body_palace(
    lunar_month: int,
    *,
    hour_branch: int | str | None = None,
    hour: int | None = None,
    minute: int = 0,
) -> int:
    """Locate 身宮 branch index from lunar month + 時辰.

    Formula: ``(寅 + month - 1 + hour_branch) mod 12``.
    """
    month_br = month_palace_branch_index(lunar_month)
    hour_br = _coerce_hour_branch_index(
        hour_branch=hour_branch, hour=hour, minute=minute
    )
    return (month_br + hour_br) % 12


def layout_palaces(
    lunar_month: int,
    *,
    hour_branch: int | str | None = None,
    hour: int | None = None,
    minute: int = 0,
) -> PalaceLayout:
    """Build the full 十二宮 layout for a lunar month + 時辰.

    Palaces are ordered by domain index (命宮=0 … 父母=11). Each domain
    sits on an earthly-branch cell counted **逆行** from 命宮.
    """
    hour_br = _coerce_hour_branch_index(
        hour_branch=hour_branch, hour=hour, minute=minute
    )
    month_br = month_palace_branch_index(lunar_month)
    ming = (month_br - hour_br) % 12
    shen = (month_br + hour_br) % 12

    slots: list[PalaceSlot] = []
    for domain_index, name_zh in enumerate(PALACE_NAMES_ZH):
        branch_idx = (ming - domain_index) % 12
        slots.append(
            PalaceSlot(
                index=domain_index,
                name_zh=name_zh,
                name_en=PALACE_NAMES_EN[domain_index],
                domain=PALACE_DOMAIN_KEYS[domain_index],
                branch_index=branch_idx,
                branch=BRANCHES_ZH[branch_idx],
                is_life=domain_index == 0,
                is_body=branch_idx == shen,
            )
        )

    return PalaceLayout(
        lunar_month=lunar_month,
        hour_branch_index=hour_br,
        ming_gong_position=ming,
        shen_gong_position=shen,
        month_palace_branch_index=month_br,
        palaces=tuple(slots),
    )


def serialize_palace_layout(layout: PalaceLayout) -> dict[str, Any]:
    """Serialize a :class:`PalaceLayout` for ``chart_json.ziwei`` / API."""
    return {
        "algorithm": ALGORITHM_SOURCE,
        "lunar_month": layout.lunar_month,
        "hour_branch": BRANCHES_ZH[layout.hour_branch_index],
        "hour_branch_index": layout.hour_branch_index,
        "month_palace_branch": BRANCHES_ZH[layout.month_palace_branch_index],
        "ming_gong_position": layout.ming_gong_position,
        "ming_gong_branch": layout.ming_gong_branch,
        "shen_gong_position": layout.shen_gong_position,
        "shen_gong_branch": layout.shen_gong_branch,
        "life_body_same_palace": layout.life_body_same_palace,
        "palaces": [
            {
                "index": slot.index,
                "name": slot.name_zh,
                "name_en": slot.name_en,
                "domain": slot.domain,
                "branch_index": slot.branch_index,
                "branch": slot.branch,
                "is_life": slot.is_life,
                "is_body": slot.is_body,
            }
            for slot in layout.palaces
        ],
    }


def palace_names_catalog() -> list[Mapping[str, str | int]]:
    """Return the fixed 十二宮 name catalog (Traditional Chinese primary)."""
    return [
        {
            "index": i,
            "name": name,
            "name_en": PALACE_NAMES_EN[i],
            "domain": PALACE_DOMAIN_KEYS[i],
        }
        for i, name in enumerate(PALACE_NAMES_ZH)
    ]


def branch_to_palace_name(
    layout: PalaceLayout,
    branch_index: int,
) -> str:
    """Map an earthly-branch cell to its domain label in ``layout``."""
    _validate_hour_branch_index(branch_index)
    for slot in layout.palaces:
        if slot.branch_index == branch_index:
            return slot.name_zh
    raise ZiWeiPalaceError(f"No palace at branch index {branch_index}")


def validate_palace_sequence(names: Sequence[str]) -> bool:
    """Return True if ``names`` exactly match the canonical 十二宮 order."""
    return tuple(names) == PALACE_NAMES_ZH


# ---------------------------------------------------------------------------
# NS-56 — Lunar matrix: TST → 農曆 → Destiny Palace anchors
# ---------------------------------------------------------------------------


@dataclass(frozen=True, slots=True)
class LunarMatrix:
    """ZWDS lunar placement substrate + anchored 十二宮 ring (NS-56).

    Attributes
    ----------
    true_solar_datetime:
        Corrected 真太陽時 instant used for the solar calendar date + 時辰.
    lunar:
        農曆 date from :func:`solar_to_lunar` (``is_leap`` preserved).
    hour_branch_index:
        時辰 branch index derived from TST clock time.
    layout:
        Full :class:`PalaceLayout` (命宮 + 11 domains).
    """

    true_solar_datetime: datetime
    lunar: LunarDate
    hour_branch_index: int
    layout: PalaceLayout

    @property
    def ming_gong_position(self) -> int:
        """命宮 earthly-branch index for ``charts.ming_gong_position``."""
        return self.layout.ming_gong_position

    @property
    def shen_gong_position(self) -> int:
        """身宮 earthly-branch index."""
        return self.layout.shen_gong_position

    @property
    def shichen(self) -> str:
        """時辰 地支 character (e.g. ``巳``)."""
        return BRANCHES_ZH[self.hour_branch_index]


def tst_to_lunar(true_solar: datetime | date) -> LunarDate:
    """Convert a True Solar Time calendar date to 農曆 (閏月-safe).

    Only the **date** portion of TST is used for lunar conversion; the
    clock hour feeds 時辰 separately via :func:`hour_branch_index`.
    """
    if isinstance(true_solar, datetime):
        y, m, d = true_solar.year, true_solar.month, true_solar.day
    else:
        y, m, d = true_solar.year, true_solar.month, true_solar.day
    try:
        return solar_to_lunar(y, m, d)
    except LunarConversionError as exc:
        raise LunarMatrixError(str(exc)) from exc


def build_lunar_matrix_from_tst(
    true_solar: datetime,
    *,
    hour_branch: int | str | None = None,
) -> LunarMatrix:
    """Anchor Destiny Palace from True Solar Time (NS-56).

    Pipeline: TST date → :func:`solar_to_lunar` → lunar month + 時辰 →
    :func:`layout_palaces`. 閏月 keeps numeric month ``1–12`` for 安命.

    Parameters
    ----------
    true_solar:
        真太陽時 datetime (timezone-aware or naive; date+clock used).
    hour_branch:
        Optional override for 時辰 (index or 地支). When omitted, derived
        from ``true_solar.hour`` / ``minute``.
    """
    if not isinstance(true_solar, datetime):
        raise LunarMatrixError(
            f"true_solar must be datetime, got {type(true_solar).__name__}"
        )
    lunar = tst_to_lunar(true_solar)
    if hour_branch is None:
        hour_br = hour_branch_index(true_solar.hour, true_solar.minute)
    else:
        hour_br = _coerce_hour_branch_index(hour_branch=hour_branch)
    # 閏月-safe: layout uses numeric lunar.month (1–12), not leap flag.
    layout = layout_palaces(lunar.month, hour_branch=hour_br)
    return LunarMatrix(
        true_solar_datetime=true_solar,
        lunar=lunar,
        hour_branch_index=hour_br,
        layout=layout,
    )


def serialize_lunar_matrix(matrix: LunarMatrix) -> dict[str, Any]:
    """Serialize the lunar matrix for API / ``chart_json.ziwei`` consumers."""
    layout_payload = serialize_palace_layout(matrix.layout)
    return {
        "version": LUNAR_MATRIX_VERSION,
        "schema": LUNAR_MATRIX_SCHEMA,
        "algorithm": LUNAR_MATRIX_ALGORITHM,
        "calendar": "lunar_shichen",
        "true_solar_datetime": matrix.true_solar_datetime.isoformat(),
        "lunar": {
            "year": matrix.lunar.year,
            "month": matrix.lunar.month,
            "day": matrix.lunar.day,
            "is_leap": matrix.lunar.is_leap,
            "label": matrix.lunar.traditional_label(),
            "source": "backend/engine/calendar/lunar.py",
        },
        "shichen": matrix.shichen,
        "hour_branch_index": matrix.hour_branch_index,
        "ming_gong_position": matrix.ming_gong_position,
        "ming_gong_branch": matrix.layout.ming_gong_branch,
        "shen_gong_position": matrix.shen_gong_position,
        "shen_gong_branch": matrix.layout.shen_gong_branch,
        "life_body_same_palace": matrix.layout.life_body_same_palace,
        "palaces": layout_payload["palaces"],
        "palace_enum": [
            {
                "index": p.index,
                "name": p.name_zh,
                "name_en": p.name_en,
                "domain": p.domain,
                "key": p.name,
            }
            for p in Palace.ordered()
        ],
    }


def charts_fields_from_matrix(matrix: LunarMatrix) -> dict[str, Any]:
    """Column values for the ``charts`` table from a lunar matrix.

    Writes ``ming_gong_position`` (命宮 地支 index 0–11) as required by
    NS-03 / NS-56 acceptance.
    """
    return {
        "ming_gong_position": matrix.ming_gong_position,
    }


def to_chart_json_ziwei_palaces(matrix: LunarMatrix) -> dict[str, Any]:
    """Build the palace fragment for ``charts.chart_json.ziwei``.

    Full star placement is NS-57+; this story anchors the domain grid and
    Destiny Palace so persistence / UI / LLM can address life sectors.
    """
    payload = serialize_lunar_matrix(matrix)
    return {
        "version": LUNAR_MATRIX_VERSION,
        "schema": "ziwei_palaces",
        "calendar": "lunar_shichen",
        "algorithm": LUNAR_MATRIX_ALGORITHM,
        "ming_gong_position": payload["ming_gong_position"],
        "shen_gong_position": payload["shen_gong_position"],
        "lunar": payload["lunar"],
        "shichen": payload["shichen"],
        "palaces": payload["palaces"],
        "layout": {
            "lunar_month": matrix.lunar.month,
            "lunar_is_leap": matrix.lunar.is_leap,
            "hour_branch": matrix.shichen,
            "ming_gong_branch": matrix.layout.ming_gong_branch,
            "shen_gong_branch": matrix.layout.shen_gong_branch,
        },
    }
