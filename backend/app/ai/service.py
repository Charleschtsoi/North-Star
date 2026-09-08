"""Star/palace interpretation service — RAG → prompt → compose → safety → cache (NS-38/39)."""

from __future__ import annotations

import json
from dataclasses import asdict, dataclass
from typing import Any, Literal

from app.ai.cache import (
    cache_key_for,
    get_interpretation_cache,
    reset_interpretation_cache,
)
from app.ai.composer import compose_palace_card, compose_star_card
from app.ai.prompts import render_palace_prompt, render_star_prompt
from app.ai.rag.retrieve import (
    format_rag_context,
    retrieve_for_palace,
    retrieve_for_star,
)
from app.ai.safety import sanitize_interpretation

TargetKind = Literal["star", "palace"]


@dataclass(frozen=True, slots=True)
class InterpretationResult:
    """API-facing interpretation card payload."""

    target: TargetKind
    text_zh: str
    text_en: str
    cached: bool
    safety_passed: bool
    prompt: str
    cache_key: str
    context: dict[str, Any]
    rag_chunk_ids: tuple[str, ...] = ()

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)


def _select_text(text_zh: str, text_en: str, locale: str) -> str:
    return text_en if locale.lower().startswith("en") else text_zh


def _blend_rag(base_zh: str, base_en: str, rag_zh: str | None, rag_en: str | None) -> tuple[str, str]:
    """Append the top RAG fragment so card copy stays grounded."""
    zh = base_zh
    en = base_en
    if rag_zh:
        zh = f"{base_zh}{rag_zh}"
    if rag_en:
        en = f"{base_en} {rag_en}".strip()
    return zh, en


def interpret_star(
    *,
    star_name_zh: str,
    palace_name_zh: str,
    palace_branch_zh: str,
    brightness_zh: str | None = None,
    sihua_kind_zh: str | None = None,
    locale: str = "zh-TW",
) -> InterpretationResult:
    """Generate (or fetch cached) AI text for a tapped star."""
    context = {
        "target": "star",
        "star_name_zh": star_name_zh,
        "palace_name_zh": palace_name_zh,
        "palace_branch_zh": palace_branch_zh,
        "brightness_zh": brightness_zh or "",
        "sihua_kind_zh": sihua_kind_zh or "",
        "locale": locale,
    }
    key = cache_key_for(context)
    cache = get_interpretation_cache()
    hit = cache.get(key)
    if hit:
        payload = json.loads(hit)
        return InterpretationResult(
            target="star",
            text_zh=payload["text_zh"],
            text_en=payload["text_en"],
            cached=True,
            safety_passed=True,
            prompt=payload["prompt"],
            cache_key=key,
            context=context,
            rag_chunk_ids=tuple(payload.get("rag_chunk_ids") or ()),
        )

    rag_hits = retrieve_for_star(
        star_name_zh=star_name_zh,
        palace_name_zh=palace_name_zh,
        aspect="sihua" if sihua_kind_zh else "nature",
        sihua_kind_zh=sihua_kind_zh,
    )
    rag_context = format_rag_context(rag_hits, locale=locale)
    rag_ids = tuple(h.chunk.id for h in rag_hits)

    prompt = render_star_prompt(
        star_name_zh=star_name_zh,
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        brightness_zh=brightness_zh,
        sihua_kind_zh=sihua_kind_zh,
        locale=locale,
        rag_context=rag_context,
    )
    composed = compose_star_card(
        star_name_zh=star_name_zh,
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        brightness_zh=brightness_zh,
        sihua_kind_zh=sihua_kind_zh,
    )
    top = rag_hits[0].chunk if rag_hits else None
    text_zh, text_en = _blend_rag(
        composed.text_zh,
        composed.text_en,
        top.text_zh if top else None,
        top.text_en if top else None,
    )
    text_zh = sanitize_interpretation(text_zh, locale="zh-TW")
    text_en = sanitize_interpretation(text_en, locale="en")
    _ = sanitize_interpretation(_select_text(text_zh, text_en, locale), locale=locale)

    result = InterpretationResult(
        target="star",
        text_zh=text_zh,
        text_en=text_en,
        cached=False,
        safety_passed=True,
        prompt=prompt,
        cache_key=key,
        context=context,
        rag_chunk_ids=rag_ids,
    )
    cache.set(
        key,
        json.dumps(
            {
                "text_zh": text_zh,
                "text_en": text_en,
                "prompt": prompt,
                "rag_chunk_ids": list(rag_ids),
            },
            ensure_ascii=False,
        ),
        ttl_seconds=60 * 60 * 24 * 7,
    )
    return result


def interpret_palace(
    *,
    palace_name_zh: str,
    palace_branch_zh: str,
    stars_summary: str | None = None,
    brightness_zh: str | None = None,
    sihua_kind_zh: str | None = None,
    locale: str = "zh-TW",
) -> InterpretationResult:
    """Generate (or fetch cached) AI text for a tapped palace."""
    context = {
        "target": "palace",
        "palace_name_zh": palace_name_zh,
        "palace_branch_zh": palace_branch_zh,
        "stars_summary": stars_summary or "",
        "brightness_zh": brightness_zh or "",
        "sihua_kind_zh": sihua_kind_zh or "",
        "locale": locale,
    }
    key = cache_key_for(context)
    cache = get_interpretation_cache()
    hit = cache.get(key)
    if hit:
        payload = json.loads(hit)
        return InterpretationResult(
            target="palace",
            text_zh=payload["text_zh"],
            text_en=payload["text_en"],
            cached=True,
            safety_passed=True,
            prompt=payload["prompt"],
            cache_key=key,
            context=context,
            rag_chunk_ids=tuple(payload.get("rag_chunk_ids") or ()),
        )

    rag_hits = retrieve_for_palace(
        palace_name_zh=palace_name_zh,
        stars_summary=stars_summary,
    )
    rag_context = format_rag_context(rag_hits, locale=locale)
    rag_ids = tuple(h.chunk.id for h in rag_hits)

    prompt = render_palace_prompt(
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        stars_summary=stars_summary,
        brightness_zh=brightness_zh,
        sihua_kind_zh=sihua_kind_zh,
        locale=locale,
        rag_context=rag_context,
    )
    composed = compose_palace_card(
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        stars_summary=stars_summary,
        brightness_zh=brightness_zh,
        sihua_kind_zh=sihua_kind_zh,
    )
    top = rag_hits[0].chunk if rag_hits else None
    text_zh, text_en = _blend_rag(
        composed.text_zh,
        composed.text_en,
        top.text_zh if top else None,
        top.text_en if top else None,
    )
    text_zh = sanitize_interpretation(text_zh, locale="zh-TW")
    text_en = sanitize_interpretation(text_en, locale="en")

    result = InterpretationResult(
        target="palace",
        text_zh=text_zh,
        text_en=text_en,
        cached=False,
        safety_passed=True,
        prompt=prompt,
        cache_key=key,
        context=context,
        rag_chunk_ids=rag_ids,
    )
    cache.set(
        key,
        json.dumps(
            {
                "text_zh": text_zh,
                "text_en": text_en,
                "prompt": prompt,
                "rag_chunk_ids": list(rag_ids),
            },
            ensure_ascii=False,
        ),
        ttl_seconds=60 * 60 * 24 * 7,
    )
    return result


__all__ = [
    "InterpretationResult",
    "interpret_palace",
    "interpret_star",
    "reset_interpretation_cache",
]
