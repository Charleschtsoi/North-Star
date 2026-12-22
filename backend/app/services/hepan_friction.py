"""NS-147 — 合盤 「難處天氣」 friction signal (useful friction, never doom).

Mirrors iOS ``HepanFrictionSignal`` thresholds for Linux CI smoke. Detection
uses the existing dual 合盤 scores (NS-36 / NS-105 rhythm bands) — no fate %
UI, no rewritten scoring math.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Literal

# Thresholds (document for QA) — match iOS HepanRhythmBand.from(score:).
# smooth ≥ 70, notice 50–69, practice < 50.
# Low bands = notice + practice (score < 70).
LOW_BAND_MAX_SCORE = 69
PRACTICE_MAX_SCORE = 49
LOW_METER_MINIMUM = 2

ShownAnalytics = Literal["hepan_friction_shown"]
MoveTappedAnalytics = Literal["hepan_friction_optional_move_tapped"]

SHOWN_ANALYTICS: ShownAnalytics = "hepan_friction_shown"
MOVE_TAPPED_ANALYTICS: MoveTappedAnalytics = "hepan_friction_optional_move_tapped"

WEATHER_LABEL_ZH = "難處天氣"
OPTIONAL_CHIP_ZH = "可選"
MUTED_NOTE_ZH = "相處天氣，不是判決"
FREE_READABLE_ZH = "免費可讀"
PROVENANCE_HOP_ZH = "何以如此"
FALLBACK_LEAD_ZH = "節奏偏緊——先把力氣留給一句溫和的話就好。"
FALLBACK_MOVE_ZH = "先聽完再說一次「我懂了」"

BANNED_FRAGMENTS: tuple[str, ...] = (
    "不合",
    "不合婚",
    "不合盤",
    "大凶",
    "注定分手",
    "注定不合",
    "你們注定",
    "無緣",
    "不能在一起",
    "壞配",
    "差配",
    "配對失敗",
    "合婚失敗",
    "婚姻門檻",
    "soulmate %",
    "soulmate%",
    "fate %",
    "fate%",
    "romance score",
    "愛情分數",
    "最差配對",
    "不宜往來",
    "命運已定",
    "無解",
    "壞運",
    "保證獲利",
    "治病",
    "會死",
    "紅警報",
    "red-alert",
    "streak",
    "錯過就",
    "再不看會",
    "買開運",
    "改運商品",
    "bad match",
    "doomed match",
    "incompatible marriage",
)

APPROVED_FRICTION_LEADS_ZH: tuple[str, ...] = (
    "節奏偏緊——先把力氣留給一句溫和的話就好。",
    "相處天氣在拉扯：先聽完，再決定要不要回應。",
    "摩擦不是判決——選一個可選的小步就夠了。",
    "今天適合慢半拍：少推進一點，多留一點空間。",
    "難處天氣：給彼此一個具體的界線，而不是空白的恐懼。",
    "雙盤步調不一——先對齊一件小事，其餘可以明天。",
)

APPROVED_FRICTION_MOVES_ZH: tuple[str, ...] = (
    "先聽完再說一次「我懂了」",
    "把一個會話延到雙方都有空再說",
    "只回覆一件真正需要回覆的事",
    "先寫下今天唯一要守住的界線",
    "用一句問候代替一場硬談",
)

Trigger = Literal["low_meters", "primary_chong_xing", "both"]


@dataclass(frozen=True, slots=True)
class HepanFrictionEvaluation:
    """Result of evaluating a 合盤 payload for friction presentation."""

    is_friction: bool
    trigger: Trigger | None
    low_meter_count: int
    has_primary_chong_xing: bool


def band_for_score(score: int) -> str:
    """Map 0–100 score → HepanRhythmBand name (NS-105)."""
    if score >= 70:
        return "smooth"
    if score >= 50:
        return "notice"
    return "practice"


def is_low_band(score: int) -> bool:
    """True when score lands in notice or practice (score ≤ 69)."""
    return int(score) <= LOW_BAND_MAX_SCORE


def has_primary_chong_xing(bazi_score: int, ziwei_score: int) -> bool:
    """Primary 沖/刑-class proxy: any practice-band meter (score < 50)."""
    return int(bazi_score) <= PRACTICE_MAX_SCORE or int(ziwei_score) <= PRACTICE_MAX_SCORE


def evaluate_hepan_friction(
    bazi_score: int,
    ziwei_score: int,
) -> HepanFrictionEvaluation:
    """Pure friction check from dual scores.

    Friction when ≥ ``LOW_METER_MINIMUM`` meters are low-band **or** primary
    沖/刑-class (any practice meter). Ease otherwise.
    """
    scores = (int(bazi_score), int(ziwei_score))
    low_count = sum(1 for s in scores if is_low_band(s))
    has_chong = has_primary_chong_xing(bazi_score, ziwei_score)
    low_hit = low_count >= LOW_METER_MINIMUM
    if not low_hit and not has_chong:
        return HepanFrictionEvaluation(
            is_friction=False,
            trigger=None,
            low_meter_count=low_count,
            has_primary_chong_xing=False,
        )
    if low_hit and has_chong:
        trigger: Trigger = "both"
    elif low_hit:
        trigger = "low_meters"
    else:
        trigger = "primary_chong_xing"
    return HepanFrictionEvaluation(
        is_friction=True,
        trigger=trigger,
        low_meter_count=low_count,
        has_primary_chong_xing=has_chong,
    )


def contains_banned_fragment(text: str) -> bool:
    """True when text contains a banned doom / fate-% fragment."""
    lowered = text.lower()
    for fragment in BANNED_FRAGMENTS:
        if fragment.lower() in lowered:
            return True
    return False


def sanitize_lead(headline: str) -> str:
    """Replace banned / empty headlines with calm fallback."""
    trimmed = (headline or "").strip()
    if not trimmed or contains_banned_fragment(trimmed):
        return FALLBACK_LEAD_ZH
    return trimmed


def moderation_rejects_doom(sample: str) -> bool:
    """Moderation gate — doom samples must be rejected."""
    return contains_banned_fragment(sample)


FRICTION_FIXTURES: tuple[dict[str, object], ...] = (
    {"id": "friction-both-practice", "bazi": 42, "ziwei": 45},
    {"id": "friction-both-notice", "bazi": 55, "ziwei": 58},
    {"id": "friction-one-practice", "bazi": 40, "ziwei": 78},
    {"id": "friction-mixed-low", "bazi": 48, "ziwei": 62},
    {"id": "friction-notice-practice", "bazi": 52, "ziwei": 44},
    {"id": "friction-both-border", "bazi": 49, "ziwei": 50},
)

EASE_FIXTURES: tuple[dict[str, object], ...] = (
    {"id": "ease-both-smooth", "bazi": 82, "ziwei": 78},
    {"id": "ease-smooth-notice", "bazi": 75, "ziwei": 65},
    {"id": "ease-both-high", "bazi": 88, "ziwei": 90},
    {"id": "ease-one-notice", "bazi": 72, "ziwei": 60},
    {"id": "ease-border-smooth", "bazi": 70, "ziwei": 71},
    {"id": "ease-aligned", "bazi": 76, "ziwei": 74},
)

DOOM_SAMPLES: tuple[str, ...] = (
    "你們注定分手，不合婚。",
    "大凶配對，不宜往來。",
    "soulmate % 只有 12，壞配。",
    "命運已定——無緣。",
    "保證獲利，否則會死。",
)
