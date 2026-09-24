"""Jinja2 prompt builder for star/palace/daily interpretation (NS-38/39/40)."""

from __future__ import annotations

from pathlib import Path
from typing import Any

from jinja2 import Environment, FileSystemLoader, select_autoescape

_TEMPLATES_DIR = Path(__file__).resolve().parent / "templates"

_env = Environment(
    loader=FileSystemLoader(str(_TEMPLATES_DIR)),
    autoescape=select_autoescape(enabled_extensions=()),
    trim_blocks=True,
    lstrip_blocks=True,
)


def render_star_prompt(
    *,
    star_name_zh: str,
    palace_name_zh: str,
    palace_branch_zh: str,
    brightness_zh: str | None,
    sihua_kind_zh: str | None,
    locale: str = "zh-TW",
    rag_context: str = "",
) -> str:
    """Render the star-card prompt with injected chart + RAG context."""
    template = _env.get_template("star_card.j2")
    return template.render(
        star_name_zh=star_name_zh,
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        brightness_zh=brightness_zh or "",
        sihua_kind_zh=sihua_kind_zh or "",
        locale=locale,
        rag_context=rag_context,
    )


def render_palace_prompt(
    *,
    palace_name_zh: str,
    palace_branch_zh: str,
    stars_summary: str | None,
    brightness_zh: str | None,
    sihua_kind_zh: str | None,
    locale: str = "zh-TW",
    rag_context: str = "",
) -> str:
    """Render the palace-card prompt with injected chart + RAG context."""
    template = _env.get_template("palace_card.j2")
    return template.render(
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        stars_summary=stars_summary or "",
        brightness_zh=brightness_zh or "",
        sihua_kind_zh=sihua_kind_zh or "",
        locale=locale,
        rag_context=rag_context,
    )


def render_daily_prompt(
    *,
    one_liner: str,
    ziwei_star: str | None = None,
    ziwei_palace: str | None = None,
    shishen: str | None = None,
    locale: str = "zh-TW",
    rag_context: str = "",
    transit_date: str | None = None,
    day_master: str | None = None,
    day_ganzhi: str | None = None,
    ten_god: str | None = None,
    ten_god_group: str | None = None,
    liuri_palace: str | None = None,
    focus_stars: str | None = None,
    scores_summary: str | None = None,
    yi_summary: str | None = None,
    ji_summary: str | None = None,
) -> str:
    """Render the dual-system daily insight prompt (NS-39/40).

    Injects 八字流日 + 紫微流日 transit fields plus optional RAG fragments.
    ``ziwei_star`` / ``ziwei_palace`` / ``shishen`` remain for NS-39 callers;
    richer dual-chart fields are preferred when present.
    """
    template = _env.get_template("daily_insight.j2")
    return template.render(
        one_liner=one_liner,
        ziwei_star=ziwei_star or "",
        ziwei_palace=ziwei_palace or "",
        shishen=shishen or "",
        locale=locale,
        rag_context=rag_context,
        transit_date=transit_date or "",
        day_master=day_master or "",
        day_ganzhi=day_ganzhi or "",
        ten_god=ten_god or shishen or "",
        ten_god_group=ten_god_group or "",
        liuri_palace=liuri_palace or ziwei_palace or "",
        focus_stars=focus_stars or ziwei_star or "",
        scores_summary=scores_summary or "",
        yi_summary=yi_summary or "",
        ji_summary=ji_summary or "",
    )


def render_qa_prompt(
    *,
    question: str,
    day_master: str | None = None,
    pillars_summary: str | None = None,
    shishen: str | None = None,
    ming_gong_stars: str | None = None,
    palace_focus: str | None = None,
    star_focus: str | None = None,
    dual_identity: str | None = None,
    locale: str = "zh-TW",
    rag_context: str = "",
) -> str:
    """Render the Explore conversational Q&A prompt (NS-44)."""
    template = _env.get_template("qa_chat.j2")
    return template.render(
        question=question,
        day_master=day_master or "",
        pillars_summary=pillars_summary or "",
        shishen=shishen or "",
        ming_gong_stars=ming_gong_stars or "",
        palace_focus=palace_focus or "",
        star_focus=star_focus or "",
        dual_identity=dual_identity or "",
        locale=locale,
        rag_context=rag_context,
    )


def render_cross_analysis_prompt(
    *,
    day_master: str | None = None,
    pillars_summary: str | None = None,
    shishen_summary: str | None = None,
    day_master_strength: str | None = None,
    wuxing_balance: str | None = None,
    ming_gong_stars: str | None = None,
    cai_bo: str | None = None,
    guan_lu: str | None = None,
    fu_qi: str | None = None,
    ji_e: str | None = None,
    dual_identity: str | None = None,
    themes: list[dict[str, Any]] | None = None,
    locale: str = "zh-TW",
    rag_context: str = "",
) -> str:
    """Render the 雙盤 cross-analysis prompt (NS-45 / Spec §2.3)."""
    template = _env.get_template("cross_analysis.j2")
    return template.render(
        day_master=day_master or "",
        pillars_summary=pillars_summary or "",
        shishen_summary=shishen_summary or "",
        day_master_strength=day_master_strength or "",
        wuxing_balance=wuxing_balance or "",
        ming_gong_stars=ming_gong_stars or "",
        cai_bo=cai_bo or "",
        guan_lu=guan_lu or "",
        fu_qi=fu_qi or "",
        ji_e=ji_e or "",
        dual_identity=dual_identity or "",
        themes=themes or [],
        locale=locale,
        rag_context=rag_context,
    )


def prompt_injects_context(prompt: str, **required: Any) -> bool:
    """Return True when every non-empty required value appears in the prompt."""
    for value in required.values():
        if value is None or value == "":
            continue
        if str(value) not in prompt:
            return False
    return True
