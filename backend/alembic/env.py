"""Alembic environment for 北辰 migrations.

Staging apply (NS-03):
  export APP_ENV=staging
  # DATABASE_URL injected from AWS Secrets Manager / ECS task env
  cd backend && alembic upgrade head
"""

from __future__ import annotations

import os
from logging.config import fileConfig

from alembic import context
from sqlalchemy import engine_from_config, pool

from app.config import get_settings
from app.models import Base

# Import all models so metadata is complete before autogenerate / upgrade.
from app.models import (  # noqa: F401
    Chart,
    CompatibilityReport,
    DailyReading,
    Friendship,
    User,
)

config = context.config

if config.config_file_name is not None:
    fileConfig(config.config_file_name)

target_metadata = Base.metadata


def _database_url() -> str:
    """Resolve sync SQLAlchemy URL for Alembic (psycopg).

    Settings may use ``postgresql+asyncpg://`` for the API; Alembic needs a
    sync driver. We rewrite asyncpg → psycopg (v3) when present.
    """
    override = os.getenv("DATABASE_URL") or os.getenv("SQLALCHEMY_URL")
    url = override or get_settings().database_url
    if url.startswith("postgresql+asyncpg://"):
        return "postgresql+psycopg://" + url.removeprefix("postgresql+asyncpg://")
    if url.startswith("postgres://"):
        return "postgresql+psycopg://" + url.removeprefix("postgres://")
    if url.startswith("postgresql://"):
        return "postgresql+psycopg://" + url.removeprefix("postgresql://")
    return url


def run_migrations_offline() -> None:
    """Generate SQL without a live DB connection (CI / review)."""
    url = _database_url()
    context.configure(
        url=url,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
        compare_type=True,
    )

    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    """Run migrations against a live database (local compose / staging RDS)."""
    configuration = config.get_section(config.config_ini_section) or {}
    configuration["sqlalchemy.url"] = _database_url()
    connectable = engine_from_config(
        configuration,
        prefix="sqlalchemy.",
        poolclass=pool.NullPool,
    )

    with connectable.connect() as connection:
        context.configure(
            connection=connection,
            target_metadata=target_metadata,
            compare_type=True,
        )

        with context.begin_transaction():
            context.run_migrations()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
