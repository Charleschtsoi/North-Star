"""Core schema: users, charts, daily_readings, friendships, compatibility_reports.

Revision ID: 20260730_ns03
Revises:
Create Date: 2026-07-30

NS-03 — Tech Spec §5 data model. Staging apply: ``alembic upgrade head``.
"""

from __future__ import annotations

from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "20260730_ns03"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

birth_time_precision = sa.Enum(
    "exact",
    "shichen",
    "unknown",
    name="birth_time_precision",
)
friendship_status = sa.Enum(
    "pending",
    "accepted",
    name="friendship_status",
)


def upgrade() -> None:
    """Create core relational tables for dual 八字 + 紫微 product surface."""
    birth_time_precision.create(op.get_bind(), checkfirst=True)
    friendship_status.create(op.get_bind(), checkfirst=True)

    op.create_table(
        "users",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("email", sa.String(length=320), nullable=True),
        sa.Column("display_name", sa.String(length=120), nullable=True),
        sa.Column("birth_date", sa.Date(), nullable=True),
        sa.Column("birth_time", sa.Time(), nullable=True),
        sa.Column(
            "birth_time_precision",
            birth_time_precision,
            server_default="unknown",
            nullable=False,
        ),
        sa.Column("birth_city", sa.String(length=200), nullable=True),
        sa.Column("birth_lat", sa.Numeric(precision=9, scale=6), nullable=True),
        sa.Column("birth_lng", sa.Numeric(precision=9, scale=6), nullable=True),
        sa.Column("timezone_at_birth", sa.String(length=64), nullable=True),
        sa.Column("lunar_birth_date", sa.String(length=32), nullable=True),
        sa.Column("locale", sa.String(length=16), server_default="zh-TW", nullable=False),
        sa.Column("premium_until", sa.DateTime(timezone=True), nullable=True),
        sa.Column("apple_sub", sa.String(length=255), nullable=True),
        sa.Column("notes", sa.Text(), nullable=True),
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
        sa.PrimaryKeyConstraint("id", name=op.f("pk_users")),
        sa.UniqueConstraint("email", name=op.f("uq_users_email")),
        sa.UniqueConstraint("apple_sub", name=op.f("uq_users_apple_sub")),
    )

    op.create_table(
        "charts",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("chart_json", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("ming_gong_position", sa.Integer(), nullable=True),
        sa.Column("zi_wei_position", sa.Integer(), nullable=True),
        sa.Column("year_stem", sa.String(length=1), nullable=True),
        sa.Column("year_branch", sa.String(length=1), nullable=True),
        sa.Column(
            "sihua_school",
            sa.String(length=32),
            server_default="zhongzhou",
            nullable=False,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_charts_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_charts")),
    )
    op.create_index("ix_charts_user_id", "charts", ["user_id"], unique=False)

    op.create_table(
        "daily_readings",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("reading_date", sa.Date(), nullable=False),
        sa.Column(
            "transit_data",
            postgresql.JSONB(astext_type=sa.Text()),
            server_default=sa.text("'{}'::jsonb"),
            nullable=False,
        ),
        sa.Column("reading_text", sa.Text(), nullable=False),
        sa.Column(
            "reading_category",
            sa.String(length=32),
            server_default="general",
            nullable=False,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_daily_readings_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_daily_readings")),
        sa.UniqueConstraint(
            "user_id",
            "reading_date",
            "reading_category",
            name="uq_daily_readings_user_date_category",
        ),
    )
    op.create_index(
        "ix_daily_readings_user_id_reading_date",
        "daily_readings",
        ["user_id", "reading_date"],
        unique=False,
    )
    op.create_index(
        "ix_daily_readings_reading_date",
        "daily_readings",
        ["reading_date"],
        unique=False,
    )

    op.create_table(
        "friendships",
        sa.Column("user_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("friend_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column(
            "status",
            friendship_status,
            server_default="pending",
            nullable=False,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["friend_id"],
            ["users.id"],
            name=op.f("fk_friendships_friend_id_users"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_friendships_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("user_id", "friend_id", name=op.f("pk_friendships")),
        sa.UniqueConstraint("user_id", "friend_id", name="uq_friendships_user_friend"),
    )
    op.create_index("ix_friendships_user_id", "friendships", ["user_id"], unique=False)
    op.create_index("ix_friendships_friend_id", "friendships", ["friend_id"], unique=False)

    op.create_table(
        "compatibility_reports",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("user_a_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("user_b_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column(
            "compatibility_json",
            postgresql.JSONB(astext_type=sa.Text()),
            nullable=False,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["user_a_id"],
            ["users.id"],
            name=op.f("fk_compatibility_reports_user_a_id_users"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_b_id"],
            ["users.id"],
            name=op.f("fk_compatibility_reports_user_b_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_compatibility_reports")),
    )
    op.create_index(
        "ix_compatibility_reports_user_a_id",
        "compatibility_reports",
        ["user_a_id"],
        unique=False,
    )
    op.create_index(
        "ix_compatibility_reports_user_b_id",
        "compatibility_reports",
        ["user_b_id"],
        unique=False,
    )
    op.create_index(
        "ix_compatibility_reports_pair",
        "compatibility_reports",
        ["user_a_id", "user_b_id"],
        unique=False,
    )


def downgrade() -> None:
    """Drop core schema (destructive)."""
    op.drop_index("ix_compatibility_reports_pair", table_name="compatibility_reports")
    op.drop_index("ix_compatibility_reports_user_b_id", table_name="compatibility_reports")
    op.drop_index("ix_compatibility_reports_user_a_id", table_name="compatibility_reports")
    op.drop_table("compatibility_reports")

    op.drop_index("ix_friendships_friend_id", table_name="friendships")
    op.drop_index("ix_friendships_user_id", table_name="friendships")
    op.drop_table("friendships")

    op.drop_index("ix_daily_readings_reading_date", table_name="daily_readings")
    op.drop_index("ix_daily_readings_user_id_reading_date", table_name="daily_readings")
    op.drop_table("daily_readings")

    op.drop_index("ix_charts_user_id", table_name="charts")
    op.drop_table("charts")

    op.drop_table("users")

    friendship_status.drop(op.get_bind(), checkfirst=True)
    birth_time_precision.drop(op.get_bind(), checkfirst=True)
