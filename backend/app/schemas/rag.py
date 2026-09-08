"""Pydantic schemas for RAG knowledge base + review workflow (NS-39)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field

SystemKind = Literal["ziwei", "bazi"]
ReviewStatus = Literal["approved", "pending", "rejected"]


class KnowledgeChunkOut(BaseModel):
    id: str
    system: SystemKind
    text_zh: str
    text_en: str = ""
    star: str | None = None
    palace: str | None = None
    aspect: str | None = None
    shishen: str | None = None
    tags: list[str] = Field(default_factory=list)
    review_status: ReviewStatus = "pending"
    reviewer_note: str = ""


class SubmitChunkRequest(BaseModel):
    system: SystemKind
    text_zh: str = Field(min_length=1)
    text_en: str = ""
    star: str | None = None
    palace: str | None = None
    aspect: str | None = None
    shishen: str | None = None
    tags: list[str] = Field(default_factory=list)
    chunk_id: str | None = None


class ReviewDecisionRequest(BaseModel):
    reviewer_note: str = ""


class RetrieveRequest(BaseModel):
    query_kind: Literal["star", "palace", "daily"] = "star"
    star_name_zh: str | None = None
    palace_name_zh: str | None = None
    shishen: str | None = None
    sihua_kind_zh: str | None = None
    stars_summary: str | None = None
    locale: str = "zh-TW"
    top_k: int = Field(default=3, ge=1, le=10)


class RetrievedChunkOut(BaseModel):
    id: str
    score: float
    text_zh: str
    text_en: str
    key: str


class RetrieveResponse(BaseModel):
    backend: str
    rag_context: str
    chunks: list[RetrievedChunkOut]
