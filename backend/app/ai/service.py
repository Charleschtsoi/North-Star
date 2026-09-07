"""Star/palace interpretation service — prompt → compose → safety → cache (NS-38)."""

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

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)


def _select_text(text_zh: str, text_en: str, locale: str) -> str:
    return text_en if locale.lower().startswith("en") else text_zh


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
        )

    prompt = render_star_prompt(
        star_name_zh=star_name_zh,
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        brightness_zh=brightness_zh,
        sihua_kind_zh=sihua_kind_zh,
        locale=locale,
    )
    composed = compose_star_card(
        star_name_zh=star_name_zh,
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        brightness_zh=brightness_zh,
        sihua_kind_zh=sihua_kind_zh,
    )
    text_zh = sanitize_interpretation(composed.text_zh, locale="zh-TW")
    text_en = sanitize_interpretation(composed.text_en, locale="en")
    # Ensure selected locale output also passes safety.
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
    )
    cache.set(
        key,
        json.dumps(
            {"text_zh": text_zh, "text_en": text_en, "prompt": prompt},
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
        )

    prompt = render_palace_prompt(
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        stars_summary=stars_summary,
        brightness_zh=brightness_zh,
        sihua_kind_zh=sihua_kind_zh,
        locale=locale,
    )
    composed = compose_palace_card(
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        stars_summary=stars_summary,
        brightness_zh=brightness_zh,
        sihua_kind_zh=sihua_kind_zh,
    )
    text_zh = sanitize_interpretation(composed.text_zh, locale="zh-TW")
    text_en = sanitize_interpretation(composed.text_en, locale="en")

    result = InterpretationResult(
        target="palace",
        text_zh=text_zh,
        text_en=text_en,
        cached=False,
        safety_passed=True,
        prompt=prompt,
        cache_key=key,
        context=context,
    )
    cache.set(
        key,
        json.dumps(
            {"text_zh": text_zh, "text_en": text_en, "prompt": prompt},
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
