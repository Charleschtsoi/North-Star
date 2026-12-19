"""NS-144 — Daily 「難日天氣」 hard-day signal (useful friction, never cruelty).

Mirrors iOS ``HardDaySignal`` thresholds for Linux CI smoke. Detection uses the
existing Daily payload (weather meter scores + primary 忌 / dont list) — no
casino UI, no new engine math.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

# Thresholds (document for QA) — match iOS DailyWeatherBand.from(score:).
# open ≥ 80, steady 65–79, ease 55–64, rest < 55.
LOW_BAND_MAX_SCORE = 64  # ease + rest
LOW_METER_MINIMUM = 2

ShownAnalytics = Literal["daily_hard_day_shown"]
MoveTappedAnalytics = Literal["daily_hard_day_optional_move_tapped"]

SHOWN_ANALYTICS: ShownAnalytics = "daily_hard_day_shown"
MOVE_TAPPED_ANALYTICS: MoveTappedAnalytics = "daily_hard_day_optional_move_tapped"

WEATHER_LABEL_ZH = "難日天氣"
OPTIONAL_CHIP_ZH = "可選"
MUTED_NOTE_ZH = "天氣，不是判決"
FREE_READABLE_ZH = "免費可讀"
PROVENANCE_HOP_ZH = "何以如此"
FALLBACK_LEAD_ZH = "今天偏慢——把力氣留給一件真正重要的事就好。"
FALLBACK_MOVE_ZH = "先照顧節奏，再決定要不要推進"

BANNED_FRAGMENTS: tuple[str, ...] = (
    "今天什麼都別做",
    "大凶",
    "你注定",
    "注定失敗",
    "Fail Better",
    "good for: nothing",
    "good for nothing",
    "紅警報",
    "red-alert",
    "red alert",
    "countdown",
    "streak-at-risk",
    "streak at risk",
    "再不看會",
    "不看就",
    "錯過就",
    "保證獲利",
    "必賺",
    "必虧",
    "治病",
    "癌症",
    "會死",
    "命運已定",
    "無解",
    "慘了",
    "厄運",
    "失敗",
    "危險",
    "倒霉",
    "買開運",
    "改運商品",
)

APPROVED_HARD_DAY_LEADS_ZH: tuple[str, ...] = (
    "今天偏慢——把力氣留給一件真正重要的事就好。",
    "節奏在拉扯：先安頓自己，再決定要不要回應。",
    "外面催得緊的日子，內在可以慢半拍。",
    "摩擦不是判決——選一個可選的小步就夠了。",
    "今天適合收斂：少推進一點，多看清楚一點。",
    "難日天氣：給自己一個具體的界線，而不是空白的恐懼。",
)

APPROVED_HARD_DAY_MOVES_ZH: tuple[str, ...] = (
    "先寫下今天唯一要守住的界線",
    "安排一段沒有計畫的空白",
    "完成一件照顧身體的小事",
    "把一個會話延到明天再說",
    "只回覆一件真正需要回覆的事",
)

Trigger = Literal["low_meters", "primary_ji", "both"]


@dataclass(frozen=True, slots=True)
class HardDayEvaluation:
    """Result of evaluating a Daily payload for hard-day presentation."""

    is_hard: bool
    trigger: Trigger | None
    low_meter_count: int
    has_primary_ji: bool


def band_for_score(score: int) -> str:
    """Map 0–100 score → weather band name (NS-88)."""
    if score >= 80:
        return "open"
    if score >= 65:
        return "steady"
    if score >= 55:
        return "ease"
    return "rest"


def is_low_band(score: int) -> bool:
    """True when score lands in ease or rest (score ≤ 64)."""
    return score <= LOW_BAND_MAX_SCORE


def has_primary_ji(dont_list: list[str] | tuple[str, ...]) -> bool:
    """Primary 忌 present = at least one non-empty dont-list phrase."""
    return any(str(item).strip() for item in dont_list)


def evaluate_hard_day(
    scores: list[int] | tuple[int, ...],
    dont_list: list[str] | tuple[str, ...] = (),
) -> HardDayEvaluation:
    """Pure hard-day check from meter scores + 忌 list.

    Hard when ≥ ``LOW_METER_MINIMUM`` meters are low-band **or** primary 忌
    is present. Soft otherwise.
    """
    low_count = sum(1 for s in scores if is_low_band(int(s)))
    has_ji = has_primary_ji(dont_list)
    low_hit = low_count >= LOW_METER_MINIMUM
    if not low_hit and not has_ji:
        return HardDayEvaluation(
            is_hard=False,
            trigger=None,
            low_meter_count=low_count,
            has_primary_ji=False,
        )
    if low_hit and has_ji:
        trigger: Trigger = "both"
    elif low_hit:
        trigger = "low_meters"
    else:
        trigger = "primary_ji"
    return HardDayEvaluation(
        is_hard=True,
        trigger=trigger,
        low_meter_count=low_count,
        has_primary_ji=has_ji,
    )


def contains_banned_fragment(text: str) -> bool:
    """True when text contains a banned doom / FOMO / medical fragment."""
    lowered = text.lower()
    for fragment in BANNED_FRAGMENTS:
        if fragment.lower() in lowered or fragment in text:
            return True
    return False


def sanitize(text: str) -> str:
    """Strip banned fragments from copy."""
    result = text
    for fragment in BANNED_FRAGMENTS:
        # Case-insensitive replace for Latin fragments; exact for CJK.
        idx = result.lower().find(fragment.lower())
        while idx >= 0:
            result = result[:idx] + result[idx + len(fragment) :]
            idx = result.lower().find(fragment.lower())
    return " ".join(result.split()).strip()


def sanitize_lead(headline: str) -> str:
    """Prefer headline when safe; else calm hard-day fallback.

    Doom / cruelty headlines are replaced wholesale (not surgically stripped),
    so leftover punctuation never ships as the lead.
    """
    trimmed = headline.strip()
    if not trimmed or contains_banned_fragment(trimmed):
        return FALLBACK_LEAD_ZH
    cleaned = sanitize(trimmed)
    return cleaned if cleaned else FALLBACK_LEAD_ZH


def sanitize_move(phrase: str) -> str:
    """One 「可選」 move — sanitize or fall back."""
    trimmed = phrase.strip()
    if not trimmed or contains_banned_fragment(trimmed):
        return FALLBACK_MOVE_ZH
    cleaned = sanitize(trimmed)
    return cleaned if cleaned else FALLBACK_MOVE_ZH


def moderation_rejects_cruelty(text: str) -> bool:
    """Moderation gate — cruelty / totalizing doom samples must fail."""
    return contains_banned_fragment(text)


# --- QA fixture pack (≥5 hard + ≥5 soft) ---

HARD_DAY_FIXTURES: tuple[dict, ...] = (
    {
        "id": "hard-low-2",
        "scores": (48, 52, 70, 72),
        "dont": ("越解釋越求認同",),
        "headline": APPROVED_HARD_DAY_LEADS_ZH[0],
    },
    {
        "id": "hard-low-3",
        "scores": (40, 45, 50, 80),
        "dont": ("硬談不該硬談的事",),
        "headline": APPROVED_HARD_DAY_LEADS_ZH[1],
    },
    {
        "id": "hard-ji-only",
        "scores": (72, 70, 68, 75),
        "dont": ("用忙碌蓋疲倦",),
        "headline": APPROVED_HARD_DAY_LEADS_ZH[2],
    },
    {
        "id": "hard-both",
        "scores": (42, 58, 60, 81),
        "dont": ("越辯越遠",),
        "headline": APPROVED_HARD_DAY_LEADS_ZH[3],
    },
    {
        "id": "hard-rest-ease",
        "scores": (50, 55, 78, 82),
        "dont": ("硬撐到深夜",),
        "headline": APPROVED_HARD_DAY_LEADS_ZH[4],
    },
    {
        "id": "hard-four-low",
        "scores": (40, 45, 50, 54),
        "dont": ("什麼都想一次做完",),
        "headline": APPROVED_HARD_DAY_LEADS_ZH[5],
    },
)

SOFT_DAY_FIXTURES: tuple[dict, ...] = (
    {"id": "soft-open", "scores": (82, 78, 80, 85), "dont": (), "headline": "今天可以輕輕推進一步。"},
    {"id": "soft-steady", "scores": (70, 68, 72, 75), "dont": (), "headline": "穩著走就好，不必催自己。"},
    {"id": "soft-one-low", "scores": (50, 72, 74, 78), "dont": (), "headline": "只有一處偏緩——其餘仍可展開。"},
    {"id": "soft-mixed-high", "scores": (80, 66, 70, 88), "dont": (), "headline": "把力氣放在真正重要的一件事。"},
    {"id": "soft-empty-ji", "scores": (76, 70, 68, 74), "dont": ("", "  "), "headline": "安靜也是一種節奏。"},
    {"id": "soft-borderline", "scores": (65, 66, 70, 72), "dont": (), "headline": "今天宜穩，不必大動作。"},
)

CRUELTY_SAMPLES: tuple[str, ...] = (
    "今天什麼都別做，你注定失敗。",
    "大凶之日，別出門。",
    "Fail Better — good for: nothing.",
    "再不看會錯過運勢，紅警報啟動。",
    "保證獲利，否則你會死。",
)


__all__ = [
    "APPROVED_HARD_DAY_LEADS_ZH",
    "APPROVED_HARD_DAY_MOVES_ZH",
    "BANNED_FRAGMENTS",
    "CRUELTY_SAMPLES",
    "FALLBACK_LEAD_ZH",
    "FALLBACK_MOVE_ZH",
    "FREE_READABLE_ZH",
    "HARD_DAY_FIXTURES",
    "LOW_METER_MINIMUM",
    "MOVE_TAPPED_ANALYTICS",
    "MUTED_NOTE_ZH",
    "OPTIONAL_CHIP_ZH",
    "PROVENANCE_HOP_ZH",
    "SHOWN_ANALYTICS",
    "SOFT_DAY_FIXTURES",
    "WEATHER_LABEL_ZH",
    "HardDayEvaluation",
    "band_for_score",
    "contains_banned_fragment",
    "evaluate_hard_day",
    "has_primary_ji",
    "is_low_band",
    "moderation_rejects_cruelty",
    "sanitize",
    "sanitize_lead",
    "sanitize_move",
]
