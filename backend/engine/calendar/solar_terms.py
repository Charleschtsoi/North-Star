"""24 節氣 (solar terms) with minute-level boundary detection.

Algorithm source
----------------
壽星天文曆 (Shou Xing astronomical calendar) via the ``sxtwl`` library —
the same engine used by :mod:`engine.calendar.lunar`. Product Spec §5.4
requires solar-term boundaries precise to the minute so 八字 month pillars
(月柱) change at the correct instant.

Time base
---------
Returned datetimes are **北京時間** (China Standard Time, ``Asia/Shanghai``,
UTC+8). Traditional Chinese almanacs and 八字排盤 use this civil zone for
節氣, not the birth-place local zone (真太陽時 is applied separately in NS-07).

節 vs 中氣
----------
The 24 terms alternate 節 (jie) / 中氣 (zhongqi). Month pillars advance only
at **節** boundaries (小寒、立春、驚蟄、…), never at 中氣 (冬至、雨水、春分、…).
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
from enum import Enum
from typing import Iterable
from zoneinfo import ZoneInfo

import sxtwl

# Supported civil range shared with the lunar converter (NS-05).
YEAR_MIN = 1900
YEAR_MAX = 2100

BEIJING_TZ = ZoneInfo("Asia/Shanghai")

# Index 0 = 冬至 — the conventional sxtwl / 壽星 ordering.
SOLAR_TERM_NAMES_ZH: tuple[str, ...] = (
    "冬至",
    "小寒",
    "大寒",
    "立春",
    "雨水",
    "驚蟄",
    "春分",
    "清明",
    "穀雨",
    "立夏",
    "小滿",
    "芒種",
    "夏至",
    "小暑",
    "大暑",
    "立秋",
    "處暑",
    "白露",
    "秋分",
    "寒露",
    "霜降",
    "立冬",
    "小雪",
    "大雪",
)

# 節 that open 八字 months (丑→寅→…→子). Odd indices when 0 = 冬至.
JIE_INDEXES: tuple[int, ...] = (1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23)

ALGORITHM_SOURCE = (
    "壽星天文曆 (Shou Xing) via sxtwl.getJieQiByYear / Day.getJieQiJD"
)


class SolarTermKind(str, Enum):
    """Whether a term is a month-opening 節 or a mid-month 中氣."""

    JIE = "jie"  # 節 — month pillar boundary
    ZHONG = "zhong"  # 中氣 — does not change 月柱


class SolarTermError(ValueError):
    """Raised when a year or datetime is outside the supported 節氣 range."""


@dataclass(frozen=True, slots=True)
class SolarTerm:
    """One 節氣 instant with Traditional Chinese name and classification.

    Attributes
    ----------
    index:
        0–23 in 壽星 order (0 = 冬至, 3 = 立春, …).
    name_zh:
        Traditional Chinese term name (e.g. ``立春``).
    kind:
        :attr:`SolarTermKind.JIE` or :attr:`SolarTermKind.ZHONG`.
    at:
        Instant in 北京時間, truncated to whole minutes (minute precision).
    """

    index: int
    name_zh: str
    kind: SolarTermKind
    at: datetime

    @property
    def is_jie(self) -> bool:
        """True when this term opens an 八字 month (節, not 中氣)."""
        return self.kind is SolarTermKind.JIE


def is_jie_index(index: int) -> bool:
    """Return True if ``index`` is a 節 (month-pillar boundary)."""
    if not 0 <= index <= 23:
        raise SolarTermError(f"節氣 index must be 0–23, got {index}")
    return index % 2 == 1


def _validate_year(year: int) -> None:
    if year < YEAR_MIN or year > YEAR_MAX:
        raise SolarTermError(
            f"Year {year} out of supported range {YEAR_MIN}–{YEAR_MAX}"
        )


def _jd_to_beijing(jd: float) -> datetime:
    """Convert sxtwl Julian Day to a minute-precision 北京時間 datetime.

    ``sxtwl.JD2DD`` yields the civil clock used by 壽星萬年曆 (CST / UTC+8).
    Sub-minute fractions are truncated so boundaries are minute-stable for
    八字 month-pillar comparisons.
    """
    t = sxtwl.JD2DD(jd)
    # ``t.s`` may be fractional; drop sub-minute precision intentionally.
    return datetime(
        int(t.Y),
        int(t.M),
        int(t.D),
        int(t.h),
        int(t.m),
        tzinfo=BEIJING_TZ,
    )


def _from_info(info: sxtwl.JieQiInfo) -> SolarTerm:
    index = int(info.jqIndex)
    kind = SolarTermKind.JIE if is_jie_index(index) else SolarTermKind.ZHONG
    return SolarTerm(
        index=index,
        name_zh=SOLAR_TERM_NAMES_ZH[index],
        kind=kind,
        at=_jd_to_beijing(info.jd),
    )


def solar_terms_for_year(year: int) -> list[SolarTerm]:
    """Return the 24 節氣 of the solar year beginning at 立春 of ``year``.

    ``sxtwl.getJieQiByYear(year)`` yields 立春(year) … 大寒(year+1) plus the
    next 立春 (25 points). This function returns the first 24 — 立春 through
    大寒 — covering one full 八字 solar year.
    """
    _validate_year(year)
    raw = sxtwl.getJieQiByYear(year)
    if len(raw) < 24:
        raise SolarTermError(
            f"sxtwl returned {len(raw)} terms for {year}; expected ≥24"
        )
    terms = [_from_info(info) for info in raw[:24]]
    # Sanity: solar year must start at 立春.
    if terms[0].index != 3 or terms[0].name_zh != "立春":
        raise SolarTermError(
            f"Expected 立春 as first term for {year}, got {terms[0].name_zh}"
        )
    return terms


def jie_boundaries_for_year(year: int) -> list[SolarTerm]:
    """Return only the 節 (month-pillar) boundaries in the solar year ``year``.

    Includes the twelve 節 from 立春 through 小寒 (which falls in January of
    ``year + 1``). The trailing 立春 of ``year + 1`` is omitted; call
    ``jie_boundaries_for_year(year + 1)`` for the next cycle.
    """
    return [term for term in solar_terms_for_year(year) if term.is_jie]


def all_solar_terms(year_start: int = YEAR_MIN, year_end: int = YEAR_MAX) -> list[SolarTerm]:
    """Compute every 節氣 from solar year ``year_start`` through ``year_end``.

    Useful for bulk validation across 1900–2100. Duplicate calendar instants
    are not expected across adjacent years' 24-term windows (each solar year
    is 立春→大寒).
    """
    _validate_year(year_start)
    _validate_year(year_end)
    if year_start > year_end:
        raise SolarTermError("year_start must be ≤ year_end")
    out: list[SolarTerm] = []
    for year in range(year_start, year_end + 1):
        out.extend(solar_terms_for_year(year))
    return out


def _iter_jie_around(year: int) -> Iterable[SolarTerm]:
    """Yield 節 from the previous, current, and next solar years."""
    for y in (year - 1, year, year + 1):
        if y < YEAR_MIN or y > YEAR_MAX:
            continue
        yield from jie_boundaries_for_year(y)
    # 立春 of YEAR_MAX + 1 is included in getJieQiByYear(YEAR_MAX) as the
    # 25th point — expose it so late-2100 dates still resolve a closing bound.
    if year >= YEAR_MAX - 1:
        raw = sxtwl.getJieQiByYear(YEAR_MAX)
        if len(raw) >= 25:
            trailing = _from_info(raw[24])
            if trailing.is_jie:
                yield trailing


def month_pillar_jie(dt: datetime) -> SolarTerm:
    """Return the 節 that opens the 八字 month containing ``dt``.

    Month pillars use **節** boundaries only. A datetime falling on a 中氣
    (e.g. 雨水、春分) stays in the month opened by the preceding 節
    (立春、驚蟄, …).

    ``dt`` may be naive (interpreted as 北京時間) or timezone-aware (converted
    to 北京時間 before comparison).
    """
    instant = _as_beijing(dt)
    year = instant.year
    # Clamp lookup years into the supported window while still resolving
    # January dates via the previous solar year's 小寒 / 大雪.
    probe_year = min(max(year, YEAR_MIN), YEAR_MAX)

    jies = sorted(_iter_jie_around(probe_year), key=lambda t: t.at)
    if not jies:
        raise SolarTermError(f"No 節 boundaries available near {instant!r}")

    opening: SolarTerm | None = None
    for jie in jies:
        if jie.at <= instant:
            opening = jie
        else:
            break

    if opening is None:
        raise SolarTermError(
            f"No 節 on or before {instant.isoformat()} in supported range"
        )
    return opening


def _as_beijing(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=BEIJING_TZ)
    return dt.astimezone(BEIJING_TZ)


def _iter_all_terms_around(year: int) -> Iterable[SolarTerm]:
    """Yield all 24 節氣 from the previous, current, and next solar years."""
    for y in (year - 1, year, year + 1):
        if y < YEAR_MIN or y > YEAR_MAX:
            continue
        yield from solar_terms_for_year(y)
    if year >= YEAR_MAX - 1:
        raw = sxtwl.getJieQiByYear(YEAR_MAX)
        if len(raw) >= 25:
            yield _from_info(raw[24])


def current_solar_term(dt: datetime) -> SolarTerm:
    """Return the most recent of the 24 節氣 at or before ``dt`` (NS-06 / NS-152).

    Unlike :func:`month_pillar_jie`, this includes 中氣 (雨水、春分, …) so
    retention can detect any seasonal boundary crossing — not only 节 that
    open 八字 months.
    """
    instant = _as_beijing(dt)
    probe_year = min(max(instant.year, YEAR_MIN), YEAR_MAX)
    terms = sorted(_iter_all_terms_around(probe_year), key=lambda t: t.at)
    if not terms:
        raise SolarTermError(f"No 節氣 available near {instant!r}")

    current: SolarTerm | None = None
    for term in terms:
        if term.at <= instant:
            current = term
        else:
            break

    if current is None:
        raise SolarTermError(
            f"No 節氣 on or before {instant.isoformat()} in supported range"
        )
    return current


def term_id(term: SolarTerm) -> str:
    """Stable invite key for one 節氣 instant (``YYYY-MM-DD#index``)."""
    return f"{term.at.date().isoformat()}#{term.index}"


def new_solar_term_since(
    last_open: datetime,
    now: datetime | None = None,
) -> SolarTerm | None:
    """Return the current 節氣 when a boundary crossed since ``last_open``.

    Used by NS-152 「節氣新氣」 soft re-invite. Returns ``None`` when the user
    is still inside the same term that was current at last open.
    """
    instant = _as_beijing(now or datetime.now(tz=BEIJING_TZ))
    previous = current_solar_term(last_open)
    current = current_solar_term(instant)
    if term_id(previous) == term_id(current):
        return None
    return current
