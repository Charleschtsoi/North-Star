"""Retrieval helpers that ground AI prompts in curated 命理 chunks (NS-39)."""

from __future__ import annotations

from app.ai.rag.models import KnowledgeChunk
from app.ai.rag.store import ScoredChunk, VectorStore, get_vector_store, reset_vector_store


def reset_rag_index() -> None:
    """Drop the singleton index so the next call reloads curated corpus."""
    reset_vector_store()


def retrieve_for_star(
    *,
    star_name_zh: str,
    palace_name_zh: str,
    aspect: str | None = None,
    sihua_kind_zh: str | None = None,
    top_k: int = 3,
    store: VectorStore | None = None,
) -> list[ScoredChunk]:
    """Retrieve 紫微 chunks for a star-in-palace card."""
    store = store or get_vector_store()
    parts = [star_name_zh, palace_name_zh, "ziwei"]
    if aspect:
        parts.append(aspect)
    if sihua_kind_zh:
        parts.append(sihua_kind_zh)
        parts.append("sihua")
    query = " ".join(parts)
    return store.search(query, top_k=top_k, system="ziwei", only_approved=True)


def retrieve_for_palace(
    *,
    palace_name_zh: str,
    stars_summary: str | None = None,
    aspect: str | None = None,
    top_k: int = 3,
    store: VectorStore | None = None,
) -> list[ScoredChunk]:
    """Retrieve chunks for a palace card."""
    store = store or get_vector_store()
    parts = [palace_name_zh, "ziwei", stars_summary or "", aspect or "nature"]
    query = " ".join(p for p in parts if p)
    return store.search(query, top_k=top_k, system="ziwei", only_approved=True)


def retrieve_for_daily(
    *,
    ziwei_star: str | None = None,
    ziwei_palace: str | None = None,
    shishen: str | None = None,
    top_k: int = 4,
    store: VectorStore | None = None,
) -> list[ScoredChunk]:
    """Retrieve dual-system chunks for daily insight prompts."""
    store = store or get_vector_store()
    results: list[ScoredChunk] = []
    seen: set[str] = set()

    if ziwei_star or ziwei_palace:
        q = " ".join(
            p
            for p in (ziwei_star or "", ziwei_palace or "", "daily", "ziwei")
            if p
        )
        for hit in store.search(q, top_k=max(2, top_k // 2), system="ziwei"):
            if hit.chunk.id not in seen:
                results.append(hit)
                seen.add(hit.chunk.id)

    if shishen:
        q = f"{shishen} 十神 daily bazi"
        for hit in store.search(q, top_k=max(2, top_k // 2), system="bazi"):
            if hit.chunk.id not in seen:
                results.append(hit)
                seen.add(hit.chunk.id)

    # Fallback: generic daily themes if filters were sparse.
    if not results:
        for hit in store.search("daily 流日 theme", top_k=top_k):
            if hit.chunk.id not in seen:
                results.append(hit)
                seen.add(hit.chunk.id)

    results.sort(key=lambda s: s.score, reverse=True)
    return results[:top_k]


def retrieve_for_qa(
    *,
    question: str,
    day_master: str | None = None,
    shishen: str | None = None,
    ming_gong_stars: str | None = None,
    palace_focus: str | None = None,
    star_focus: str | None = None,
    top_k: int = 4,
    store: VectorStore | None = None,
) -> list[ScoredChunk]:
    """Retrieve dual-system chunks to ground Explore conversational Q&A (NS-44)."""
    store = store or get_vector_store()
    results: list[ScoredChunk] = []
    seen: set[str] = set()

    def _add(hits: list[ScoredChunk]) -> None:
        for hit in hits:
            if hit.chunk.id not in seen:
                results.append(hit)
                seen.add(hit.chunk.id)

    # 紫微 path — palace / star focus first.
    ziwei_parts = [
        p
        for p in (
            star_focus or "",
            palace_focus or "",
            ming_gong_stars or "",
            question,
            "ziwei",
        )
        if p
    ]
    if any((star_focus, palace_focus, ming_gong_stars)):
        _add(
            store.search(
                " ".join(ziwei_parts),
                top_k=max(2, top_k // 2),
                system="ziwei",
                only_approved=True,
            )
        )

    # 八字 path — 日主 / 十神.
    bazi_parts = [
        p for p in (day_master or "", shishen or "", question, "bazi") if p
    ]
    if any((day_master, shishen)):
        _add(
            store.search(
                " ".join(bazi_parts),
                top_k=max(2, top_k // 2),
                system="bazi",
                only_approved=True,
            )
        )

    # Fallback: question-only search across both systems.
    if not results and question.strip():
        _add(store.search(question, top_k=top_k, only_approved=True))

    results.sort(key=lambda s: s.score, reverse=True)
    return results[:top_k]


def format_rag_context(
    hits: list[ScoredChunk],
    *,
    locale: str = "zh-TW",
) -> str:
    """Format retrieved chunks for Jinja prompt injection."""
    if not hits:
        return "(no curated fragments retrieved)"
    use_en = locale.lower().startswith("en")
    lines: list[str] = []
    for i, hit in enumerate(hits, start=1):
        chunk = hit.chunk
        body = chunk.text_en if use_en and chunk.text_en else chunk.text_zh
        key = _chunk_key_label(chunk)
        lines.append(f"{i}. [{key}] {body}")
    return "\n".join(lines)


def _chunk_key_label(chunk: KnowledgeChunk) -> str:
    if chunk.system == "bazi" and chunk.shishen:
        return f"八字·{chunk.shishen}·{chunk.aspect or 'theme'}"
    parts = [p for p in (chunk.star, chunk.palace, chunk.aspect) if p]
    return "·".join(parts) if parts else chunk.id
