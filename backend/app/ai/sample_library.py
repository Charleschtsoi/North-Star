"""Approved push/daily line sample library for QA (NS-40).

Loads curated 繁中 (and stub EN) lines that pass tone + safety review.
Used for regression checks and as a calm fallback pool after moderation rejects.
"""

from __future__ import annotations

import json
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path
from typing import Literal


Kind = Literal["daily", "push"]


@dataclass(frozen=True, slots=True)
class ApprovedLine:
    """One QA-approved daily or push line."""

    id: str
    kind: Kind
    locale: str
    systems: tuple[str, ...]
    text: str
    approved: bool
    source: str


_DATA_PATH = Path(__file__).resolve().parent / "data" / "approved_daily_lines.json"


def sample_library_path() -> Path:
    """Return the path to the approved lines JSON file."""
    return _DATA_PATH


@lru_cache(maxsize=1)
def load_approved_lines() -> tuple[ApprovedLine, ...]:
    """Load and validate the approved sample library."""
    payload = json.loads(_DATA_PATH.read_text(encoding="utf-8"))
    lines: list[ApprovedLine] = []
    for raw in payload.get("lines") or []:
        if not raw.get("approved", False):
            continue
        lines.append(
            ApprovedLine(
                id=str(raw["id"]),
                kind=raw["kind"],  # type: ignore[arg-type]
                locale=str(raw.get("locale") or "zh-TW"),
                systems=tuple(raw.get("systems") or ()),
                text=str(raw["text"]),
                approved=True,
                source=str(raw.get("source") or ""),
            )
        )
    return tuple(lines)


def reset_sample_library_cache() -> None:
    """Clear the cached sample library (tests)."""
    load_approved_lines.cache_clear()


def approved_daily_lines(*, locale: str = "zh-TW") -> tuple[ApprovedLine, ...]:
    """Return approved daily insight lines for a locale."""
    loc = locale.lower()
    return tuple(
        line
        for line in load_approved_lines()
        if line.kind == "daily" and line.locale.lower().startswith(loc[:2])
    )


def approved_push_lines(*, locale: str = "zh-TW") -> tuple[ApprovedLine, ...]:
    """Return approved morning-push lines for a locale."""
    loc = locale.lower()
    return tuple(
        line
        for line in load_approved_lines()
        if line.kind == "push" and line.locale.lower().startswith(loc[:2])
    )


def pick_safe_fallback(*, locale: str = "zh-TW") -> str:
    """Pick a dual-system approved daily line as a moderation fallback."""
    dual = [
        line
        for line in approved_daily_lines(locale=locale)
        if "bazi" in line.systems and "ziwei" in line.systems
    ]
    if dual:
        return dual[0].text
    lines = approved_daily_lines(locale=locale)
    if lines:
        return lines[0].text
    if locale.lower().startswith("en"):
        return (
            "Today’s dual transit is a tempo cue, not a verdict—"
            "choose one focus and keep your boundaries."
        )
    return "八字給節奏，紫微給場域——今天先照顧自己的界限，再決定要往外用力多少。"


__all__ = [
    "ApprovedLine",
    "approved_daily_lines",
    "approved_push_lines",
    "load_approved_lines",
    "pick_safe_fallback",
    "reset_sample_library_cache",
    "sample_library_path",
]
