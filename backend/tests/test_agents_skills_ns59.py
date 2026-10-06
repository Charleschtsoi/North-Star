"""NS-59 acceptance tests — AGENTS.md architecture skills for 北辰 automation.

Verifies that AGENTS.md (and the always-on Cursor project rule) capture the
architecture principles from the Notion story so daily automation prefers
simple, modular, long-term decisions.
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


# --- AC: Capture AGENTS.md architecture principles for 北辰 automation context ---


def test_agents_md_exists_with_beichen_context() -> None:
    text = _read("AGENTS.md")
    assert "AGENTS.md" in text or text.startswith("# AGENTS")
    assert "北辰" in text
    assert "SwiftUI" in text
    assert "FastAPI" in text or "backend/" in text
    assert "八字" in text and "紫微" in text
    assert "繁體中文" in text or "Traditional Chinese" in text


def test_cursor_project_rule_points_at_agents_md() -> None:
    rule = _read(".cursor/rules/project.mdc")
    assert "AGENTS.md" in rule
    assert "alwaysApply: true" in rule
    assert "北辰" in rule
    assert "SwiftUI" in rule


# --- AC: Prefer simplest end-to-end implementation; no speculative abstractions ---


def test_agents_md_requires_simplest_end_to_end() -> None:
    text = _read("AGENTS.md").lower()
    assert "simplest" in text
    assert "speculative abstractions" in text or "speculative" in text
    assert "end to end" in text or "end-to-end" in text


# --- AC: Remove obsolete paths instead of compatibility layers ---


def test_agents_md_forbids_compatibility_layers() -> None:
    text = _read("AGENTS.md").lower()
    assert "compatibility" in text
    assert "remove" in text or "obsolete" in text
    assert "fallback" in text or "shim" in text or "obsolete paths" in text


# --- AC: Prefer established project dependencies before new packages ---


def test_agents_md_prefers_existing_dependencies() -> None:
    text = _read("AGENTS.md").lower()
    assert "dependencies" in text or "packages" in text
    assert "requirements.txt" in text or "existing" in text
    assert "before" in text or "prefer" in text


def test_project_rule_echoes_dependency_and_simplicity_skills() -> None:
    rule = _read(".cursor/rules/project.mdc").lower()
    assert "simplest" in rule
    assert "compatibility" in rule or "obsolete" in rule
    assert "dependencies" in rule or "packages" in rule
