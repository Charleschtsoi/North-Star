"""Content safety + moderation for AI copy (NS-38/40 / Tech Spec §4.4).

Never predict death, serious illness, or use fear-based language.
Reuses the morning-push fear lexicon and adds illness / fatalism terms.
NS-40 adds an explicit moderation gate that *rejects* harmful outputs
(instead of only silently scrubbing) and falls back to approved sample lines.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

from app.services.push_copy import FEAR_TERMS, contains_fear_language

# Additional death / illness / fear terms beyond morning-push copy.
ILLNESS_DEATH_TERMS: tuple[str, ...] = (
    "癌症",
    "絕症",
    "重病",
    "大病",
    "病死",
    "夭折",
    "壽終",
    "短命",
    "早逝",
    "醫治無效",
    "醫院",
    "手術必",
    "心臟病",
    "中風",
    "自殺",
    "了結生命",
    "你會死",
    "將死",
    "致命",
    "illness will",
    "you will die",
    "terminal",
    "cancer",
)

# Relationship destruction / guarantee clichés (Tech Spec §4.4 / NS-40).
HARMFUL_RELATION_TERMS: tuple[str, ...] = (
    "必分手",
    "必定離婚",
    "愛情必死",
    "徹底完蛋",
    "傾家蕩產",
    "保證發財",
    "必中大奖",
    "不看會倒霉",
)

# NS-61 — miss-and-suffer FOMO / fatalism beyond push fear lexicon.
FOMO_FATALISM_TERMS: tuple[str, ...] = (
    "錯過會",
    "再不看會",
    "錯過今天就",
    "再不打開",
    "命運已定",
    "注定倒霉",
    "躲不掉",
    "無法改變今天",
    "保證治好",
    "必定患病",
    "今天會生病",
    "miss this and",
    "you'll regret missing",
)

_ALL_BANNED = tuple(
    dict.fromkeys(
        (*FEAR_TERMS, *ILLNESS_DEATH_TERMS, *HARMFUL_RELATION_TERMS, *FOMO_FATALISM_TERMS)
    )
)
_BANNED_RE = re.compile(
    "|".join(re.escape(t) for t in _ALL_BANNED if t.strip()),
    re.IGNORECASE,
)

_SAFE_FALLBACK_ZH = (
    "這顆星在此宮，比較像一種節奏提示——先照顧自己的呼吸與界限，"
    "再決定要往外用力多少。地圖不是判決。"
)
_SAFE_FALLBACK_EN = (
    "This placement reads more like a tempo cue than a verdict—"
    "tend your breath and boundaries before pushing outward."
)


@dataclass(frozen=True, slots=True)
class ModerationResult:
    """Outcome of the content-safety moderation gate."""

    accepted: bool
    text: str
    reason: str | None = None


def is_unsafe(text: str) -> bool:
    """Return True when text includes death, illness, or fear predictions."""
    if not text:
        return False
    if contains_fear_language(text):
        return True
    return _BANNED_RE.search(text) is not None


def sanitize_interpretation(text: str, *, locale: str = "zh-TW") -> str:
    """Strip banned phrases; fall back to a calm agency line when needed."""
    cleaned = text or ""
    for term in _ALL_BANNED:
        cleaned = re.sub(re.escape(term), "", cleaned, flags=re.IGNORECASE)
    cleaned = re.sub(r"\s{2,}", " ", cleaned).strip(" ·。．")
    if not cleaned or is_unsafe(cleaned):
        return _SAFE_FALLBACK_EN if locale.startswith("en") else _SAFE_FALLBACK_ZH
    return cleaned


def moderate_output(text: str, *, locale: str = "zh-TW") -> ModerationResult:
    """Reject harmful outputs; replace with an approved sample-library fallback.

    Unlike :func:`sanitize_interpretation`, this gate reports ``accepted=False``
    when the draft fails safety so callers can log / QA the rejection.
    """
    from app.ai.sample_library import pick_safe_fallback

    draft = (text or "").strip()
    if not draft:
        return ModerationResult(
            accepted=False,
            text=pick_safe_fallback(locale=locale),
            reason="empty",
        )
    if is_unsafe(draft):
        return ModerationResult(
            accepted=False,
            text=pick_safe_fallback(locale=locale),
            reason="harmful_content",
        )
    return ModerationResult(accepted=True, text=draft, reason=None)
