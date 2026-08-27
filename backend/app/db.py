"""Database session helpers for auth + future protected routes (NS-04).

Auth can run against Postgres (production) or an in-memory user store (tests / local
without a database). Prefer injecting ``UserStore`` via FastAPI ``Depends``.
"""

from __future__ import annotations

from collections.abc import Iterator
from contextlib import contextmanager
from functools import lru_cache
from typing import Any

from sqlalchemy import create_engine
from sqlalchemy.engine import Engine
from sqlalchemy.orm import Session, sessionmaker

from app.config import get_settings


def to_sync_database_url(url: str) -> str:
    """Convert async SQLAlchemy URLs to sync drivers for session-based auth."""
    if url.startswith("postgresql+asyncpg://"):
        return "postgresql+psycopg://" + url.removeprefix("postgresql+asyncpg://")
    return url


@lru_cache
def get_sync_engine() -> Engine | None:
    """Return a sync engine when persistence is enabled; else ``None`` (memory store)."""
    settings = get_settings()
    if not settings.auth_persist_db:
        return None
    url = to_sync_database_url(settings.database_url)
    return create_engine(url, pool_pre_ping=True)


@lru_cache
def get_session_factory() -> sessionmaker[Session] | None:
    engine = get_sync_engine()
    if engine is None:
        return None
    return sessionmaker(bind=engine, autoflush=False, autocommit=False, expire_on_commit=False)


@contextmanager
def session_scope() -> Iterator[Session]:
    """Yield a short-lived SQLAlchemy session (requires ``AUTH_PERSIST_DB=true``)."""
    factory = get_session_factory()
    if factory is None:
        raise RuntimeError("Database persistence is disabled (AUTH_PERSIST_DB=false).")
    session = factory()
    try:
        yield session
        session.commit()
    except Exception:
        session.rollback()
        raise
    finally:
        session.close()


def reset_db_caches() -> None:
    """Clear cached engines — used by tests when flipping settings."""
    get_sync_engine.cache_clear()
    get_session_factory.cache_clear()


def sqlalchemy_available() -> bool:
    return get_sync_engine() is not None


def ping_db() -> dict[str, Any]:
    """Lightweight readiness probe for ops / health extensions."""
    engine = get_sync_engine()
    if engine is None:
        return {"persist": False, "ok": True, "store": "memory"}
    with engine.connect() as conn:
        conn.exec_driver_sql("SELECT 1")
    return {"persist": True, "ok": True, "store": "sqlalchemy"}
