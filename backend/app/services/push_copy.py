"""Morning push copy — merge 八字 + 紫微, Co-Star tone, no fear language (NS-34)."""

from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Any, Mapping

# Fear / fatalism / FOMO / medical lexicon — Traditional Chinese + common variants.
# NS-61 extends NS-34 with agency-guardrail bans (miss-and-suffer FOMO, fatalism).
FEAR_TERMS: tuple[str, ...] = (
    "大凶",
    "血光",
    "死亡",
    "會死",
    "必死",
    "災難",
    "横禍",
    "橫禍",
    "破財嚴重",
    "家破人亡",
    "慎防小人害你",
    "小心被騙到傾家蕩產",
    "今天別出門否則",
    "詛咒",
    "厄運纏身",
    "必死無疑",
    "血光之災",
    "車禍",
    "病危",
    "克死",
    "doomed",
    "you will die",
    # NS-61 — fatalism
    "命運已定",
    "注定倒霉",
    "躲不掉",
    "無法改變今天",
    # NS-61 — miss-and-suffer FOMO
    "錯過會",
    "再不看會",
    "不看會倒霉",
    "錯過今天就",
    "再不打開",
    "miss this and",
    "you'll regret missing",
    # NS-61 — medical claims in push copy
    "保證治好",
    "必定患病",
    "今天會生病",
)

_FEAR_RE = re.compile("|".join(re.escape(t) for t in FEAR_TERMS if t.strip()), re.IGNORECASE)

# Soft agency fallback when a line fails the fear filter.
_SAFE_FALLBACK = "今天先把力氣留給自己。八字與紫微都在提醒：慢一點，也仍然在路上。"


@dataclass(frozen=True, slots=True)
class MorningPushCopy:
    """APNs payload strings for the daily morning habit push.

    NS-101: ``body`` is the canonical 「今日一句」 (same lead as NS-99), not a
    bait composite. Dual-system fragments remain for metadata / analytics.
    """

    title: str
    body: str
    bazi_fragment: str
    ziwei_fragment: str
    payload_source: str = "jin_yi_ju"
    deep_link: str = "northstar://tab/daily?from=push&payload_source=jin_yi_ju"


def contains_fear_language(text: str) -> bool:
    """Return True when copy includes banned fear / fatalism phrasing."""
    if not text:
        return False
    return _FEAR_RE.search(text) is not None


def sanitize_push_text(text: str) -> str:
    """Strip fear terms; fall back to a calm agency line when empty."""
    cleaned = text
    for term in FEAR_TERMS:
        cleaned = re.sub(re.escape(term), "", cleaned, flags=re.IGNORECASE)
    # Keep sentence-final 「。」 so 「今日一句」 meaning stays intact (NS-101).
    cleaned = re.sub(r"\s{2,}", " ", cleaned).strip(" ·")
    cleaned = cleaned.strip("．")  # western lookalike only
    if not cleaned or contains_fear_language(cleaned):
        return _SAFE_FALLBACK
    return cleaned


def _transit_fragments(transit_data: Mapping[str, Any] | None) -> tuple[str, str]:
    """Extract 八字 + 紫微 short fragments from NS-32/33 transit payload."""
    data = dict(transit_data or {})
    day_master = str(data.get("day_master") or "").strip()
    day_gz = data.get("day_ganzhi") or {}
    day_label = ""
    if isinstance(day_gz, Mapping):
        day_label = str(day_gz.get("label") or day_gz.get("gz") or "").strip()

    bazi = data.get("bazi_transit") or {}
    ten_god = ""
    if isinstance(bazi, Mapping):
        ten_god = str(bazi.get("ten_god") or "").strip()

    ziwei = data.get("ziwei_transit") or {}
    palace = ""
    if isinstance(ziwei, Mapping):
        palace = str(ziwei.get("liuri_palace") or "").strip()

    bazi_parts = [p for p in (day_master, f"流日{day_label}" if day_label else "", ten_god) if p]
    bazi_fragment = "·".join(bazi_parts) if bazi_parts else "八字流日"
    ziwei_fragment = f"紫微入{palace}" if palace else "紫微流日"
    return bazi_fragment, ziwei_fragment


def build_morning_push_copy(
    *,
    transit_data: Mapping[str, Any] | None,
    reading_text: str | None,
    app_name: str = "北辰",
    day_key: str | None = None,
) -> MorningPushCopy:
    """Build morning push from the canonical 「今日一句」 (NS-101).

    ``reading_text`` is the server-side lead line (same role as NS-99
    ``guidance.headline``). Dual-system cues live in fragments — the lock-screen
    body is never an upsell / FOMO teaser composite.
    """
    # Local import avoids circular import at module load (push_payload → push_copy).
    from app.services.push_payload import build_jin_yi_ju_payload

    payload = build_jin_yi_ju_payload(
        jin_yi_ju=(reading_text or "").strip(),
        transit_data=transit_data,
        app_name=app_name,
        day_key=day_key,
    )
    return MorningPushCopy(
        title=payload.title,
        body=payload.body,
        bazi_fragment=payload.bazi_fragment,
        ziwei_fragment=payload.ziwei_fragment,
        payload_source=payload.payload_source,
        deep_link=payload.deep_link,
    )
