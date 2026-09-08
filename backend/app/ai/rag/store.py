"""Vector stores for RAG embeddings — in-memory + pgvector (NS-39).

Tech Spec §4.4 allows pgvector or Pinecone. This module implements pgvector
as the production path and an in-memory store (same embedding vectors) for
tests / local without Postgres.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Protocol

from sqlalchemy import text
from sqlalchemy.engine import Engine

from app.ai.rag.corpus import load_approved_chunks, load_curated_corpus
from app.ai.rag.embeddings import cosine_similarity, embed_text
from app.ai.rag.models import EmbeddedChunk, KnowledgeChunk, ReviewStatus


@dataclass(frozen=True, slots=True)
class ScoredChunk:
    chunk: KnowledgeChunk
    score: float


class VectorStore(Protocol):
    backend_name: str

    def upsert(self, chunk: KnowledgeChunk) -> None: ...

    def delete(self, chunk_id: str) -> None: ...

    def search(
        self,
        query: str,
        *,
        top_k: int = 3,
        system: str | None = None,
        only_approved: bool = True,
    ) -> list[ScoredChunk]: ...

    def get(self, chunk_id: str) -> KnowledgeChunk | None: ...

    def all_chunks(self, *, status: ReviewStatus | None = None) -> list[KnowledgeChunk]: ...

    def count(self) -> int: ...


class InMemoryVectorStore:
    """pgvector-compatible float embeddings held in process memory."""

    backend_name = "memory"

    def __init__(self) -> None:
        self._items: dict[str, EmbeddedChunk] = {}

    def upsert(self, chunk: KnowledgeChunk) -> None:
        embedding = embed_text(chunk.index_text())
        self._items[chunk.id] = EmbeddedChunk(chunk=chunk, embedding=embedding)

    def delete(self, chunk_id: str) -> None:
        self._items.pop(chunk_id, None)

    def get(self, chunk_id: str) -> KnowledgeChunk | None:
        item = self._items.get(chunk_id)
        return item.chunk if item else None

    def all_chunks(self, *, status: ReviewStatus | None = None) -> list[KnowledgeChunk]:
        chunks = [item.chunk for item in self._items.values()]
        if status is not None:
            chunks = [c for c in chunks if c.review_status == status]
        return sorted(chunks, key=lambda c: c.id)

    def count(self) -> int:
        return len(self._items)

    def search(
        self,
        query: str,
        *,
        top_k: int = 3,
        system: str | None = None,
        only_approved: bool = True,
    ) -> list[ScoredChunk]:
        q = embed_text(query)
        scored: list[ScoredChunk] = []
        for item in self._items.values():
            chunk = item.chunk
            if only_approved and chunk.review_status != "approved":
                continue
            if system and chunk.system != system:
                continue
            score = cosine_similarity(q, item.embedding)
            # Soft boost for exact metadata hits (star/palace/shishen).
            boost = 0.0
            for token in (chunk.star, chunk.palace, chunk.shishen, chunk.aspect):
                if token and token in query:
                    boost += 0.15
            scored.append(ScoredChunk(chunk=chunk, score=score + boost))
        scored.sort(key=lambda s: s.score, reverse=True)
        return scored[:top_k]


class PgVectorStore:
    """Postgres + pgvector store (production).

    Expects migration ``20260908_ns39`` (``CREATE EXTENSION vector`` +
    ``knowledge_chunks.embedding vector(64)``).
    """

    backend_name = "pgvector"

    def __init__(self, engine: Engine) -> None:
        self._engine = engine

    def upsert(self, chunk: KnowledgeChunk) -> None:
        embedding = embed_text(chunk.index_text())
        emb_literal = "[" + ",".join(f"{v:.8f}" for v in embedding) + "]"
        sql = text(
            """
            INSERT INTO knowledge_chunks (
                id, system, star, palace, aspect, shishen, tags,
                text_zh, text_en, review_status, reviewer_note, embedding
            ) VALUES (
                :id, :system, :star, :palace, :aspect, :shishen, :tags,
                :text_zh, :text_en, :review_status, :reviewer_note,
                CAST(:embedding AS vector)
            )
            ON CONFLICT (id) DO UPDATE SET
                system = EXCLUDED.system,
                star = EXCLUDED.star,
                palace = EXCLUDED.palace,
                aspect = EXCLUDED.aspect,
                shishen = EXCLUDED.shishen,
                tags = EXCLUDED.tags,
                text_zh = EXCLUDED.text_zh,
                text_en = EXCLUDED.text_en,
                review_status = EXCLUDED.review_status,
                reviewer_note = EXCLUDED.reviewer_note,
                embedding = EXCLUDED.embedding,
                updated_at = now()
            """
        )
        with self._engine.begin() as conn:
            conn.execute(
                sql,
                {
                    "id": chunk.id,
                    "system": chunk.system,
                    "star": chunk.star,
                    "palace": chunk.palace,
                    "aspect": chunk.aspect,
                    "shishen": chunk.shishen,
                    "tags": list(chunk.tags),
                    "text_zh": chunk.text_zh,
                    "text_en": chunk.text_en,
                    "review_status": chunk.review_status,
                    "reviewer_note": chunk.reviewer_note,
                    "embedding": emb_literal,
                },
            )

    def delete(self, chunk_id: str) -> None:
        with self._engine.begin() as conn:
            conn.execute(text("DELETE FROM knowledge_chunks WHERE id = :id"), {"id": chunk_id})

    def get(self, chunk_id: str) -> KnowledgeChunk | None:
        with self._engine.connect() as conn:
            row = conn.execute(
                text(
                    """
                    SELECT id, system, star, palace, aspect, shishen, tags,
                           text_zh, text_en, review_status, reviewer_note
                    FROM knowledge_chunks WHERE id = :id
                    """
                ),
                {"id": chunk_id},
            ).mappings().first()
        return _row_to_chunk(row) if row else None

    def all_chunks(self, *, status: ReviewStatus | None = None) -> list[KnowledgeChunk]:
        sql = """
            SELECT id, system, star, palace, aspect, shishen, tags,
                   text_zh, text_en, review_status, reviewer_note
            FROM knowledge_chunks
        """
        params: dict[str, str] = {}
        if status is not None:
            sql += " WHERE review_status = :status"
            params["status"] = status
        sql += " ORDER BY id"
        with self._engine.connect() as conn:
            rows = conn.execute(text(sql), params).mappings().all()
        return [_row_to_chunk(row) for row in rows]

    def count(self) -> int:
        with self._engine.connect() as conn:
            return int(conn.execute(text("SELECT count(*) FROM knowledge_chunks")).scalar_one())

    def search(
        self,
        query: str,
        *,
        top_k: int = 3,
        system: str | None = None,
        only_approved: bool = True,
    ) -> list[ScoredChunk]:
        embedding = embed_text(query)
        emb_literal = "[" + ",".join(f"{v:.8f}" for v in embedding) + "]"
        clauses = ["1=1"]
        params: dict[str, object] = {"embedding": emb_literal, "top_k": top_k}
        if only_approved:
            clauses.append("review_status = 'approved'")
        if system:
            clauses.append("system = :system")
            params["system"] = system
        where = " AND ".join(clauses)
        sql = text(
            f"""
            SELECT id, system, star, palace, aspect, shishen, tags,
                   text_zh, text_en, review_status, reviewer_note,
                   1 - (embedding <=> CAST(:embedding AS vector)) AS score
            FROM knowledge_chunks
            WHERE {where}
            ORDER BY embedding <=> CAST(:embedding AS vector)
            LIMIT :top_k
            """
        )
        with self._engine.connect() as conn:
            rows = conn.execute(sql, params).mappings().all()
        return [
            ScoredChunk(chunk=_row_to_chunk(row), score=float(row["score"] or 0.0))
            for row in rows
        ]


def _row_to_chunk(row: object) -> KnowledgeChunk:
    data = dict(row)  # type: ignore[arg-type]
    tags = data.get("tags") or []
    if isinstance(tags, str):
        tags = [tags]
    return KnowledgeChunk(
        id=str(data["id"]),
        system=data["system"],
        text_zh=str(data["text_zh"]),
        text_en=str(data.get("text_en") or ""),
        star=data.get("star"),
        palace=data.get("palace"),
        aspect=data.get("aspect"),
        shishen=data.get("shishen"),
        tags=tuple(tags),
        review_status=data.get("review_status") or "approved",
        reviewer_note=str(data.get("reviewer_note") or ""),
    )


_STORE: VectorStore | None = None


def build_default_store(*, prefer_pgvector: bool = False) -> VectorStore:
    """Build store; seed curated approved chunks into memory by default."""
    if prefer_pgvector:
        from app.db import get_sync_engine

        engine = get_sync_engine()
        if engine is not None:
            store: VectorStore = PgVectorStore(engine)
            # Seed from JSON if empty.
            if store.count() == 0:
                for chunk in load_approved_chunks():
                    store.upsert(chunk)
            return store

    store = InMemoryVectorStore()
    for chunk in load_curated_corpus():
        store.upsert(chunk)
    return store


def get_vector_store() -> VectorStore:
    global _STORE
    if _STORE is None:
        _STORE = build_default_store(prefer_pgvector=False)
    return _STORE


def reset_vector_store() -> None:
    """Clear singleton — used by tests."""
    global _STORE
    _STORE = None
