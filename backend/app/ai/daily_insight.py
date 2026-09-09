"""Dual-system daily insight generation (NS-40).

Pipeline: extract transit context → Jinja2 prompt (tone + safety) →
deterministic polish → moderation gate → zh-TW primary / EN stub.
"""

from __future__ import annotations

from dataclasses import asdict, dataclass
from typing import Any, Mapping

from app.ai.composer import compose_daily_insight
from app.ai.prompts import render_daily_prompt
from app.ai.rag.retrieve import format_rag_context, retrieve_for_daily
from app.ai.safety import ModerationResult, moderate_output

# English secondary generation is intentionally stubbed for MVP (AC).
EN_GENERATION_STUBBED = True
EN_STUB_NOTE = (
    "English secondary generation path is stubbed (NS-40); "
    "returning deterministic bilingual draft only."
)


@dataclass(frozen=True, slots=True)
class DualTransitContext:
    """Normalized 八字流日 + 紫微流日 fields for prompt injection."""

    one_liner: str
    transit_date: str
    day_master: str
    day_ganzhi: str
    ten_god: str
    ten_god_group: str
    liuri_palace: str
    focus_stars: str
    scores_summary: str
    yi_summary: str
    ji_summary: str

    def as_prompt_kwargs(self) -> dict[str, str]:
        return {
            "one_liner": self.one_liner,
            "transit_date": self.transit_date,
            "day_master": self.day_master,
            "day_ganzhi": self.day_ganzhi,
            "ten_god": self.ten_god,
            "ten_god_group": self.ten_god_group,
            "liuri_palace": self.liuri_palace,
            "focus_stars": self.focus_stars,
            "scores_summary": self.scores_summary,
            "yi_summary": self.yi_summary,
            "ji_summary": self.ji_summary,
            # NS-39 aliases
            "ziwei_star": self.focus_stars,
            "ziwei_palace": self.liuri_palace,
            "shishen": self.ten_god,
        }


@dataclass(frozen=True, slots=True)
class DailyInsightResult:
    """Generated dual-system daily insight payload."""

    text_zh: str
    text_en: str
    text: str
    prompt: str
    moderation: ModerationResult
    en_stubbed: bool
    context: dict[str, Any]
    rag_chunk_ids: tuple[str, ...] = ()

    def to_dict(self) -> dict[str, Any]:
        payload = asdict(self)
        payload["moderation"] = {
            "accepted": self.moderation.accepted,
            "text": self.moderation.text,
            "reason": self.moderation.reason,
        }
        return payload


def _star_names(stars: object) -> str:
    if not isinstance(stars, list):
        return ""
    names: list[str] = []
    for star in stars:
        if isinstance(star, Mapping):
            name = star.get("name_zh") or star.get("name") or star.get("id")
            if name:
                names.append(str(name))
        elif isinstance(star, str) and star.strip():
            names.append(star.strip())
    return "、".join(names[:4])


def _scores_summary(categories: object) -> str:
    if not isinstance(categories, list):
        return ""
    parts: list[str] = []
    for cat in categories:
        if not isinstance(cat, Mapping):
            continue
        name = cat.get("name_zh") or cat.get("id") or ""
        score = cat.get("score")
        if name and score is not None:
            parts.append(f"{name}:{score}")
    return " · ".join(parts)


def _join_list(values: object, *, limit: int = 3) -> str:
    if not isinstance(values, list):
        return ""
    items = [str(v).strip() for v in values if str(v).strip()]
    return "、".join(items[:limit])


def extract_dual_transit_context(
    transit_data: Mapping[str, Any] | None,
    *,
    one_liner: str | None = None,
) -> DualTransitContext:
    """Normalize NS-32 serialize shape and legacy NS-39 test shapes."""
    data = dict(transit_data or {})

    bazi = data.get("bazi_transit") if isinstance(data.get("bazi_transit"), Mapping) else {}
    ziwei = data.get("ziwei_transit") if isinstance(data.get("ziwei_transit"), Mapping) else {}
    # Legacy / RAG test shapes
    bazi_legacy = data.get("bazi") if isinstance(data.get("bazi"), Mapping) else {}
    ziwei_legacy = data.get("ziwei") if isinstance(data.get("ziwei"), Mapping) else {}

    day_gz = data.get("day_ganzhi")
    day_ganzhi = ""
    if isinstance(day_gz, Mapping):
        day_ganzhi = str(day_gz.get("label") or day_gz.get("gz") or "").strip()
    elif isinstance(day_gz, str):
        day_ganzhi = day_gz.strip()

    ten_god = str(
        bazi.get("ten_god")
        or bazi_legacy.get("ten_god")
        or bazi_legacy.get("shishen")
        or bazi_legacy.get("day_master_shishen")
        or ""
    ).strip()
    ten_god_group = str(bazi.get("ten_god_group") or bazi_legacy.get("ten_god_group") or "").strip()

    liuri_palace = str(
        ziwei.get("liuri_palace")
        or ziwei_legacy.get("liuri_palace")
        or ziwei_legacy.get("focus_palace")
        or ziwei_legacy.get("palace")
        or ziwei_legacy.get("ming_palace")
        or ""
    ).strip()

    focus_stars = _star_names(ziwei.get("liuri_palace_stars"))
    if not focus_stars:
        focus_stars = str(
            ziwei_legacy.get("focus_star")
            or ziwei_legacy.get("star")
            or ziwei_legacy.get("major_star")
            or ""
        ).strip()

    seed = (one_liner or str(data.get("one_liner") or "")).strip()

    return DualTransitContext(
        one_liner=seed,
        transit_date=str(data.get("transit_date") or "").strip(),
        day_master=str(data.get("day_master") or "").strip(),
        day_ganzhi=day_ganzhi,
        ten_god=ten_god,
        ten_god_group=ten_god_group,
        liuri_palace=liuri_palace,
        focus_stars=focus_stars,
        scores_summary=_scores_summary(data.get("categories")),
        yi_summary=_join_list(data.get("yi")),
        ji_summary=_join_list(data.get("ji")),
    )


def generate_daily_insight(
    *,
    one_liner: str,
    transit_data: Mapping[str, Any] | None,
    locale: str = "zh-TW",
    include_rag: bool = True,
) -> DailyInsightResult:
    """Generate a moderated dual-system daily insight.

    zh-TW is the primary path. English requests use the deterministic bilingual
    draft with ``en_stubbed=True`` (full EN LLM path not enabled yet).
    """
    ctx = extract_dual_transit_context(transit_data, one_liner=one_liner)
    rag_ids: tuple[str, ...] = ()
    rag_context = ""
    rag_zh: str | None = None
    rag_en: str | None = None

    if include_rag:
        hits = retrieve_for_daily(
            ziwei_star=ctx.focus_stars or "太陽",
            ziwei_palace=ctx.liuri_palace or "遷移",
            shishen=ctx.ten_god or "正官",
        )
        rag_context = format_rag_context(hits, locale=locale)
        rag_ids = tuple(h.chunk.id for h in hits)
        if hits:
            top = hits[0].chunk
            rag_zh = top.text_zh
            rag_en = top.text_en or None

    prompt = render_daily_prompt(
        locale=locale,
        rag_context=rag_context,
        **ctx.as_prompt_kwargs(),
    )

    composed = compose_daily_insight(
        one_liner=ctx.one_liner,
        day_master=ctx.day_master or None,
        day_ganzhi=ctx.day_ganzhi or None,
        ten_god=ctx.ten_god or None,
        liuri_palace=ctx.liuri_palace or None,
        focus_stars=ctx.focus_stars or None,
        rag_fragment_zh=rag_zh,
        rag_fragment_en=rag_en,
    )

    primary_draft = composed.text_en if locale.lower().startswith("en") else composed.text_zh
    moderation = moderate_output(primary_draft, locale=locale)
    text_zh = composed.text_zh
    text_en = composed.text_en
    if not moderation.accepted:
        if locale.lower().startswith("en"):
            text_en = moderation.text
        else:
            text_zh = moderation.text

    primary = text_en if locale.lower().startswith("en") else text_zh
    # Full EN LLM path is stubbed; we still return a deterministic bilingual draft.
    en_stubbed = bool(EN_GENERATION_STUBBED)

    return DailyInsightResult(
        text_zh=text_zh,
        text_en=text_en,
        text=primary,
        prompt=prompt,
        moderation=moderation,
        en_stubbed=en_stubbed,
        context=ctx.as_prompt_kwargs(),
        rag_chunk_ids=rag_ids,
    )


__all__ = [
    "DailyInsightResult",
    "DualTransitContext",
    "EN_GENERATION_STUBBED",
    "EN_STUB_NOTE",
    "extract_dual_transit_context",
    "generate_daily_insight",
]
