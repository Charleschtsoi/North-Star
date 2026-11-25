"""Finite Explore 「問問你的盤」 chart Q&A (NS-120).

Distinct from NS-44 open chat: max 3 turns per entry, daily caps
(free 1 / premium 5), ≤120 words, offline canned fallback, and a calm
close — never an infinite fortune chatbot.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Literal
from uuid import UUID

from app.ai.safety import moderate_output, sanitize_interpretation
from app.services.chart_qa_rate_limit import (
    FREE_CHART_QA_DAILY_LIMIT,
    PREMIUM_CHART_QA_DAILY_LIMIT,
    ChartQAQuota,
    get_chart_qa_rate_limiter,
)

SystemKind = Literal["bazi", "ziwei"]

MAX_TURNS_PER_ENTRY = 3
MAX_WORDS = 120

CLOSE_ZH = "先消化一下，明天再來"
CLOSE_EN = "Sit with this for now — come back tomorrow."
INSUFFICIENT_ZH = "目前資料不足，可以先看看相關的課"
INSUFFICIENT_EN = "Not enough chart data yet — try a related Explore lesson first."
PLACEHOLDER_ZH = "這對我來說代表什麼？"

# Soft topic buckets for NS-47 CMS gap telemetry (no PII).
_TOPIC_PATTERNS: tuple[tuple[str, tuple[str, ...]], ...] = (
    ("career", ("事業", "工作", "官祿", "career", "job", "work")),
    ("wealth", ("財", "錢", "wealth", "money", "財帛")),
    ("relationship", ("感情", "夫妻", "愛情", "love", "partner", "關係")),
    ("self", ("自己", "命宮", "性格", "日主", "self", "who am i")),
    ("timing", ("大運", "流年", "時機", "timing", "when")),
    ("star", ("星", "紫微", "天機", "武曲", "star", "palace", "宮")),
)


@dataclass(frozen=True, slots=True)
class ChartQAFacts:
    """Natal facts supplied by the client for grounding."""

    day_master: str | None = None
    pillars_summary: str | None = None
    shishen: str | None = None
    ming_gong_stars: str | None = None
    palace_focus: str | None = None
    star_focus: str | None = None
    dual_identity: str | None = None

    def as_dict(self) -> dict[str, str]:
        return {
            "day_master": (self.day_master or "").strip(),
            "pillars_summary": (self.pillars_summary or "").strip(),
            "shishen": (self.shishen or "").strip(),
            "ming_gong_stars": (self.ming_gong_stars or "").strip(),
            "palace_focus": (self.palace_focus or "").strip(),
            "star_focus": (self.star_focus or "").strip(),
            "dual_identity": (self.dual_identity or "").strip(),
        }

    def has_grounding(self) -> bool:
        d = self.as_dict()
        return any(
            d[k]
            for k in (
                "day_master",
                "ming_gong_stars",
                "palace_focus",
                "star_focus",
                "pillars_summary",
                "dual_identity",
            )
        )


@dataclass(frozen=True, slots=True)
class ChartQACitation:
    """One chart fact referenced in the answer."""

    system: Literal["bazi", "ziwei", "dual"]
    label: str
    value: str

    def to_dict(self) -> dict[str, str]:
        return {"system": self.system, "label": self.label, "value": self.value}


@dataclass(frozen=True, slots=True)
class ChartQAResult:
    """API-facing finite chart Q&A payload."""

    answer_zh: str
    answer_en: str
    citations: tuple[ChartQACitation, ...]
    systems_cited: tuple[SystemKind, ...]
    grounded: bool
    safety_passed: bool
    offline: bool
    session_done: bool
    turns_remaining: int
    close_message_zh: str | None
    close_message_en: str | None
    explore_lesson_hint: str | None
    topic: str
    word_count: int
    quota: ChartQAQuota
    entry_id: str
    turn_index: int

    def primary(self, locale: str) -> str:
        return self.answer_en if locale.lower().startswith("en") else self.answer_zh


class ChartQARateLimitExceeded(Exception):
    """Raised when the daily finite Q&A quota is exhausted."""

    def __init__(self, quota: ChartQAQuota) -> None:
        self.quota = quota
        super().__init__("chart_qa_daily_limit")


class ChartQATurnExceeded(Exception):
    """Raised when turn_index exceeds the per-entry cap."""

    def __init__(self, turn_index: int) -> None:
        self.turn_index = turn_index
        super().__init__("chart_qa_turn_limit")


def classify_topic(question: str, context_key: str | None = None) -> str:
    """Bucket question text for CMS gap telemetry (no user content stored)."""
    blob = f"{question} {context_key or ''}".lower()
    for topic, needles in _TOPIC_PATTERNS:
        if any(n.lower() in blob for n in needles):
            return topic
    return "general"


def word_count(text: str) -> int:
    """Count words for mixed 繁中 / English answers (CJK chars ≈ words)."""
    cleaned = (text or "").strip()
    if not cleaned:
        return 0
    # Latin words
    latin = re.findall(r"[A-Za-z0-9']+", cleaned)
    # CJK characters (each counts as one word for the ≤120 budget)
    cjk = re.findall(r"[\u4e00-\u9fff]", cleaned)
    return len(latin) + len(cjk)


def truncate_to_max_words(text: str, *, limit: int = MAX_WORDS) -> str:
    """Hard-cap answer length without mid-sentence fear language."""
    if word_count(text) <= limit:
        return text.strip()
    # Prefer sentence boundary before hard cut.
    parts = re.split(r"(?<=[。！？.!?])", text)
    out: list[str] = []
    for part in parts:
        candidate = "".join(out) + part
        if word_count(candidate) > limit:
            break
        out.append(part)
    joined = "".join(out).strip()
    if joined:
        return joined
    # Fallback: take first N CJK/latin tokens
    tokens = re.findall(r"[A-Za-z0-9']+|[\u4e00-\u9fff]", text)
    return "".join(tokens[:limit])


def _build_citations(facts: ChartQAFacts) -> list[ChartQACitation]:
    d = facts.as_dict()
    out: list[ChartQACitation] = []
    if d["day_master"]:
        out.append(ChartQACitation(system="bazi", label="日主", value=d["day_master"]))
    if d["pillars_summary"]:
        out.append(
            ChartQACitation(system="bazi", label="八字四柱", value=d["pillars_summary"])
        )
    if d["shishen"]:
        out.append(ChartQACitation(system="bazi", label="十神", value=d["shishen"]))
    if d["ming_gong_stars"]:
        out.append(
            ChartQACitation(
                system="ziwei", label="命宮主星", value=d["ming_gong_stars"]
            )
        )
    if d["palace_focus"]:
        out.append(
            ChartQACitation(system="ziwei", label="宮位", value=d["palace_focus"])
        )
    if d["star_focus"]:
        out.append(
            ChartQACitation(system="ziwei", label="星曜", value=d["star_focus"])
        )
    if d["dual_identity"]:
        out.append(
            ChartQACitation(system="dual", label="雙盤身份", value=d["dual_identity"])
        )
    return out


def _systems_from_citations(
    citations: list[ChartQACitation],
) -> tuple[SystemKind, ...]:
    systems: list[SystemKind] = []
    for c in citations:
        if c.system == "bazi" and "bazi" not in systems:
            systems.append("bazi")
        elif c.system == "ziwei" and "ziwei" not in systems:
            systems.append("ziwei")
        elif c.system == "dual":
            if "bazi" not in systems:
                systems.append("bazi")
            if "ziwei" not in systems:
                systems.append("ziwei")
    return tuple(systems)


def compose_chart_qa_answer(
    *,
    question: str,
    facts: ChartQAFacts,
    citations: list[ChartQACitation],
    offline: bool = False,
) -> tuple[str, str]:
    """Deterministic bilingual answer citing natal placements only."""
    d = facts.as_dict()
    identity = d["dual_identity"] or " · ".join(
        p for p in (d["day_master"], d["ming_gong_stars"]) if p
    )

    if not facts.has_grounding():
        return INSUFFICIENT_ZH, INSUFFICIENT_EN

    zh_parts: list[str] = []
    en_parts: list[str] = []

    if identity:
        zh_parts.append(f"從你盤上的「{identity}」看——")
        en_parts.append(f"From your chart 「{identity}」—")

    for cite in citations[:4]:
        if cite.system == "bazi":
            zh_parts.append(f"八字座標是{cite.label}「{cite.value}」。")
            en_parts.append(f"BaZi anchor: {cite.label} 「{cite.value}」.")
        elif cite.system == "ziwei":
            zh_parts.append(f"紫微標出{cite.label}「{cite.value}」。")
            en_parts.append(f"Zi Wei marks {cite.label} 「{cite.value}」.")
        else:
            zh_parts.append(f"雙盤身份「{cite.value}」是這次回答的錨點。")
            en_parts.append(f"Dual identity 「{cite.value}」 anchors this reply.")

    q_snip = (question or "").strip()
    if len(q_snip) > 36:
        q_snip = q_snip[:36] + "…"
    zh_parts.append(
        f"針對「{q_snip}」：把傾向與節奏說清楚就好，地圖不是判決，也不是保證。"
    )
    en_parts.append(
        f"On 「{q_snip}」: name the tendency and tempo — a map, not a verdict or guarantee."
    )

    if offline:
        zh_parts.append("（離線教育回應：僅依你已有的盤面事實整理。）")
        en_parts.append("(Offline educational reply: only your available chart facts.)")

    return "".join(zh_parts), " ".join(en_parts)


def answer_chart_question(
    *,
    user_id: UUID | None,
    question: str,
    facts: ChartQAFacts,
    is_premium: bool,
    entry_id: str,
    turn_index: int,
    locale: str = "zh-TW",
    context_key: str | None = None,
    prefer_offline: bool = False,
    consume_quota: bool = True,
) -> ChartQAResult:
    """Answer one finite chart Q&A turn with quota, turn cap, and safety."""
    if turn_index < 1 or turn_index > MAX_TURNS_PER_ENTRY:
        raise ChartQATurnExceeded(turn_index)

    quota: ChartQAQuota
    if user_id is not None and consume_quota:
        limiter = get_chart_qa_rate_limiter()
        allowed, quota_before = limiter.allow(user_id, is_premium=is_premium)
        if not allowed:
            raise ChartQARateLimitExceeded(quota_before)
        quota = limiter.consume(user_id, is_premium=is_premium)
    else:
        limit = (
            PREMIUM_CHART_QA_DAILY_LIMIT if is_premium else FREE_CHART_QA_DAILY_LIMIT
        )
        quota = ChartQAQuota(
            is_premium=is_premium,
            limit=limit,
            used=0,
            remaining=limit,
            resets_on="local",
        )

    citations = _build_citations(facts)
    systems = _systems_from_citations(citations)
    grounded = facts.has_grounding() and len(citations) > 0
    offline = prefer_offline or not grounded

    draft_zh, draft_en = compose_chart_qa_answer(
        question=question,
        facts=facts,
        citations=citations,
        offline=offline or prefer_offline,
    )
    draft_zh = truncate_to_max_words(draft_zh)
    draft_en = truncate_to_max_words(draft_en)

    mod_zh = moderate_output(draft_zh, locale="zh-TW")
    mod_en = moderate_output(draft_en, locale="en")
    text_zh = sanitize_interpretation(mod_zh.text, locale="zh-TW")
    text_en = sanitize_interpretation(mod_en.text, locale="en")
    text_zh = truncate_to_max_words(text_zh)
    text_en = truncate_to_max_words(text_en)

    safety_passed = mod_zh.accepted and mod_en.accepted and grounded
    if not mod_zh.accepted or not mod_en.accepted:
        safety_passed = False

    session_done = turn_index >= MAX_TURNS_PER_ENTRY
    turns_remaining = max(0, MAX_TURNS_PER_ENTRY - turn_index)
    close_zh = CLOSE_ZH if session_done else None
    close_en = CLOSE_EN if session_done else None
    explore_hint = None if grounded else "explore_path"

    return ChartQAResult(
        answer_zh=text_zh,
        answer_en=text_en,
        citations=tuple(citations),
        systems_cited=systems,
        grounded=grounded,
        safety_passed=safety_passed if grounded else False,
        offline=bool(prefer_offline or not grounded),
        session_done=session_done,
        turns_remaining=turns_remaining,
        close_message_zh=close_zh,
        close_message_en=close_en,
        explore_lesson_hint=explore_hint,
        topic=classify_topic(question, context_key),
        word_count=word_count(text_zh if not locale.lower().startswith("en") else text_en),
        quota=quota,
        entry_id=entry_id,
        turn_index=turn_index,
    )


def offline_fallback_answer(
    *,
    question: str,
    facts: ChartQAFacts,
    entry_id: str,
    turn_index: int,
    locale: str = "zh-TW",
    context_key: str | None = None,
    is_premium: bool = False,
) -> ChartQAResult:
    """Client/server canned educational path when AI/network is unavailable."""
    return answer_chart_question(
        user_id=None,
        question=question,
        facts=facts,
        is_premium=is_premium,
        entry_id=entry_id,
        turn_index=turn_index,
        locale=locale,
        context_key=context_key,
        prefer_offline=True,
        consume_quota=False,
    )


__all__ = [
    "CLOSE_EN",
    "CLOSE_ZH",
    "FREE_CHART_QA_DAILY_LIMIT",
    "INSUFFICIENT_EN",
    "INSUFFICIENT_ZH",
    "MAX_TURNS_PER_ENTRY",
    "MAX_WORDS",
    "PLACEHOLDER_ZH",
    "PREMIUM_CHART_QA_DAILY_LIMIT",
    "ChartQACitation",
    "ChartQAFacts",
    "ChartQARateLimitExceeded",
    "ChartQAResult",
    "ChartQATurnExceeded",
    "answer_chart_question",
    "classify_topic",
    "compose_chart_qa_answer",
    "offline_fallback_answer",
    "truncate_to_max_words",
    "word_count",
]
