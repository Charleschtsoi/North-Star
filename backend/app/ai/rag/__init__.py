"""RAG knowledge base for 命理 interpretations (NS-39).

Tech Spec §4.4 — curated chunks embedded for retrieval into daily + card prompts.
Default vector backend is pgvector-compatible; tests use an in-memory store.
"""

from __future__ import annotations

from app.ai.rag.corpus import load_curated_corpus
from app.ai.rag.models import KnowledgeChunk, ReviewStatus
from app.ai.rag.retrieve import (
    format_rag_context,
    retrieve_for_daily,
    retrieve_for_palace,
    retrieve_for_qa,
    retrieve_for_star,
    reset_rag_index,
)
from app.ai.rag.review import (
    approve_chunk,
    list_pending_reviews,
    reject_chunk,
    submit_chunk_for_review,
)
from app.ai.rag.store import get_vector_store, reset_vector_store

__all__ = [
    "KnowledgeChunk",
    "ReviewStatus",
    "approve_chunk",
    "format_rag_context",
    "get_vector_store",
    "list_pending_reviews",
    "load_curated_corpus",
    "reject_chunk",
    "reset_rag_index",
    "reset_vector_store",
    "retrieve_for_daily",
    "retrieve_for_palace",
    "retrieve_for_qa",
    "retrieve_for_star",
    "submit_chunk_for_review",
]
