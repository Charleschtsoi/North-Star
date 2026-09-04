"""Redis cache for precomputed daily readings (NS-33).

Key = ``ns:daily_reading:v1:{user_id}:{YYYY-MM-DD}:{category}``.
Falls back to an in-process dict when Redis is unreachable so local
dev / CI still exercise the cache contract (same pattern as chart_cache).
"""

from __future__ import annotations

import json
import logging
import threading
from datetime import date
from typing import Any, Protocol
from uuid import UUID

logger = logging.getLogger(__name__)

DEFAULT_TTL_SECONDS = 60 * 60 * 36  # warm until mid next day
CACHE_KEY_PREFIX = "ns:daily_reading:v1:"


class DailyReadingCacheBackend(Protocol):
    """Minimal get/set interface for daily reading JSON blobs."""

    def get(self, key: str) -> str | None: ...

    def set(self, key: str, value: str, ttl_seconds: int) -> None: ...


class MemoryDailyReadingCache:
    """Thread-safe in-process cache (tests + Redis-down fallback)."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._store: dict[str, str] = {}

    def get(self, key: str) -> str | None:
        with self._lock:
            return self._store.get(key)

    def set(self, key: str, value: str, ttl_seconds: int) -> None:
        del ttl_seconds
        with self._lock:
            self._store[key] = value

    def clear(self) -> None:
        with self._lock:
            self._store.clear()


class RedisDailyReadingCache:
    """Redis string cache for serialized daily reading payloads."""

    def __init__(self, url: str, *, socket_timeout: float = 0.5) -> None:
        import redis

        self._client = redis.Redis.from_url(
            url,
            decode_responses=True,
            socket_connect_timeout=socket_timeout,
            socket_timeout=socket_timeout,
        )

    def get(self, key: str) -> str | None:
        value = self._client.get(key)
        return value if isinstance(value, str) else None

    def set(self, key: str, value: str, ttl_seconds: int) -> None:
        self._client.set(key, value, ex=ttl_seconds)

    def ping(self) -> bool:
        return bool(self._client.ping())


_backend: DailyReadingCacheBackend | None = None
_backend_lock = threading.Lock()
_memory_fallback = MemoryDailyReadingCache()


def reset_daily_reading_cache() -> None:
    """Drop the process-wide backend — used by tests when flipping settings."""
    global _backend
    with _backend_lock:
        _backend = None
        _memory_fallback.clear()


def _try_redis(url: str) -> DailyReadingCacheBackend | None:
    try:
        cache = RedisDailyReadingCache(url)
        cache.ping()
        return cache
    except Exception as exc:  # noqa: BLE001 — any Redis failure → memory
        logger.warning("Redis daily reading cache unavailable (%s); using memory", exc)
        return None


def get_daily_reading_cache() -> DailyReadingCacheBackend:
    """Return the shared daily reading cache (Redis when reachable, else memory)."""
    global _backend
    with _backend_lock:
        if _backend is not None:
            return _backend
        from app.config import get_settings

        redis_url = get_settings().redis_url
        _backend = _try_redis(redis_url) or _memory_fallback
        return _backend


def set_daily_reading_cache_for_tests(backend: DailyReadingCacheBackend | None) -> None:
    """Inject a backend for unit tests (``None`` restores lazy init)."""
    global _backend
    with _backend_lock:
        _backend = backend
        if backend is None:
            _memory_fallback.clear()


def daily_reading_cache_key(
    user_id: UUID | str,
    reading_date: date,
    *,
    category: str = "general",
) -> str:
    """Stable Redis key for one user + calendar date + category."""
    return f"{CACHE_KEY_PREFIX}{user_id}:{reading_date.isoformat()}:{category}"


def get_cached_daily_reading(
    user_id: UUID | str,
    reading_date: date,
    *,
    category: str = "general",
) -> dict[str, Any] | None:
    """Return a previously cached daily reading payload, or ``None``."""
    key = daily_reading_cache_key(user_id, reading_date, category=category)
    raw = get_daily_reading_cache().get(key)
    if not raw:
        return None
    try:
        data = json.loads(raw)
    except json.JSONDecodeError:
        logger.warning("Corrupt daily reading cache entry for %s", key)
        return None
    return data if isinstance(data, dict) else None


def set_cached_daily_reading(
    user_id: UUID | str,
    reading_date: date,
    payload: dict[str, Any],
    *,
    category: str = "general",
    ttl_seconds: int = DEFAULT_TTL_SECONDS,
) -> None:
    """Store a daily reading payload under the normalized cache key."""
    key = daily_reading_cache_key(user_id, reading_date, category=category)
    get_daily_reading_cache().set(
        key, json.dumps(payload, ensure_ascii=False), ttl_seconds
    )
