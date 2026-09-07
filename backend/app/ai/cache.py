"""In-memory / Redis cache for repeated AI interpretations (NS-38)."""

from __future__ import annotations

import hashlib
import json
import logging
import threading
from typing import Any, Protocol

logger = logging.getLogger(__name__)

DEFAULT_TTL_SECONDS = 60 * 60 * 24 * 7
CACHE_KEY_PREFIX = "ns:ai:interpret:v1:"


class InterpretationCacheBackend(Protocol):
    def get(self, key: str) -> str | None: ...

    def set(self, key: str, value: str, ttl_seconds: int) -> None: ...


class MemoryInterpretationCache:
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


class RedisInterpretationCache:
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


_backend: InterpretationCacheBackend | None = None
_backend_lock = threading.Lock()
_memory = MemoryInterpretationCache()


def get_interpretation_cache() -> InterpretationCacheBackend:
    """Prefer Redis when configured; otherwise in-process memory."""
    global _backend
    with _backend_lock:
        if _backend is not None:
            return _backend
        try:
            from app.config import get_settings

            settings = get_settings()
            redis_url = getattr(settings, "redis_url", None) or ""
            if redis_url:
                try:
                    remote = RedisInterpretationCache(redis_url)
                    remote.set(f"{CACHE_KEY_PREFIX}ping", "1", ttl_seconds=5)
                    _backend = remote
                    return _backend
                except Exception:  # noqa: BLE001 — fall back silently
                    logger.info("AI interpretation cache: Redis unavailable, using memory")
        except Exception:  # noqa: BLE001
            pass
        _backend = _memory
        return _backend


def reset_interpretation_cache() -> None:
    """Clear memory cache and drop backend handle (tests)."""
    global _backend
    with _backend_lock:
        _memory.clear()
        _backend = None


def cache_key_for(payload: dict[str, Any]) -> str:
    """Stable hash key for repeated identical interpretation requests."""
    normalized = json.dumps(payload, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    digest = hashlib.sha256(normalized.encode("utf-8")).hexdigest()[:32]
    return f"{CACHE_KEY_PREFIX}{digest}"
