"""Conversational dual-chart Q&A for Explore (NS-44).

Pipeline: rate-limit → RAG retrieve → Jinja prompt → compose → safety → respond.
Answers must cite 八字 and/or 紫微 natal facts from the request payload.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Literal
from uuid import UUID

from app.ai.prompts import render_qa_prompt
from app.ai.rag.retrieve import format_rag_context, retrieve_for_qa
from app.ai.safety import moderate_output, sanitize_interpretation
from app.services.qa_rate_limit import (
    FREE_QA_DAILY_LIMIT,
    QAQuota,
    get_qa_rate_limiter,
)

SystemKind = Literal["bazi", "ziwei"]


@dataclass(frozen=True, slots=True)
class ChartFacts:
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


@dataclass(frozen=True, slots=True)
class Citation:
    """One chart fact referenced in the answer."""

    system: Literal["bazi", "ziwei", "dual"]
    label: str
    value: str

    def to_dict(self) -> dict[str, str]:
        return {"system": self.system, "label": self.label, "value": self.value}


@dataclass(frozen=True, slots=True)
class QAResult:
    """API-facing conversational answer payload."""

    answer_zh: str
    answer_en: str
    citations: tuple[Citation, ...]
    systems_cited: tuple[SystemKind, ...]
    rag_chunk_ids: tuple[str, ...]
    safety_passed: bool
    grounded: bool
    prompt: str
    quota: QAQuota
    conversation_id: str | None = None

    def primary(self, locale: str) -> str:
        return self.answer_en if locale.lower().startswith("en") else self.answer_zh


class QARateLimitExceeded(Exception):
    """Raised when a free-tier user exhausts the daily Q&A quota."""

    def __init__(self, quota: QAQuota) -> None:
        self.quota = quota
        super().__init__("free_qa_limit")


def _build_citations(facts: ChartFacts) -> list[Citation]:
    """Extract citeable chart facts present in the request."""
    d = facts.as_dict()
    out: list[Citation] = []
    if d["day_master"]:
        out.append(Citation(system="bazi", label="日主", value=d["day_master"]))
    if d["pillars_summary"]:
        out.append(
            Citation(system="bazi", label="八字四柱", value=d["pillars_summary"])
        )
    if d["shishen"]:
        out.append(Citation(system="bazi", label="十神", value=d["shishen"]))
    if d["ming_gong_stars"]:
        out.append(
            Citation(system="ziwei", label="命宮主星", value=d["ming_gong_stars"])
        )
    if d["palace_focus"]:
        out.append(Citation(system="ziwei", label="宮位", value=d["palace_focus"]))
    if d["star_focus"]:
        out.append(Citation(system="ziwei", label="星曜", value=d["star_focus"]))
    if d["dual_identity"]:
        out.append(
            Citation(system="dual", label="雙盤身份", value=d["dual_identity"])
        )
    return out


def _systems_from_citations(citations: list[Citation]) -> tuple[SystemKind, ...]:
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


def compose_qa_answer(
    *,
    question: str,
    facts: ChartFacts,
    citations: list[Citation],
    rag_zh: str | None = None,
) -> tuple[str, str]:
    """Deterministic bilingual answer that cites chart facts (LLM-ready path)."""
    d = facts.as_dict()
    identity = d["dual_identity"] or " · ".join(
        p for p in (d["day_master"], d["ming_gong_stars"]) if p
    )
    bazi_bits = [c.value for c in citations if c.system == "bazi"]
    ziwei_bits = [c.value for c in citations if c.system == "ziwei"]

    zh_parts: list[str] = []
    en_parts: list[str] = []

    if identity:
        zh_parts.append(f"從你的雙盤身份「{identity}」看——")
        en_parts.append(f"From your dual identity 「{identity}」—")
    elif bazi_bits or ziwei_bits:
        zh_parts.append("從你的命盤事實看——")
        en_parts.append("From your chart facts—")

    if bazi_bits:
        joined = "、".join(bazi_bits[:3])
        zh_parts.append(f"八字裡，{joined} 是這次回答的座標。")
        en_parts.append(f"In 八字, {joined} anchors this reply.")
    if ziwei_bits:
        joined = "、".join(ziwei_bits[:3])
        zh_parts.append(f"紫微裡，{joined} 標出你問的那一塊地圖。")
        en_parts.append(f"In 紫微, {joined} marks the map region you asked about.")

    if not bazi_bits and not ziwei_bits and not identity:
        zh_parts.append("先補上日主或命宮主星，我才能把答案釘在你的盤上。")
        en_parts.append(
            "Add a Day Master or Life-palace star so the answer can sit on your chart."
        )
    else:
        q_snip = (question or "").strip()
        if len(q_snip) > 40:
            q_snip = q_snip[:40] + "…"
        zh_parts.append(
            f"針對「{q_snip}」：把傾向與節奏說清楚就好，地圖不是判決。"
        )
        en_parts.append(
            f"On 「{q_snip}」: name the tendency and tempo — a map, not a verdict."
        )

    if rag_zh:
        zh_parts.append(rag_zh.strip())

    text_zh = "".join(zh_parts)
    text_en = " ".join(en_parts)
    return text_zh, text_en


def answer_question(
    *,
    user_id: UUID,
    question: str,
    facts: ChartFacts,
    is_premium: bool,
    locale: str = "zh-TW",
    conversation_id: str | None = None,
) -> QAResult:
    """Answer one Explore chat turn with rate limits, RAG, and safety."""
    limiter = get_qa_rate_limiter()
    allowed, quota_before = limiter.allow(user_id, is_premium=is_premium)
    if not allowed:
        raise QARateLimitExceeded(quota_before)

    citations = _build_citations(facts)
    systems = _systems_from_citations(citations)
    grounded = len(citations) > 0

    rag_hits = retrieve_for_qa(
        question=question,
        day_master=facts.day_master,
        shishen=facts.shishen,
        ming_gong_stars=facts.ming_gong_stars,
        palace_focus=facts.palace_focus,
        star_focus=facts.star_focus,
    )
    rag_context = format_rag_context(rag_hits, locale=locale)
    rag_ids = tuple(h.chunk.id for h in rag_hits)

    prompt = render_qa_prompt(
        question=question,
        day_master=facts.day_master,
        pillars_summary=facts.pillars_summary,
        shishen=facts.shishen,
        ming_gong_stars=facts.ming_gong_stars,
        palace_focus=facts.palace_focus,
        star_focus=facts.star_focus,
        dual_identity=facts.dual_identity,
        locale=locale,
        rag_context=rag_context,
    )

    top_zh = rag_hits[0].chunk.text_zh if rag_hits else None
    draft_zh, draft_en = compose_qa_answer(
        question=question,
        facts=facts,
        citations=citations,
        rag_zh=top_zh,
    )

    mod_zh = moderate_output(draft_zh, locale="zh-TW")
    mod_en = moderate_output(draft_en, locale="en")
    text_zh = sanitize_interpretation(mod_zh.text, locale="zh-TW")
    text_en = sanitize_interpretation(mod_en.text, locale="en")
    safety_passed = mod_zh.accepted and mod_en.accepted and grounded

    # If moderation rejected, still return safe fallback but flag safety_passed.
    if not mod_zh.accepted or not mod_en.accepted:
        safety_passed = False

    quota_after = limiter.consume(user_id, is_premium=is_premium)

    return QAResult(
        answer_zh=text_zh,
        answer_en=text_en,
        citations=tuple(citations),
        systems_cited=systems,
        rag_chunk_ids=rag_ids,
        safety_passed=safety_passed if grounded else False,
        grounded=grounded,
        prompt=prompt,
        quota=quota_after,
        conversation_id=conversation_id,
    )


__all__ = [
    "ChartFacts",
    "Citation",
    "FREE_QA_DAILY_LIMIT",
    "QARateLimitExceeded",
    "QAResult",
    "answer_question",
    "compose_qa_answer",
]
