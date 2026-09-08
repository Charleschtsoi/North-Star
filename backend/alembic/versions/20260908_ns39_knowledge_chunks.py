"""Add knowledge_chunks table with pgvector embeddings (NS-39).

Revision ID: 20260908_ns39
Revises: 20260905_ns34
Create Date: 2026-09-08
"""

from __future__ import annotations

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "20260908_ns39"
down_revision: Union[str, None] = "20260905_ns34"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # pgvector extension — required for dense retrieval (Tech Spec §4.4).
    op.execute("CREATE EXTENSION IF NOT EXISTS vector")

    op.create_table(
        "knowledge_chunks",
        sa.Column("id", sa.String(length=128), primary_key=True, nullable=False),
        sa.Column("system", sa.String(length=16), nullable=False),
        sa.Column("star", sa.String(length=32), nullable=True),
        sa.Column("palace", sa.String(length=32), nullable=True),
        sa.Column("aspect", sa.String(length=32), nullable=True),
        sa.Column("shishen", sa.String(length=32), nullable=True),
        sa.Column("tags", postgresql.ARRAY(sa.String()), nullable=True),
        sa.Column("text_zh", sa.Text(), nullable=False),
        sa.Column("text_en", sa.Text(), nullable=False, server_default=""),
        sa.Column(
            "review_status",
            sa.String(length=16),
            nullable=False,
            server_default="pending",
        ),
        sa.Column("reviewer_note", sa.Text(), nullable=False, server_default=""),
        sa.Column("embedding_meta", postgresql.JSONB(astext_type=sa.Text()), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
    )
    # vector(64) matches app.ai.rag.embeddings.EMBEDDING_DIM
    op.execute(
        "ALTER TABLE knowledge_chunks ADD COLUMN embedding vector(64)"
    )
    op.create_index("ix_knowledge_chunks_system", "knowledge_chunks", ["system"])
    op.create_index(
        "ix_knowledge_chunks_review_status", "knowledge_chunks", ["review_status"]
    )
    op.create_index(
        "ix_knowledge_chunks_star_palace",
        "knowledge_chunks",
        ["star", "palace"],
    )
    op.create_index("ix_knowledge_chunks_shishen", "knowledge_chunks", ["shishen"])
    # ANN index (ivfflat/hnsw) should be added after corpus seed — empty-table
    # IVFFlat builds are unreliable across pgvector versions.


def downgrade() -> None:
    op.drop_index("ix_knowledge_chunks_shishen", table_name="knowledge_chunks")
    op.drop_index("ix_knowledge_chunks_star_palace", table_name="knowledge_chunks")
    op.drop_index("ix_knowledge_chunks_review_status", table_name="knowledge_chunks")
    op.drop_index("ix_knowledge_chunks_system", table_name="knowledge_chunks")
    op.drop_table("knowledge_chunks")
