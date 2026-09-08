"""RAG knowledge base HTTP API — retrieve + domain-expert review (NS-39)."""

from __future__ import annotations

from fastapi import APIRouter, HTTPException, status

from app.ai.rag.retrieve import (
    format_rag_context,
    retrieve_for_daily,
    retrieve_for_palace,
    retrieve_for_star,
)
from app.ai.rag.review import (
    approve_chunk,
    list_pending_reviews,
    reject_chunk,
    submit_chunk_for_review,
)
from app.ai.rag.store import get_vector_store
from app.schemas.rag import (
    KnowledgeChunkOut,
    RetrieveRequest,
    RetrieveResponse,
    RetrievedChunkOut,
    ReviewDecisionRequest,
    SubmitChunkRequest,
)

router = APIRouter(prefix="/ai/rag", tags=["ai-rag"])


def _chunk_out(chunk) -> KnowledgeChunkOut:
    return KnowledgeChunkOut(
        id=chunk.id,
        system=chunk.system,
        text_zh=chunk.text_zh,
        text_en=chunk.text_en,
        star=chunk.star,
        palace=chunk.palace,
        aspect=chunk.aspect,
        shishen=chunk.shishen,
        tags=list(chunk.tags),
        review_status=chunk.review_status,
        reviewer_note=chunk.reviewer_note,
    )


@router.get(
    "/chunks",
    response_model=list[KnowledgeChunkOut],
    summary="List curated corpus chunks (optional status filter)",
)
def list_chunks(status_filter: str | None = None) -> list[KnowledgeChunkOut]:
    store = get_vector_store()
    if status_filter in ("approved", "pending", "rejected"):
        chunks = store.all_chunks(status=status_filter)  # type: ignore[arg-type]
    else:
        chunks = store.all_chunks()
    return [_chunk_out(c) for c in chunks]


@router.get(
    "/reviews/pending",
    response_model=list[KnowledgeChunkOut],
    summary="Domain expert review queue",
)
def pending_reviews() -> list[KnowledgeChunkOut]:
    return [_chunk_out(c) for c in list_pending_reviews()]


@router.post(
    "/chunks",
    response_model=KnowledgeChunkOut,
    status_code=status.HTTP_201_CREATED,
    summary="Submit a new interpretation chunk for expert review",
)
def submit_chunk(body: SubmitChunkRequest) -> KnowledgeChunkOut:
    try:
        chunk = submit_chunk_for_review(
            system=body.system,
            text_zh=body.text_zh,
            text_en=body.text_en,
            star=body.star,
            palace=body.palace,
            aspect=body.aspect,
            shishen=body.shishen,
            tags=body.tags,
            chunk_id=body.chunk_id,
        )
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
    return _chunk_out(chunk)


@router.post(
    "/chunks/{chunk_id}/approve",
    response_model=KnowledgeChunkOut,
    summary="Approve a pending chunk (enters retrieval index)",
)
def approve(chunk_id: str, body: ReviewDecisionRequest | None = None) -> KnowledgeChunkOut:
    try:
        chunk = approve_chunk(
            chunk_id,
            reviewer_note=(body.reviewer_note if body else ""),
        )
    except KeyError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    return _chunk_out(chunk)


@router.post(
    "/chunks/{chunk_id}/reject",
    response_model=KnowledgeChunkOut,
    summary="Reject a pending chunk",
)
def reject(chunk_id: str, body: ReviewDecisionRequest | None = None) -> KnowledgeChunkOut:
    try:
        chunk = reject_chunk(
            chunk_id,
            reviewer_note=(body.reviewer_note if body else "rejected"),
        )
    except KeyError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    return _chunk_out(chunk)


@router.post(
    "/retrieve",
    response_model=RetrieveResponse,
    summary="Retrieve grounded RAG fragments for daily/card prompts",
)
def retrieve(body: RetrieveRequest) -> RetrieveResponse:
    store = get_vector_store()
    if body.query_kind == "star":
        if not body.star_name_zh or not body.palace_name_zh:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="star_name_zh and palace_name_zh required for star retrieval",
            )
        hits = retrieve_for_star(
            star_name_zh=body.star_name_zh,
            palace_name_zh=body.palace_name_zh,
            sihua_kind_zh=body.sihua_kind_zh,
            top_k=body.top_k,
        )
    elif body.query_kind == "palace":
        if not body.palace_name_zh:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="palace_name_zh required for palace retrieval",
            )
        hits = retrieve_for_palace(
            palace_name_zh=body.palace_name_zh,
            stars_summary=body.stars_summary,
            top_k=body.top_k,
        )
    else:
        hits = retrieve_for_daily(
            ziwei_star=body.star_name_zh,
            ziwei_palace=body.palace_name_zh,
            shishen=body.shishen,
            top_k=body.top_k,
        )

    rag_context = format_rag_context(hits, locale=body.locale)
    chunks = [
        RetrievedChunkOut(
            id=h.chunk.id,
            score=round(h.score, 4),
            text_zh=h.chunk.text_zh,
            text_en=h.chunk.text_en,
            key="·".join(
                p
                for p in (
                    h.chunk.star or h.chunk.shishen,
                    h.chunk.palace,
                    h.chunk.aspect,
                )
                if p
            )
            or h.chunk.id,
        )
        for h in hits
    ]
    return RetrieveResponse(backend=store.backend_name, rag_context=rag_context, chunks=chunks)
