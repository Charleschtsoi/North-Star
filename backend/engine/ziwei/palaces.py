"""紫微 — 命宮 / 身宮定位 + 十二宮 layout (NS-13).

Product Spec §5.3 steps 2–3 / Tech Spec §4.3 ``palace_calculator``:
locate the Life Palace (命宮) and Body Palace (身宮) from lunar birth
month + 時辰, then arrange the remaining eleven domains in classical
逆行 sequence around the chart ring.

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
from typing import Any, Mapping, Sequence

from engine.calendar.stem_branch import BRANCHES_ZH, hour_branch_index

ALGORITHM_SOURCE = (
    "寅上起正月順數至生月；月上起子時逆數生時=命宮、順數生時=身宮；"
    "自命宮逆布十二宮 (NS-13)"
)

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


class ZiWeiPalaceError(ValueError):
    """Invalid lunar month / 時辰 input for palace location."""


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
