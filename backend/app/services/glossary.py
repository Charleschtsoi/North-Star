"""命理學堂 glossary loader — Markdown CMS editable without app release (NS-47).

Content lives under ``backend/app/content/glossary/``. Deploy new copy by
updating Markdown + ``manifest.json``; the iOS client fetches via API.
"""

from __future__ import annotations

import json
import re
from functools import lru_cache
from pathlib import Path
from typing import Any

from app.schemas.glossary import (
    GlossaryCatalogResponse,
    GlossaryCategoryDTO,
    GlossaryEntryDTO,
    GlossaryGuideDTO,
    GlossaryResolveResponse,
)

CONTENT_DIR = Path(__file__).resolve().parents[1] / "content" / "glossary"
ENTRIES_DIR = CONTENT_DIR / "entries"
MANIFEST_PATH = CONTENT_DIR / "manifest.json"

# Ambiguous Traditional Chinese labels that exist in both systems.
_BAZI_PRIORITY: dict[str, str] = {
    "七殺": "bazi.shishen",
    "文昌": "bazi.shensha",
}
_ZIWEI_PRIORITY: dict[str, str] = {
    "七殺": "ziwei.star.七殺",
    "文昌": "ziwei.aux_stars",
}

_TITLE_RE = re.compile(r"^#\s+(.+)$", re.MULTILINE)


def _load_manifest() -> dict[str, Any]:
    with MANIFEST_PATH.open(encoding="utf-8") as fh:
        return json.load(fh)


def reset_glossary_cache() -> None:
    """Clear LRU caches (tests)."""
    get_manifest.cache_clear()
    list_entry_keys.cache_clear()
    get_entry.cache_clear()


@lru_cache(maxsize=1)
def get_manifest() -> dict[str, Any]:
    return _load_manifest()


@lru_cache(maxsize=1)
def list_entry_keys() -> tuple[str, ...]:
    keys = sorted(p.stem for p in ENTRIES_DIR.glob("*.md"))
    return tuple(keys)


def _entry_path(key: str) -> Path:
    # Keys use dots (bazi.ganzhi); filenames mirror the key.
    return ENTRIES_DIR / f"{key}.md"


def _infer_system(key: str) -> str:
    if key.startswith("bazi."):
        return "bazi"
    if key.startswith("ziwei."):
        return "ziwei"
    if key.startswith("guide."):
        return "guide"
    return "guide"


def _infer_category_id(key: str, manifest: dict[str, Any]) -> str | None:
    for cat in manifest.get("categories", []):
        if cat.get("entry_key") == key:
            return cat["id"]
    if key.startswith("ziwei.star."):
        return "fourteen_stars"
    if key.startswith("ziwei.palace."):
        return "twelve_palaces"
    if key.startswith("guide."):
        return None
    # Prefix match: bazi.shishen → shishen
    parts = key.split(".")
    if len(parts) >= 2:
        candidate = parts[1]
        for cat in manifest.get("categories", []):
            if cat["id"] == candidate:
                return candidate
    return None


def _parse_title(body: str, fallback: str) -> str:
    match = _TITLE_RE.search(body)
    if match:
        return match.group(1).strip()
    return fallback


@lru_cache(maxsize=128)
def get_entry(key: str) -> GlossaryEntryDTO | None:
    """Load one Markdown entry by stable key."""
    path = _entry_path(key)
    if not path.is_file():
        return None
    body = path.read_text(encoding="utf-8")
    manifest = get_manifest()
    title = _parse_title(body, fallback=key.split(".")[-1])
    return GlossaryEntryDTO(
        key=key,
        title_zh=title,
        body_md=body.strip() + "\n",
        system=_infer_system(key),  # type: ignore[arg-type]
        category_id=_infer_category_id(key, manifest),
        source="markdown",
    )


def build_catalog() -> GlossaryCatalogResponse:
    """Explore 命理學堂 catalog: categories + comparison guide."""
    manifest = get_manifest()
    categories = [
        GlossaryCategoryDTO(
            id=c["id"],
            title_zh=c["title_zh"],
            title_en=c["title_en"],
            system=c["system"],
            summary_zh=c["summary_zh"],
            summary_en=c["summary_en"],
            entry_key=c["entry_key"],
        )
        for c in manifest["categories"]
    ]
    guides = [
        GlossaryGuideDTO(
            id=g["id"],
            title_zh=g["title_zh"],
            title_en=g["title_en"],
            summary_zh=g["summary_zh"],
            summary_en=g["summary_en"],
            entry_key=g["entry_key"],
        )
        for g in manifest.get("guides", [])
    ]
    return GlossaryCatalogResponse(
        version=int(manifest.get("version", 1)),
        editable_without_release=bool(
            manifest.get("editable_without_release", True)
        ),
        categories=categories,
        guides=guides,
        entry_count=len(list_entry_keys()),
    )


def required_category_ids() -> set[str]:
    """Acceptance: 干支/十神/五行/神煞 + 十四主星/十二宮/四化/輔煞."""
    return {
        "ganzhi",
        "shishen",
        "wuxing",
        "shensha",
        "fourteen_stars",
        "twelve_palaces",
        "sihua",
        "aux_stars",
    }


def resolve_term(
    term: str,
    *,
    system_hint: str | None = None,
) -> GlossaryResolveResponse:
    """Map a chart-tap label to a glossary entry key.

    ``system_hint`` disambiguates labels shared by 八字 and 紫微
    (e.g. 七殺 as 十神 vs 主星).
    """
    cleaned = (term or "").strip()
    if not cleaned:
        return GlossaryResolveResponse(
            term=term or "",
            entry_key=None,
            found=False,
            system_hint=system_hint,
        )

    hint = (system_hint or "").lower().strip() or None
    if hint == "bazi" and cleaned in _BAZI_PRIORITY:
        key = _BAZI_PRIORITY[cleaned]
        return GlossaryResolveResponse(
            term=cleaned, entry_key=key, found=True, system_hint=hint
        )
    if hint in {"ziwei", "zwds"} and cleaned in _ZIWEI_PRIORITY:
        key = _ZIWEI_PRIORITY[cleaned]
        return GlossaryResolveResponse(
            term=cleaned, entry_key=key, found=True, system_hint=hint
        )

    aliases: dict[str, str] = get_manifest().get("chart_term_aliases", {})
    key = aliases.get(cleaned)
    if key and get_entry(key) is not None:
        return GlossaryResolveResponse(
            term=cleaned, entry_key=key, found=True, system_hint=hint
        )

    # Direct key / star|palace prefix fallbacks
    candidates = [
        cleaned,
        f"ziwei.star.{cleaned}",
        f"ziwei.palace.{cleaned}",
        f"bazi.{cleaned}",
    ]
    for candidate in candidates:
        if get_entry(candidate) is not None:
            return GlossaryResolveResponse(
                term=cleaned,
                entry_key=candidate,
                found=True,
                system_hint=hint,
            )

    return GlossaryResolveResponse(
        term=cleaned, entry_key=None, found=False, system_hint=hint
    )


def content_is_markdown_cms() -> bool:
    """AC: content editable without app release via backend Markdown."""
    manifest = get_manifest()
    return bool(manifest.get("editable_without_release", True)) and ENTRIES_DIR.is_dir()
