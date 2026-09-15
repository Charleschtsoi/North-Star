"""紫微 — 大限 / 流年 / 流月 / 流日 transits (NS-19).

Product Spec §2.2 / §5.4: compute decade cycles (大限) and
流年 / 流月 / 流日 palace rotations so users can overlay time
on the natal 紫微 chart. 流時 is Phase 2 (not implemented).

Algorithm (三合 / 中州 classical)
---------------------------------
1. **大限方向** — 陽男陰女順行 · 陰男陽女逆行
   (year-stem yin/yang × gender; same rule as 八字大運).
2. **起限歲數** — 虛歲 equals 五行局 number
   (水二→2 … 火六→6); each 大限 lasts 10 years.
3. **大限命宮** — start at natal 命宮; step ±1 palace per decade
   along the earthly-branch ring (順 = +1, 逆 = −1).
4. **流年 / 流月 / 流日命宮** — the natal palace whose 地支
   matches the period's branch (same mapping as NS-32 流日).
5. **Palace rotation** — from the period's 命宮 branch, 逆布
   the twelve domain names (命→父母), identical to natal layout.
6. **Transit 四化** — 中州派 table keyed by the period stem
   (大限用該宮天干 via 五虎遁; 流年/月/日用各自天干).

Current 大限 / 流年 / 流月 / 流日 are flagged against a reference
instant (default: now in 北京時間).
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from typing import Any, Literal, Mapping, Sequence

from engine.bazi.chart import Gender
from engine.calendar.solar_terms import BEIJING_TZ
from engine.calendar.stem_branch import (
    BRANCHES_ZH,
    STEMS_ZH,
    GanZhi,
    day_ganzhi,
    month_ganzhi,
    serialize_ganzhi,
    year_ganzhi,
)
from engine.ziwei.bureau import (
    WuXingJu,
    life_palace_stem_index,
)
from engine.ziwei.palaces import (
    PALACE_DOMAIN_KEYS,
    PALACE_NAMES_EN,
    PALACE_NAMES_ZH,
    PalaceLayout,
    PalaceSlot,
)
from engine.ziwei.sihua import (
    DEFAULT_SCHOOL,
    SiHuaChart,
    compute_sihua,
    serialize_sihua,
)

ALGORITHM_SOURCE = (
    "大限 = gender×年干陰陽方向 + 五行局起限虛歲; "
    "流年/月/日命宮 = 地支落宮; 逆布十二宮; "
    "四化 = 中州派(period stem); 流時 = Phase 2 (NS-19)"
)

TransitKind = Literal["daxian", "liunian", "liuyue", "liuri"]

TRANSIT_KIND_ZH: dict[TransitKind, str] = {
    "daxian": "大限",
    "liunian": "流年",
    "liuyue": "流月",
    "liuri": "流日",
}

# MVP ships 本命 overlays + 大限 + 流年; 流月/流日 helpers included;
# 流時 explicitly deferred.
MVP_REQUIRED_KINDS: tuple[TransitKind, ...] = ("daxian", "liunian")
PHASE2_DEFERRED: tuple[str, ...] = ("流時",)


class ZiWeiTransitError(ValueError):
    """Invalid input or failed 大限 / 流年 / 流月 / 流日 calculation."""


@dataclass(frozen=True, slots=True)
class RotatedPalace:
    """One domain cell after transit palace rotation."""

    index: int
    name_zh: str
    name_en: str
    domain: str
    branch_index: int
    branch: str
    is_life: bool

    def to_dict(self) -> dict[str, Any]:
        return {
            "index": self.index,
            "name": self.name_zh,
            "name_zh": self.name_zh,
            "name_en": self.name_en,
            "domain": self.domain,
            "branch_index": self.branch_index,
            "branch": self.branch,
            "is_life": self.is_life,
        }


@dataclass(frozen=True, slots=True)
class DaxianDecade:
    """One 10-year 大限 decade.

    Attributes
    ----------
    index:
        0-based order (0 = first decade at natal 命宮).
    start_age, end_age:
        Inclusive 虛歲 range.
    start_year:
        Approximate civil year when 虛歲 reaches ``start_age``.
    life_branch_index:
        Earthly-branch cell of 大限命宮.
    stem_index:
        大限天干 via 五虎遁 from birth-year stem + life branch.
    is_current:
        True when reference 虛歲 falls in ``[start_age, end_age]``.
    """

    index: int
    start_age: int
    end_age: int
    start_year: int
    life_branch_index: int
    stem_index: int
    is_current: bool = False

    @property
    def life_branch(self) -> str:
        return BRANCHES_ZH[self.life_branch_index]

    @property
    def stem(self) -> str:
        return STEMS_ZH[self.stem_index]

    @property
    def label(self) -> str:
        """干支-style label for the decade's 命宮 (e.g. ``甲寅``)."""
        return f"{self.stem}{self.life_branch}"


@dataclass(frozen=True, slots=True)
class BranchPeriod:
    """流年 / 流月 / 流日 period anchored by a 干支."""

    kind: TransitKind
    pillar: GanZhi
    life_branch_index: int
    year: int | None = None
    month: int | None = None
    day: int | None = None
    is_current: bool = False

    @property
    def life_branch(self) -> str:
        return BRANCHES_ZH[self.life_branch_index]

    @property
    def label(self) -> str:
        return self.pillar.label

    @property
    def stem_index(self) -> int:
        return self.pillar.stem_index


@dataclass(frozen=True, slots=True)
class TransitOverlay:
    """Palace rotation + 四化 for one selected period."""

    kind: TransitKind
    kind_zh: str
    life_branch_index: int
    stem_index: int
    palaces: tuple[RotatedPalace, ...]
    sihua: SiHuaChart
    label: str
    is_current: bool = False
    meta: Mapping[str, Any] | None = None


@dataclass(frozen=True, slots=True)
class ZiWeiTransitTimeline:
    """Full 大限 timeline plus helpers for 流年/月/日 overlays."""

    forward: bool
    start_age: int
    bureau_number: int
    bureau_name_zh: str
    ming_gong_position: int
    year_stem_index: int
    gender: Gender
    birth_year: int
    decades: tuple[DaxianDecade, ...]
    reference_age: int | None = None

    @property
    def direction_zh(self) -> str:
        return "順行" if self.forward else "逆行"

    def decade_for_age(self, age_years: int) -> DaxianDecade | None:
        """Return the decade containing ``age_years`` 虛歲, if any."""
        for d in self.decades:
            if d.start_age <= age_years <= d.end_age:
                return d
        return None


def is_yang_stem(stem_index: int) -> bool:
    """Return True when heavenly stem index is 陽 (甲丙戊庚壬)."""
    if not 0 <= stem_index <= 9:
        raise ZiWeiTransitError(f"stem_index out of range: {stem_index}")
    return stem_index % 2 == 0


def daxian_direction(*, gender: Gender, year_stem_index: int) -> bool:
    """Return ``True`` for 順行, ``False`` for 逆行.

    Rule: 陽男陰女順行 · 陰男陽女逆行.
    """
    yang = is_yang_stem(year_stem_index)
    male = gender is Gender.MALE
    return (male and yang) or ((not male) and (not yang))


def nominal_age(birth: date, reference: date) -> int:
    """虛歲 age: ``reference.year - birth.year + 1``."""
    if reference < birth:
        raise ZiWeiTransitError(
            f"reference {reference.isoformat()} is before birth {birth.isoformat()}"
        )
    return reference.year - birth.year + 1


def rotate_palaces_from_life_branch(
    life_branch_index: int,
) -> tuple[RotatedPalace, ...]:
    """逆布十二宮 from a transit 命宮 earthly-branch cell."""
    if not 0 <= life_branch_index <= 11:
        raise ZiWeiTransitError(
            f"life_branch_index must be 0–11, got {life_branch_index}"
        )
    slots: list[RotatedPalace] = []
    for domain_index, name_zh in enumerate(PALACE_NAMES_ZH):
        branch_idx = (life_branch_index - domain_index) % 12
        slots.append(
            RotatedPalace(
                index=domain_index,
                name_zh=name_zh,
                name_en=PALACE_NAMES_EN[domain_index],
                domain=PALACE_DOMAIN_KEYS[domain_index],
                branch_index=branch_idx,
                branch=BRANCHES_ZH[branch_idx],
                is_life=domain_index == 0,
            )
        )
    return tuple(slots)


def palace_for_branch(
    branch_index: int,
    natal_palaces: Sequence[PalaceSlot] | Sequence[Mapping[str, Any]],
) -> tuple[str, int]:
    """Return ``(natal_palace_name, branch_index)`` for a period branch.

    Matches NS-32 流日 mapping: the natal domain sitting on that 地支.
    """
    if not 0 <= branch_index <= 11:
        raise ZiWeiTransitError(f"branch_index must be 0–11, got {branch_index}")
    for palace in natal_palaces:
        if isinstance(palace, PalaceSlot):
            if palace.branch_index == branch_index:
                return palace.name_zh, palace.branch_index
        else:
            if int(palace["branch_index"]) == branch_index:
                name = palace.get("name") or palace.get("name_zh") or "命宮"
                return str(name), branch_index
    return "命宮", branch_index


def build_daxian_timeline(
    *,
    gender: Gender,
    year_stem_index: int,
    ming_gong_position: int,
    bureau: WuXingJu,
    birth_year: int,
    decade_count: int = 12,
    reference_age: int | None = None,
) -> ZiWeiTransitTimeline:
    """Build 12 (default) 大限 decades from gender + 五行局 + 命宮."""
    if decade_count < 1 or decade_count > 12:
        raise ZiWeiTransitError(f"decade_count must be 1–12, got {decade_count}")
    if not 0 <= ming_gong_position <= 11:
        raise ZiWeiTransitError(
            f"ming_gong_position must be 0–11, got {ming_gong_position}"
        )

    forward = daxian_direction(gender=gender, year_stem_index=year_stem_index)
    start_age = bureau.number
    step = 1 if forward else -1

    decades: list[DaxianDecade] = []
    for i in range(decade_count):
        age0 = start_age + i * 10
        age1 = age0 + 9
        life_br = (ming_gong_position + step * i) % 12
        stem_i = life_palace_stem_index(year_stem_index, life_br)
        is_cur = (
            reference_age is not None and age0 <= reference_age <= age1
        )
        decades.append(
            DaxianDecade(
                index=i,
                start_age=age0,
                end_age=age1,
                start_year=birth_year + age0 - 1,
                life_branch_index=life_br,
                stem_index=stem_i,
                is_current=is_cur,
            )
        )

    return ZiWeiTransitTimeline(
        forward=forward,
        start_age=start_age,
        bureau_number=bureau.number,
        bureau_name_zh=bureau.name_zh,
        ming_gong_position=ming_gong_position,
        year_stem_index=year_stem_index,
        gender=gender,
        birth_year=birth_year,
        decades=tuple(decades),
        reference_age=reference_age,
    )


def liunian_for_decade(
    decade: DaxianDecade,
    *,
    natal_palaces: Sequence[PalaceSlot] | Sequence[Mapping[str, Any]],
    reference_year: int | None = None,
) -> tuple[BranchPeriod, ...]:
    """Return ~10 流年 covering the decade's civil year span."""
    years: list[BranchPeriod] = []
    for offset in range(10):
        year = decade.start_year + offset
        # Mid-year noon avoids 立春 edge ambiguity for the civil label year.
        pillar = year_ganzhi(datetime(year, 6, 15, 12, 0, tzinfo=BEIJING_TZ))
        life_br = pillar.branch_index
        # Ensure branch maps onto natal ring (side-effect: validates input).
        palace_for_branch(life_br, natal_palaces)
        years.append(
            BranchPeriod(
                kind="liunian",
                pillar=pillar,
                life_branch_index=life_br,
                year=year,
                is_current=reference_year == year,
            )
        )
    return tuple(years)


def liuyue_for_year(
    year: int,
    *,
    natal_palaces: Sequence[PalaceSlot] | Sequence[Mapping[str, Any]],
    reference: datetime | None = None,
) -> tuple[BranchPeriod, ...]:
    """Return 12 流月 for a civil year via 節氣月柱 (五虎遁)."""
    months: list[BranchPeriod] = []
    ref_ym = (reference.year, reference.month) if reference else None
    for month in range(1, 13):
        dt = datetime(year, month, 15, 12, 0, tzinfo=BEIJING_TZ)
        pillar = month_ganzhi(dt)
        life_br = pillar.branch_index
        palace_for_branch(life_br, natal_palaces)
        months.append(
            BranchPeriod(
                kind="liuyue",
                pillar=pillar,
                life_branch_index=life_br,
                year=year,
                month=month,
                is_current=ref_ym == (year, month),
            )
        )
    return tuple(months)


def liuri_for_date(
    target: date,
    *,
    natal_palaces: Sequence[PalaceSlot] | Sequence[Mapping[str, Any]],
    is_current: bool = False,
) -> BranchPeriod:
    """流日 period for a calendar date (day 干支 → natal palace)."""
    dt = datetime(target.year, target.month, target.day, 12, 0, tzinfo=BEIJING_TZ)
    pillar = day_ganzhi(dt)
    life_br = pillar.branch_index
    palace_for_branch(life_br, natal_palaces)
    return BranchPeriod(
        kind="liuri",
        pillar=pillar,
        life_branch_index=life_br,
        year=target.year,
        month=target.month,
        day=target.day,
        is_current=is_current,
    )


def transit_overlay(
    *,
    kind: TransitKind,
    life_branch_index: int,
    stem_index: int,
    label: str,
    school: str = DEFAULT_SCHOOL,
    is_current: bool = False,
    meta: Mapping[str, Any] | None = None,
) -> TransitOverlay:
    """Build palace rotation + transit 四化 for a selected period."""
    palaces = rotate_palaces_from_life_branch(life_branch_index)
    sihua = compute_sihua(stem_index, school=school)
    return TransitOverlay(
        kind=kind,
        kind_zh=TRANSIT_KIND_ZH[kind],
        life_branch_index=life_branch_index,
        stem_index=stem_index,
        palaces=palaces,
        sihua=sihua,
        label=label,
        is_current=is_current,
        meta=meta,
    )


def overlay_for_daxian(
    decade: DaxianDecade,
    *,
    school: str = DEFAULT_SCHOOL,
) -> TransitOverlay:
    """Transit overlay for one 大限 decade."""
    return transit_overlay(
        kind="daxian",
        life_branch_index=decade.life_branch_index,
        stem_index=decade.stem_index,
        label=decade.label,
        school=school,
        is_current=decade.is_current,
        meta={
            "index": decade.index,
            "start_age": decade.start_age,
            "end_age": decade.end_age,
            "start_year": decade.start_year,
        },
    )


def overlay_for_period(
    period: BranchPeriod,
    *,
    school: str = DEFAULT_SCHOOL,
) -> TransitOverlay:
    """Transit overlay for 流年 / 流月 / 流日."""
    return transit_overlay(
        kind=period.kind,
        life_branch_index=period.life_branch_index,
        stem_index=period.stem_index,
        label=period.label,
        school=school,
        is_current=period.is_current,
        meta={
            "year": period.year,
            "month": period.month,
            "day": period.day,
            "pillar": serialize_ganzhi(period.pillar),
        },
    )


def flag_current_periods(
    timeline: ZiWeiTransitTimeline,
    *,
    natal_layout: PalaceLayout,
    reference: datetime,
    school: str = DEFAULT_SCHOOL,
) -> dict[str, Any]:
    """Flag current 大限 / 流年 / 流月 / 流日 for daily-reading hooks.

    Returns a dict with overlay payloads (or ``None`` when not in range).
    """
    instant = reference if reference.tzinfo else reference.replace(tzinfo=BEIJING_TZ)
    instant = instant.astimezone(BEIJING_TZ)
    birth = date(timeline.birth_year, 1, 1)  # year-only 虛歲; birth month unused
    # Prefer exact birth date when available via meta — callers pass age.
    age = timeline.reference_age
    if age is None:
        # Fall back: 虛歲 from civil year of reference vs birth_year.
        age = instant.year - timeline.birth_year + 1

    decade = timeline.decade_for_age(age)
    # Re-flag decades against this age.
    decades = tuple(
        DaxianDecade(
            index=d.index,
            start_age=d.start_age,
            end_age=d.end_age,
            start_year=d.start_year,
            life_branch_index=d.life_branch_index,
            stem_index=d.stem_index,
            is_current=(d.start_age <= age <= d.end_age),
        )
        for d in timeline.decades
    )
    current_decade = next((d for d in decades if d.is_current), None)

    annuals: tuple[BranchPeriod, ...] = ()
    current_annual: BranchPeriod | None = None
    if current_decade is not None:
        annuals = liunian_for_decade(
            current_decade,
            natal_palaces=natal_layout.palaces,
            reference_year=instant.year,
        )
        current_annual = next((a for a in annuals if a.is_current), None)

    months = liuyue_for_year(
        instant.year,
        natal_palaces=natal_layout.palaces,
        reference=instant,
    )
    current_month = next((m for m in months if m.is_current), None)

    day_period = liuri_for_date(
        instant.date(),
        natal_palaces=natal_layout.palaces,
        is_current=True,
    )

    def _ser(overlay: TransitOverlay | None) -> dict[str, Any] | None:
        return serialize_overlay(overlay) if overlay else None

    daxian_ov = overlay_for_daxian(current_decade, school=school) if current_decade else None
    liunian_ov = overlay_for_period(current_annual, school=school) if current_annual else None
    liuyue_ov = overlay_for_period(current_month, school=school) if current_month else None
    liuri_ov = overlay_for_period(day_period, school=school)

    return {
        "algorithm": ALGORITHM_SOURCE,
        "reference": instant.isoformat(),
        "nominal_age": age,
        "direction_zh": timeline.direction_zh,
        "mvp_required": list(MVP_REQUIRED_KINDS),
        "phase2_deferred": list(PHASE2_DEFERRED),
        "current": {
            "daxian": _ser(daxian_ov),
            "liunian": _ser(liunian_ov),
            "liuyue": _ser(liuyue_ov),
            "liuri": _ser(liuri_ov),
            "liushi": None,  # Phase 2
        },
        "birth": birth.isoformat(),  # year anchor only
    }


def serialize_decade(decade: DaxianDecade) -> dict[str, Any]:
    """JSON-friendly 大限 decade."""
    return {
        "index": decade.index,
        "label": decade.label,
        "start_age": decade.start_age,
        "end_age": decade.end_age,
        "start_year": decade.start_year,
        "life_branch": decade.life_branch,
        "life_branch_index": decade.life_branch_index,
        "stem": decade.stem,
        "stem_index": decade.stem_index,
        "is_current": decade.is_current,
    }


def serialize_period(period: BranchPeriod) -> dict[str, Any]:
    """JSON-friendly 流年/月/日 period."""
    return {
        "kind": period.kind,
        "kind_zh": TRANSIT_KIND_ZH[period.kind],
        "label": period.label,
        "pillar": serialize_ganzhi(period.pillar),
        "life_branch": period.life_branch,
        "life_branch_index": period.life_branch_index,
        "year": period.year,
        "month": period.month,
        "day": period.day,
        "is_current": period.is_current,
    }


def serialize_overlay(overlay: TransitOverlay) -> dict[str, Any]:
    """JSON-friendly transit overlay (rotation + 四化)."""
    return {
        "kind": overlay.kind,
        "kind_zh": overlay.kind_zh,
        "label": overlay.label,
        "life_branch_index": overlay.life_branch_index,
        "life_branch": BRANCHES_ZH[overlay.life_branch_index],
        "stem": STEMS_ZH[overlay.stem_index],
        "stem_index": overlay.stem_index,
        "is_current": overlay.is_current,
        "palaces": [p.to_dict() for p in overlay.palaces],
        "sihua": serialize_sihua(overlay.sihua),
        "meta": dict(overlay.meta or {}),
    }


def serialize_timeline(timeline: ZiWeiTransitTimeline) -> dict[str, Any]:
    """Serialize 大限 timeline for API / chart_json."""
    return {
        "schema": "ziwei_transits",
        "algorithm": ALGORITHM_SOURCE,
        "direction": "forward" if timeline.forward else "reverse",
        "direction_zh": timeline.direction_zh,
        "start_age": timeline.start_age,
        "bureau_number": timeline.bureau_number,
        "bureau_name_zh": timeline.bureau_name_zh,
        "ming_gong_position": timeline.ming_gong_position,
        "ming_gong_branch": BRANCHES_ZH[timeline.ming_gong_position],
        "year_stem": STEMS_ZH[timeline.year_stem_index],
        "year_stem_index": timeline.year_stem_index,
        "gender": timeline.gender.value,
        "birth_year": timeline.birth_year,
        "reference_age": timeline.reference_age,
        "mvp_required": list(MVP_REQUIRED_KINDS),
        "phase2_deferred": list(PHASE2_DEFERRED),
        "decades": [serialize_decade(d) for d in timeline.decades],
    }


def build_transits_from_chart(
    *,
    gender: Gender,
    year_stem_index: int,
    palaces: PalaceLayout,
    bureau: WuXingJu,
    birth_year: int,
    reference: datetime | None = None,
    school: str = DEFAULT_SCHOOL,
    decade_count: int = 12,
) -> dict[str, Any]:
    """High-level helper: timeline + current flags from chart pieces."""
    ref = reference or datetime.now(BEIJING_TZ)
    if ref.tzinfo is None:
        ref = ref.replace(tzinfo=BEIJING_TZ)
    ref = ref.astimezone(BEIJING_TZ)
    age = ref.year - birth_year + 1
    timeline = build_daxian_timeline(
        gender=gender,
        year_stem_index=year_stem_index,
        ming_gong_position=palaces.ming_gong_position,
        bureau=bureau,
        birth_year=birth_year,
        decade_count=decade_count,
        reference_age=age,
    )
    payload = serialize_timeline(timeline)
    payload["current_periods"] = flag_current_periods(
        timeline,
        natal_layout=palaces,
        reference=ref,
        school=school,
    )
    return payload


def verify_against_reference(
    case: Mapping[str, Any],
    *,
    gender: Gender,
    year_stem_index: int,
    ming_gong_position: int,
    bureau: WuXingJu,
    birth_year: int,
) -> None:
    """Assert timeline matches a golden ``expected`` block (raises on miss)."""
    expected = case["expected"]
    age = expected.get("reference_age")
    timeline = build_daxian_timeline(
        gender=gender,
        year_stem_index=year_stem_index,
        ming_gong_position=ming_gong_position,
        bureau=bureau,
        birth_year=birth_year,
        decade_count=len(expected.get("decades", [])) or 12,
        reference_age=age,
    )
    if timeline.direction_zh != expected["direction_zh"]:
        raise AssertionError(
            f"direction: got {timeline.direction_zh}, want {expected['direction_zh']}"
        )
    if timeline.start_age != expected["start_age"]:
        raise AssertionError(
            f"start_age: got {timeline.start_age}, want {expected['start_age']}"
        )
    for exp_d, got_d in zip(expected["decades"], timeline.decades, strict=False):
        if got_d.label != exp_d["label"]:
            raise AssertionError(
                f"decade {got_d.index} label: got {got_d.label}, want {exp_d['label']}"
            )
        if got_d.start_age != exp_d["start_age"] or got_d.end_age != exp_d["end_age"]:
            raise AssertionError(
                f"decade {got_d.index} ages: got {got_d.start_age}-{got_d.end_age}, "
                f"want {exp_d['start_age']}-{exp_d['end_age']}"
            )
        if got_d.life_branch_index != exp_d["life_branch_index"]:
            raise AssertionError(
                f"decade {got_d.index} branch: got {got_d.life_branch_index}, "
                f"want {exp_d['life_branch_index']}"
            )
