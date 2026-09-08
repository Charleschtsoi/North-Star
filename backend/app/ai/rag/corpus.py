"""Load curated 紫微/八字 corpus chunks (NS-39)."""

from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path

from app.ai.rag.models import KnowledgeChunk

_CORPUS_PATH = Path(__file__).resolve().parent / "data" / "curated_corpus.json"


def corpus_path() -> Path:
    return _CORPUS_PATH


@lru_cache(maxsize=1)
def load_curated_corpus() -> tuple[KnowledgeChunk, ...]:
    """Return approved+pending chunks from the curated JSON corpus."""
    payload = json.loads(_CORPUS_PATH.read_text(encoding="utf-8"))
    chunks = [KnowledgeChunk.from_dict(row) for row in payload.get("chunks", [])]
    return tuple(chunks)


def load_approved_chunks() -> tuple[KnowledgeChunk, ...]:
    """Chunks eligible for retrieval (domain-expert approved)."""
    return tuple(c for c in load_curated_corpus() if c.review_status == "approved")


def reset_corpus_cache() -> None:
    load_curated_corpus.cache_clear()


def chunk_keys(chunk: KnowledgeChunk) -> dict[str, str | None]:
    """Canonical (star, palace, aspect) / 十神 key view for tests & review UI."""
    return {
        "star": chunk.star,
        "palace": chunk.palace,
        "aspect": chunk.aspect,
        "shishen": chunk.shishen,
        "system": chunk.system,
    }
