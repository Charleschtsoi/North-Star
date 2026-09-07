"""Jinja2 prompt builder for star/palace interpretation cards (NS-38)."""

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
) -> str:
    """Render the star-card prompt with injected chart context."""
    template = _env.get_template("star_card.j2")
    return template.render(
        star_name_zh=star_name_zh,
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        brightness_zh=brightness_zh or "",
        sihua_kind_zh=sihua_kind_zh or "",
        locale=locale,
    )


def render_palace_prompt(
    *,
    palace_name_zh: str,
    palace_branch_zh: str,
    stars_summary: str | None,
    brightness_zh: str | None,
    sihua_kind_zh: str | None,
    locale: str = "zh-TW",
) -> str:
    """Render the palace-card prompt with injected chart context."""
    template = _env.get_template("palace_card.j2")
    return template.render(
        palace_name_zh=palace_name_zh,
        palace_branch_zh=palace_branch_zh,
        stars_summary=stars_summary or "",
        brightness_zh=brightness_zh or "",
        sihua_kind_zh=sihua_kind_zh or "",
        locale=locale,
    )


def prompt_injects_context(prompt: str, **required: Any) -> bool:
    """Return True when every non-empty required value appears in the prompt."""
    for value in required.values():
        if value is None or value == "":
            continue
        if str(value) not in prompt:
            return False
    return True
