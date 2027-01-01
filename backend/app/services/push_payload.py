"""Push 「今日一句」 payload contract (NS-101 + NS-157 tone gate).

Lock-screen body must be the same calm lead line users see in 每日 (NS-99),
never a paywall tease, fear cliffhanger, or upsell disguised as guidance.
NS-157 adds interpersonal 「語氣守門」 after the marketing / fear lint.
Local (NS-75) and remote (NS-34) share this builder.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Any, Mapping

from app.services.push_copy import (
    FEAR_TERMS,
    _SAFE_FALLBACK,
    _transit_fragments,
    contains_fear_language,
    sanitize_push_text,
)

# Analytics / deep-link marker — push body sourced from 「今日一句」.
PAYLOAD_SOURCE = "jin_yi_ju"

# Lock-screen length budget (AC: ≤50-char faithful truncation).
MAX_BODY_CHARS = 50

# NS-101 marketing / upsell / streak-guilt bans (beyond NS-34/61 fear lexicon).
PAYLOAD_BAN_TERMS: tuple[str, ...] = (
    "paywall",
    "trial",
    "升級",
    "unlock",
    "open to see",
    "open to unlock",
    "打開才看得到",
    "打開才知道",
    "點開才知道",
    "訂閱才能",
    "解鎖完整",
    "免費試用",
    "連續打卡",
    "斷簽",
    "streak",
    "shame",
    "guilt",
    "錯過會",
    "再不打開",
    "保證獲利",
    "必賺",
    "大凶",
    "血光",
)

_PAYLOAD_BAN_RE = re.compile(
    "|".join(re.escape(t) for t in PAYLOAD_BAN_TERMS if t.strip()),
    re.IGNORECASE,
)


@dataclass(frozen=True, slots=True)
class PushPayload:
    """Normalized morning push chrome shared by APNs + local mirrors."""

    title: str
    body: str
    bazi_fragment: str
    ziwei_fragment: str
    payload_source: str = PAYLOAD_SOURCE
    deep_link: str = "northstar://tab/daily?from=push&payload_source=jin_yi_ju"


def contains_payload_banned(text: str) -> bool:
    """True when copy includes NS-101 marketing / fear / streak-guilt bans."""
    if not text:
        return False
    if contains_fear_language(text):
        return True
    return _PAYLOAD_BAN_RE.search(text) is not None


def truncate_faithfully(text: str, max_chars: int = MAX_BODY_CHARS) -> str:
    """Truncate on Unicode code-point boundaries without changing meaning mid-clause.

    Prefer ending on punctuation / space when the cut would otherwise leave a
    dangling fragment. Appends an ellipsis only when truncated.
    """
    cleaned = (text or "").strip()
    if not cleaned:
        return ""
    if len(cleaned) <= max_chars:
        return cleaned
    cut = cleaned[:max_chars]
    # Prefer a soft boundary near the end of the window.
    soft = max(cut.rfind(ch) for ch in ("。", "，", "、", " ", "·", "—", "–"))
    if soft >= max(8, max_chars // 2):
        cut = cut[: soft + (1 if cut[soft] in "。，、" else 0)].rstrip(" ·，、")
    else:
        cut = cut.rstrip(" ·，、")
    return f"{cut}…"


def build_title(*, app_name: str = "北辰", day_master: str | None = None) -> str:
    """Optional soft identity title — brand, optionally with 日主; never a second claim."""
    master = (day_master or "").strip()
    if master:
        return f"{app_name} · {master}"
    return f"{app_name} · 今天這一句"


def build_jin_yi_ju_payload(
    *,
    jin_yi_ju: str,
    transit_data: Mapping[str, Any] | None = None,
    app_name: str = "北辰",
    day_key: str | None = None,
) -> PushPayload:
    """Build morning push from the canonical 「今日一句」 string.

    ``jin_yi_ju`` is the same lead line NS-99 shows in-app (server: reading
    one-liner / daily insight). Dual-system context stays in fragments for
    analytics — the lock-screen body is never a bait composite.
    """
    bazi_fragment, ziwei_fragment = _transit_fragments(transit_data)
    day_master = ""
    if isinstance(transit_data, Mapping):
        day_master = str(transit_data.get("day_master") or "").strip()

    # NS-157 — tone gate after 「今日一句」 resolution (rewrite → dated fallback).
    from app.services.push_tone_lint import gate_push_tone

    raw = (jin_yi_ju or "").strip()
    gated = gate_push_tone(
        raw,
        transit_data=transit_data,
        day_key=day_key,
    )
    body = truncate_faithfully(sanitize_push_text(gated.body))
    # Absolute safety: if sanitize somehow re-introduces bans, use soft fallback.
    if not body or contains_payload_banned(body):
        body = truncate_faithfully(sanitize_push_text(_SAFE_FALLBACK))

    deep_link = "northstar://tab/daily?from=push&payload_source=jin_yi_ju"
    if day_key:
        deep_link = f"{deep_link}&day={day_key}"

    return PushPayload(
        title=build_title(app_name=app_name, day_master=day_master or None),
        body=body,
        bazi_fragment=bazi_fragment,
        ziwei_fragment=ziwei_fragment,
        payload_source=PAYLOAD_SOURCE,
        deep_link=deep_link,
    )


def lint_approved_line(text: str) -> list[str]:
    """Return list of ban hits for CI/QA sample-library gating."""
    hits: list[str] = []
    for term in (*FEAR_TERMS, *PAYLOAD_BAN_TERMS):
        if term and re.search(re.escape(term), text or "", flags=re.IGNORECASE):
            hits.append(term)
    # de-dupe preserving order
    seen: set[str] = set()
    out: list[str] = []
    for h in hits:
        key = h.lower()
        if key not in seen:
            seen.add(key)
            out.append(h)
    return out
