"""八字 — 大運 / 流年 / 流月 timeline (NS-11).

Product Spec §2.1 / §5.4: compute 10-year 大運 decades and 流年/流月
drill-down so users can explore luck cycles over time.

Algorithm (子平 / 三命通會)
-------------------------
1. **起運方向** — 陽男陰女順行 · 陰男陽女逆行
   (year-stem yin/yang × gender).
2. **起運歲數** — days from 真太陽時 birth to the adjacent **節**
   (next 節 when 順, previous 節 when 逆) ÷ 3.
3. **大運干支** — step the natal **月柱** forward/back one 六十甲子
   position per decade.
4. **流年** — civil-year 干支 via ``(year - 4) % 60`` inside a decade.
5. **流月** — 五虎遁 from the 流年 stem, 寅月起 through 丑月.

Current decade / 流年 / 流月 are flagged against a reference instant
(default: now in 北京時間).
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
from typing import Any, Mapping, Sequence

from engine.bazi.chart import BaziChart, Gender
from engine.calendar.solar_terms import (
    ALGORITHM_SOURCE as JIEQI_ALGORITHM,
    BEIJING_TZ,
    YEAR_MAX,
    YEAR_MIN,
    SolarTerm,
    SolarTermError,
    jie_boundaries_for_year,
)
from engine.calendar.stem_branch import (
    ALGORITHM_SOURCE as STEM_BRANCH_ALGORITHM,
    GanZhi,
    ganzhi_from_sexagenary_index,
)

ALGORITHM_SOURCE = (
    f"大運起運 = gender×year-stem yin/yang + 節距÷3 via {JIEQI_ALGORITHM}; "
    f"pillars via {STEM_BRANCH_ALGORITHM}; 流月 五虎遁"
)

# 五虎遁: year stem index → 寅-month stem index (same table as stem_branch).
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

# 寅 … 丑 month names for 流月 labels.
_LIUYUE_BRANCH_ORDER: tuple[int, ...] = (2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 0, 1)


class DayunError(ValueError):
    """Invalid input or failed 大運 / 流年 / 流月 calculation."""


@dataclass(frozen=True, slots=True)
class DayunDecade:
    """One 10-year 大運 decade (大運).

    Attributes
    ----------
    index:
        0-based order in the timeline.
    pillar:
        干支 of this decade.
    start_age, end_age:
        Inclusive age range in years (起運 rounded).
    start_year:
        Approximate civil year when the decade opens
        (``birth_year + start_age``).
    is_current:
        True when a reference age falls in ``[start_age, end_age]``.
    """

    index: int
    pillar: GanZhi
    start_age: int
    end_age: int
    start_year: int
    is_current: bool = False

    @property
    def label(self) -> str:
        """干支 label (e.g. ``戊申``)."""
        return self.pillar.label


@dataclass(frozen=True, slots=True)
class LiunianYear:
    """One 流年 (annual luck) inside a 大運 decade."""

    year: int
    pillar: GanZhi
    is_current: bool = False

    @property
    def label(self) -> str:
        return self.pillar.label


@dataclass(frozen=True, slots=True)
class LiuyueMonth:
    """One 流月 under a selected 流年 (寅起十二月)."""

    month_index: int  # 0 = 寅月 … 11 = 丑月
    pillar: GanZhi
    is_current: bool = False

    @property
    def label(self) -> str:
        return self.pillar.label

    @property
    def branch_zh(self) -> str:
        return self.pillar.branch

    @property
    def month_name_zh(self) -> str:
        return f"{self.pillar.branch}月"


@dataclass(frozen=True, slots=True)
class DayunTimeline:
    """Full 大運 timeline with direction and 起運 metadata.

    Attributes
    ----------
    forward:
        ``True`` = 順行, ``False`` = 逆行.
    start_age_years:
        Exact 起運 age (days_to_jie / 3) before integer rounding.
    qi_yun_days:
        Absolute day span to the adjacent 節 used for 起運.
    adjacent_jie:
        The 節 that drove 起運.
    decades:
        Sequence of 10-year 大運 pillars.
    birth_year:
        Civil birth year (for start_year math).
    gender:
        Birth gender used for direction.
    year_stem_yang:
        Whether the natal year stem is 陽.
    """

    forward: bool
    start_age_years: float
    qi_yun_days: float
    adjacent_jie: SolarTerm
    decades: tuple[DayunDecade, ...]
    birth_year: int
    gender: Gender
    year_stem_yang: bool

    @property
    def direction_zh(self) -> str:
        """Traditional Chinese direction label."""
        return "順行" if self.forward else "逆行"

    def decade_index_for_age(self, age_years: int) -> int | None:
        """Return decade index containing ``age_years`` (or edge clamp)."""
        if not self.decades:
            return None
        for i, d in enumerate(self.decades):
            if d.start_age <= age_years <= d.end_age:
                return i
        if age_years < self.decades[0].start_age:
            return 0
        return len(self.decades) - 1


def is_yang_stem(stem_index: int) -> bool:
    """Return True when heavenly stem index is 陽 (甲丙戊庚壬)."""
    if not 0 <= stem_index <= 9:
        raise DayunError(f"stem_index out of range: {stem_index}")
    return stem_index % 2 == 0


def dayun_direction(*, gender: Gender, year_stem_index: int) -> bool:
    """Return ``True`` for 順行, ``False`` for 逆行.

    Rule: 陽男陰女順行 · 陰男陽女逆行.
    """
    yang = is_yang_stem(year_stem_index)
    male = gender is Gender.MALE
    return (male and yang) or ((not male) and (not yang))


def step_sexagenary(base: GanZhi, delta: int) -> GanZhi:
    """Step a 干支 by ``delta`` positions on the 六十甲子 cycle."""
    return ganzhi_from_sexagenary_index((base.sexagenary_index + delta) % 60)


def _as_beijing(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=BEIJING_TZ)
    return dt.astimezone(BEIJING_TZ)


def adjacent_jie(instant: datetime, *, forward: bool) -> SolarTerm:
    """Return the next (順) or previous (逆) month-opening 節 around ``instant``."""
    probe = _as_beijing(instant)
    year = probe.year
    jies: list[SolarTerm] = []
    for y in (year - 1, year, year + 1):
        if YEAR_MIN <= y <= YEAR_MAX:
            try:
                jies.extend(jie_boundaries_for_year(y))
            except SolarTermError:
                continue
    if not jies:
        raise DayunError(f"No 節 boundaries near {probe.isoformat()}")
    jies.sort(key=lambda t: t.at)

    if forward:
        for jie in jies:
            if jie.at > probe:
                return jie
        raise DayunError(f"No next 節 after {probe.isoformat()}")

    for jie in reversed(jies):
        if jie.at < probe:
            return jie
    raise DayunError(f"No previous 節 before {probe.isoformat()}")


def qi_yun_age_years(instant: datetime, *, forward: bool) -> tuple[float, float, SolarTerm]:
    """Compute 起運 age = |days to adjacent 節| / 3.

    Returns
    -------
    (age_years, day_span, adjacent_jie)
    """
    jie = adjacent_jie(instant, forward=forward)
    probe = _as_beijing(instant)
    day_span = abs((jie.at - probe).total_seconds()) / 86400.0
    years = day_span / 3.0
    # Classical tables rarely exceed ~12 years; clamp pathological edges.
    years = max(0.0, min(years, 12.0))
    return years, day_span, jie


def build_dayun_timeline(
    chart: BaziChart,
    *,
    decade_count: int = 8,
    reference: datetime | None = None,
) -> DayunTimeline:
    """Build the 大運 decade sequence for a cast 八字 chart.

    Parameters
    ----------
    chart:
        Natal :class:`BaziChart` (uses 真太陽時 + month pillar + gender).
    decade_count:
        Number of 10-year decades to emit (default 8 ≈ ages through ~80).
    reference:
        Instant used to flag the current decade (default: now 北京時間).
    """
    if decade_count < 1:
        raise DayunError("decade_count must be ≥ 1")

    gender = chart.input.gender
    year_stem = chart.pillars.year.ganzhi
    month = chart.pillars.month.ganzhi
    forward = dayun_direction(gender=gender, year_stem_index=year_stem.stem_index)
    instant = chart.true_solar.true_solar_datetime
    start_age, day_span, jie = qi_yun_age_years(instant, forward=forward)
    start_age_int = max(0, int(round(start_age)))
    birth_year = chart.solar_date.year

    ref = _as_beijing(reference) if reference is not None else datetime.now(BEIJING_TZ)
    ref_age = max(0, ref.year - birth_year)

    decades: list[DayunDecade] = []
    for i in range(decade_count):
        step = (i + 1) if forward else -(i + 1)
        pillar = step_sexagenary(month, step)
        age0 = start_age_int + i * 10
        age1 = age0 + 9
        decades.append(
            DayunDecade(
                index=i,
                pillar=pillar,
                start_age=age0,
                end_age=age1,
                start_year=birth_year + age0,
                is_current=age0 <= ref_age <= age1,
            )
        )

    # If reference is before 起運, mark first decade current for UI focus.
    if decades and not any(d.is_current for d in decades) and ref_age < decades[0].start_age:
        first = decades[0]
        decades[0] = DayunDecade(
            index=first.index,
            pillar=first.pillar,
            start_age=first.start_age,
            end_age=first.end_age,
            start_year=first.start_year,
            is_current=True,
        )

    return DayunTimeline(
        forward=forward,
        start_age_years=start_age,
        qi_yun_days=day_span,
        adjacent_jie=jie,
        decades=tuple(decades),
        birth_year=birth_year,
        gender=gender,
        year_stem_yang=is_yang_stem(year_stem.stem_index),
    )


def liunian_for_decade(
    decade: DayunDecade,
    *,
    reference_year: int | None = None,
) -> tuple[LiunianYear, ...]:
    """Return 10 流年 pillars covering ``decade.start_year`` … ``+9``."""
    years: list[LiunianYear] = []
    for offset in range(10):
        y = decade.start_year + offset
        pillar = ganzhi_from_sexagenary_index((y - 4) % 60)
        years.append(
            LiunianYear(
                year=y,
                pillar=pillar,
                is_current=reference_year is not None and y == reference_year,
            )
        )
    return tuple(years)


def liuyue_for_year(
    annual: LiunianYear | GanZhi | int,
    *,
    reference_month_branch: int | None = None,
) -> tuple[LiuyueMonth, ...]:
    """Return 12 流月 pillars via 五虎遁 (寅起).

    Parameters
    ----------
    annual:
        A :class:`LiunianYear`, year :class:`GanZhi`, or civil year int.
    reference_month_branch:
        Optional 地支 index (0=子…11=亥) to flag the current 流月.
    """
    if isinstance(annual, LiunianYear):
        year_stem_index = annual.pillar.stem_index
    elif isinstance(annual, GanZhi):
        year_stem_index = annual.stem_index
    elif isinstance(annual, int):
        year_stem_index = ganzhi_from_sexagenary_index((annual - 4) % 60).stem_index
    else:
        raise DayunError(f"Unsupported annual type: {type(annual)!r}")

    yin_stem = _YEAR_STEM_TO_YIN_MONTH_STEM[year_stem_index]
    months: list[LiuyueMonth] = []
    for offset, branch in enumerate(_LIUYUE_BRANCH_ORDER):
        stem = (yin_stem + offset) % 10
        pillar = GanZhi(stem_index=stem, branch_index=branch)
        months.append(
            LiuyueMonth(
                month_index=offset,
                pillar=pillar,
                is_current=(
                    reference_month_branch is not None
                    and branch == reference_month_branch
                ),
            )
        )
    return tuple(months)


def flag_current_periods(
    timeline: DayunTimeline,
    *,
    reference: datetime | None = None,
) -> dict[str, Any]:
    """Flag current 大運 / 流年 / 流月 against ``reference``.

    Returns a dict ready for serializers / API payloads.
    """
    ref = _as_beijing(reference) if reference is not None else datetime.now(BEIJING_TZ)
    age = max(0, ref.year - timeline.birth_year)
    idx = timeline.decade_index_for_age(age)
    decade = timeline.decades[idx] if idx is not None else None

    annuals = liunian_for_decade(decade, reference_year=ref.year) if decade else ()
    current_annual = next((a for a in annuals if a.is_current), None)
    if current_annual is None and annuals:
        # Clamp to decade edges when civil year falls outside the decade window.
        if ref.year < decade.start_year:  # type: ignore[union-attr]
            current_annual = annuals[0]
        elif ref.year > decade.start_year + 9:  # type: ignore[union-attr]
            current_annual = annuals[-1]

    # 流月 branch from 節-based month pillar at reference.
    from engine.calendar.stem_branch import month_ganzhi

    try:
        month_gz = month_ganzhi(ref)
        month_branch = month_gz.branch_index
    except Exception:
        month_branch = None

    monthlies = (
        liuyue_for_year(current_annual, reference_month_branch=month_branch)
        if current_annual is not None
        else ()
    )
    current_month = next((m for m in monthlies if m.is_current), None)

    return {
        "reference_iso": ref.isoformat(),
        "age_years": age,
        "decade": serialize_decade(decade) if decade else None,
        "liunian": serialize_liunian(current_annual) if current_annual else None,
        "liuyue": serialize_liuyue(current_month) if current_month else None,
        "direction_zh": timeline.direction_zh,
        "start_age_years": timeline.start_age_years,
    }


def serialize_decade(decade: DayunDecade) -> dict[str, Any]:
    """JSON-friendly 大運 decade."""
    return {
        "index": decade.index,
        "label": decade.label,
        "stem": decade.pillar.stem,
        "branch": decade.pillar.branch,
        "start_age": decade.start_age,
        "end_age": decade.end_age,
        "start_year": decade.start_year,
        "is_current": decade.is_current,
    }


def serialize_liunian(annual: LiunianYear) -> dict[str, Any]:
    """JSON-friendly 流年."""
    return {
        "year": annual.year,
        "label": annual.label,
        "stem": annual.pillar.stem,
        "branch": annual.pillar.branch,
        "is_current": annual.is_current,
    }


def serialize_liuyue(month: LiuyueMonth) -> dict[str, Any]:
    """JSON-friendly 流月."""
    return {
        "month_index": month.month_index,
        "month_name_zh": month.month_name_zh,
        "label": month.label,
        "stem": month.pillar.stem,
        "branch": month.pillar.branch,
        "is_current": month.is_current,
    }


def serialize_dayun_timeline(
    timeline: DayunTimeline,
    *,
    include_liunian: bool = False,
    reference: datetime | None = None,
) -> dict[str, Any]:
    """Serialize a full timeline (optional per-decade 流年)."""
    ref = _as_beijing(reference) if reference is not None else None
    decades_out: list[dict[str, Any]] = []
    for d in timeline.decades:
        row = serialize_decade(d)
        if include_liunian:
            ref_year = ref.year if ref is not None else None
            row["liunian"] = [
                serialize_liunian(a)
                for a in liunian_for_decade(d, reference_year=ref_year)
            ]
        decades_out.append(row)

    return {
        "algorithm": ALGORITHM_SOURCE,
        "direction": "forward" if timeline.forward else "reverse",
        "direction_zh": timeline.direction_zh,
        "year_stem_yang": timeline.year_stem_yang,
        "gender": timeline.gender.value,
        "start_age_years": timeline.start_age_years,
        "start_age_rounded": timeline.decades[0].start_age if timeline.decades else 0,
        "qi_yun_days": timeline.qi_yun_days,
        "adjacent_jie": {
            "name_zh": timeline.adjacent_jie.name_zh,
            "at": timeline.adjacent_jie.at.isoformat(),
            "index": timeline.adjacent_jie.index,
        },
        "birth_year": timeline.birth_year,
        "decades": decades_out,
        "current": flag_current_periods(timeline, reference=ref),
    }


def build_dayun_from_chart_dict(
    chart: BaziChart,
    *,
    decade_count: int = 8,
    reference: datetime | None = None,
) -> Mapping[str, Any]:
    """Convenience: timeline + current flags as one serializable mapping."""
    timeline = build_dayun_timeline(
        chart, decade_count=decade_count, reference=reference
    )
    return serialize_dayun_timeline(
        timeline, include_liunian=True, reference=reference
    )


def verify_against_reference(
    actual: Mapping[str, Any],
    expected: Mapping[str, Any],
    *,
    paths: Sequence[str] | None = None,
) -> list[str]:
    """Compare golden reference fields; return human-readable diffs.

    Used by NS-11 golden tests. Checks direction, 起運 ages, and decade
    labels by default.
    """
    checks = paths or (
        "direction_zh",
        "start_age_rounded",
        "decades.0.label",
        "decades.1.label",
        "decades.0.start_age",
    )
    diffs: list[str] = []

    def _get(obj: Any, path: str) -> Any:
        cur = obj
        for part in path.split("."):
            if part.isdigit():
                cur = cur[int(part)]
            else:
                cur = cur[part]
        return cur

    for path in checks:
        try:
            a = _get(actual, path)
            e = _get(expected, path)
        except (KeyError, IndexError, TypeError) as exc:
            diffs.append(f"{path}: missing ({exc})")
            continue
        if a != e:
            diffs.append(f"{path}: expected={e!r} actual={a!r}")
    return diffs
