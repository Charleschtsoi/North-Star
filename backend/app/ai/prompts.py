"""Jinja2 prompt builder for star/palace/daily interpretation (NS-38/39)."""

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
) -> str:
    """Render the daily insight prompt grounded in RAG fragments (NS-39)."""
    template = _env.get_template("daily_insight.j2")
    return template.render(
        one_liner=one_liner,
        ziwei_star=ziwei_star or "",
        ziwei_palace=ziwei_palace or "",
        shishen=shishen or "",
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
