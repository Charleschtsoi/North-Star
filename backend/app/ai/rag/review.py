"""Domain-expert review workflow for new RAG chunks (NS-39).

New interpretation fragments enter as ``pending``, become searchable only
after ``approve``, and can be ``reject``-ed with a reviewer note.
"""

from __future__ import annotations

import hashlib
import re
import unicodedata
from dataclasses import replace

from app.ai.rag.models import KnowledgeChunk, ReviewStatus, SystemKind
from app.ai.rag.store import VectorStore, get_vector_store

_SLUG_RE = re.compile(r"[^a-z0-9]+")


def _slugify(value: str) -> str:
    normalized = unicodedata.normalize("NFKC", value).strip().lower()
    # Keep CJK by hashing into ascii-safe id when needed.
    ascii_part = _SLUG_RE.sub("-", normalized).strip("-")
    if ascii_part and all(ord(c) < 128 for c in ascii_part):
        return ascii_part[:48]
    digest = hashlib.sha256(value.encode("utf-8")).hexdigest()[:12]
    return f"chunk-{digest}"


def submit_chunk_for_review(
    *,
    system: SystemKind,
    text_zh: str,
    text_en: str = "",
    star: str | None = None,
    palace: str | None = None,
    aspect: str | None = None,
    shishen: str | None = None,
    tags: list[str] | None = None,
    chunk_id: str | None = None,
    store: VectorStore | None = None,
) -> KnowledgeChunk:
    """Submit a new corpus chunk — starts as pending (not retrieved)."""
    if not text_zh.strip():
        raise ValueError("text_zh is required")
    if system == "ziwei" and not (star or palace):
        raise ValueError("ziwei chunks require star and/or palace")
    if system == "bazi" and not shishen:
        raise ValueError("bazi chunks require shishen (十神) theme")

    store = store or get_vector_store()
    cid = chunk_id or _make_id(system, star, palace, aspect, shishen)
    chunk = KnowledgeChunk(
        id=cid,
        system=system,
        text_zh=text_zh.strip(),
        text_en=(text_en or "").strip(),
        star=star,
        palace=palace,
        aspect=aspect or ("theme" if system == "bazi" else "nature"),
        shishen=shishen,
        tags=tuple(tags or []),
        review_status="pending",
    )
    store.upsert(chunk)
    return chunk


def approve_chunk(
    chunk_id: str,
    *,
    reviewer_note: str = "",
    store: VectorStore | None = None,
) -> KnowledgeChunk:
    """Mark a pending chunk approved — becomes eligible for retrieval."""
    store = store or get_vector_store()
    existing = store.get(chunk_id)
    if existing is None:
        raise KeyError(f"unknown chunk id: {chunk_id}")
    updated = replace(
        existing,
        review_status="approved",
        reviewer_note=reviewer_note or existing.reviewer_note,
    )
    store.upsert(updated)
    return updated


def reject_chunk(
    chunk_id: str,
    *,
    reviewer_note: str = "",
    store: VectorStore | None = None,
) -> KnowledgeChunk:
    """Reject a chunk — stays out of retrieval."""
    store = store or get_vector_store()
    existing = store.get(chunk_id)
    if existing is None:
        raise KeyError(f"unknown chunk id: {chunk_id}")
    updated = replace(
        existing,
        review_status="rejected",
        reviewer_note=reviewer_note or "rejected",
    )
    store.upsert(updated)
    return updated


def list_pending_reviews(
    *,
    store: VectorStore | None = None,
) -> list[KnowledgeChunk]:
    store = store or get_vector_store()
    return store.all_chunks(status="pending")


def set_review_status(
    chunk_id: str,
    status: ReviewStatus,
    *,
    reviewer_note: str = "",
    store: VectorStore | None = None,
) -> KnowledgeChunk:
    if status == "approved":
        return approve_chunk(chunk_id, reviewer_note=reviewer_note, store=store)
    if status == "rejected":
        return reject_chunk(chunk_id, reviewer_note=reviewer_note, store=store)
    store = store or get_vector_store()
    existing = store.get(chunk_id)
    if existing is None:
        raise KeyError(f"unknown chunk id: {chunk_id}")
    updated = replace(existing, review_status="pending", reviewer_note=reviewer_note)
    store.upsert(updated)
    return updated


def _make_id(
    system: str,
    star: str | None,
    palace: str | None,
    aspect: str | None,
    shishen: str | None,
) -> str:
    raw = "-".join(
        p
        for p in (
            system,
            star or "",
            palace or "",
            aspect or "",
            shishen or "",
        )
        if p
    )
    return _slugify(raw)
