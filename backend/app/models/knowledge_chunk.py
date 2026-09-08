"""ORM model for RAG knowledge chunks stored with pgvector (NS-39)."""

from __future__ import annotations

from typing import Any

from sqlalchemy import String, Text
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, TimestampMixin


class KnowledgeChunkRow(Base, TimestampMixin):
    """Curated 命理 interpretation fragment + embedding metadata.

    The ``embedding`` column is created as ``vector(64)`` in the Alembic
    migration (pgvector). SQLAlchemy maps it loosely as Text/JSON for
    environments without the pgvector dialect registered.
    """

    __tablename__ = "knowledge_chunks"

    id: Mapped[str] = mapped_column(String(128), primary_key=True)
    system: Mapped[str] = mapped_column(String(16), nullable=False, index=True)
    star: Mapped[str | None] = mapped_column(String(32), nullable=True)
    palace: Mapped[str | None] = mapped_column(String(32), nullable=True)
    aspect: Mapped[str | None] = mapped_column(String(32), nullable=True)
    shishen: Mapped[str | None] = mapped_column(String(32), nullable=True)
    tags: Mapped[list[Any] | None] = mapped_column(ARRAY(String), nullable=True)
    text_zh: Mapped[str] = mapped_column(Text, nullable=False)
    text_en: Mapped[str] = mapped_column(Text, nullable=False, default="")
    review_status: Mapped[str] = mapped_column(
        String(16), nullable=False, default="pending", index=True
    )
    reviewer_note: Mapped[str] = mapped_column(Text, nullable=False, default="")
    # Stored via raw SQL as vector(64); JSONB fallback for non-pgvector inspection.
    embedding_meta: Mapped[dict[str, Any] | None] = mapped_column(JSONB, nullable=True)
