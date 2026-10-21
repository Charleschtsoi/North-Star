"""Redis cache for unified dual-chart payloads (NS-20).

Cache key = normalized birth inputs + 四化 school settings.
Falls back to an in-process dict when Redis is unreachable so local
dev / CI still exercise the cache contract.
"""

from __future__ import annotations

import hashlib
import json
import logging
import threading
from typing import Any, Protocol

from engine.bazi.chart import BirthInput

logger = logging.getLogger(__name__)

# Natal charts are deterministic for a given key — keep warm for a week.
DEFAULT_TTL_SECONDS = 60 * 60 * 24 * 7
CACHE_KEY_PREFIX = "ns:chart:v1:"


class ChartCacheBackend(Protocol):
    """Minimal get/set interface used by the chart generate path."""

    def get(self, key: str) -> str | None: ...

    def set(self, key: str, value: str, ttl_seconds: int) -> None: ...


class MemoryChartCache:
    """Thread-safe in-process cache (tests + Redis-down fallback)."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._store: dict[str, str] = {}

    def get(self, key: str) -> str | None:
        with self._lock:
            return self._store.get(key)

    def set(self, key: str, value: str, ttl_seconds: int) -> None:
        # TTL ignored in-memory — process lifetime is enough for tests.
        del ttl_seconds
        with self._lock:
            self._store[key] = value

    def clear(self) -> None:
        with self._lock:
            self._store.clear()


class RedisChartCache:
    """Redis string cache for serialized dual-chart JSON."""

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


_backend: ChartCacheBackend | None = None
_backend_lock = threading.Lock()
_memory_fallback = MemoryChartCache()


def reset_chart_cache() -> None:
    """Drop the process-wide backend — used by tests when flipping settings."""
    global _backend
    with _backend_lock:
        _backend = None
        _memory_fallback.clear()


def _try_redis(url: str) -> ChartCacheBackend | None:
    """Connect to Redis when a real URL is set; else skip (Fly Tier 1)."""
    normalized = (url or "").strip()
    if not normalized or normalized.lower() in {"memory", "none", "disabled"}:
        return None
    try:
        cache = RedisChartCache(normalized)
        cache.ping()
        return cache
    except Exception as exc:  # noqa: BLE001 — any Redis failure → memory
        logger.warning("Redis chart cache unavailable (%s); using memory", exc)
        return None


def get_chart_cache() -> ChartCacheBackend:
    """Return the shared chart cache (Redis when reachable, else memory)."""
    global _backend
    with _backend_lock:
        if _backend is not None:
            return _backend
        from app.config import get_settings

        redis_url = get_settings().redis_url
        _backend = _try_redis(redis_url) or _memory_fallback
        return _backend


def set_chart_cache_for_tests(backend: ChartCacheBackend | None) -> None:
    """Inject a backend for unit tests (``None`` restores lazy init)."""
    global _backend
    with _backend_lock:
        _backend = backend
        if backend is None:
            _memory_fallback.clear()


def _custom_table_fingerprint(
    sihua_custom_table: dict[str, Any] | None,
) -> str | None:
    """Stable fingerprint for custom 四化 maps in the cache key (NS-48)."""
    if not sihua_custom_table:
        return None
    canonical = json.dumps(
        sihua_custom_table, sort_keys=True, separators=(",", ":"), ensure_ascii=False
    )
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()[:16]


def normalize_birth_cache_parts(
    birth: BirthInput,
    *,
    sihua_school: str,
    sihua_custom_table: dict[str, Any] | None = None,
) -> dict[str, Any]:
    """Stable, rounded fields that uniquely identify a dual-chart cast."""
    parts: dict[str, Any] = {
        "calendar": birth.calendar.value
        if hasattr(birth.calendar, "value")
        else str(birth.calendar),
        "year": birth.year,
        "month": birth.month,
        "day": birth.day,
        "hour": birth.hour,
        "minute": birth.minute,
        "gender": birth.gender.value
        if hasattr(birth.gender, "value")
        else str(birth.gender),
        "latitude": round(float(birth.latitude), 4),
        "longitude": round(float(birth.longitude), 4),
        "timezone_name": birth.timezone_name.strip(),
        "is_leap": bool(birth.is_leap),
        "zi_policy": birth.zi_policy,
        "sihua_school": sihua_school,
    }
    fingerprint = _custom_table_fingerprint(sihua_custom_table)
    if fingerprint is not None:
        parts["sihua_custom_fp"] = fingerprint
    return parts


def chart_cache_key(
    birth: BirthInput,
    *,
    sihua_school: str,
    sihua_custom_table: dict[str, Any] | None = None,
) -> str:
    """SHA-256 key from normalized birth inputs + 四化 school settings."""
    payload = normalize_birth_cache_parts(
        birth,
        sihua_school=sihua_school,
        sihua_custom_table=sihua_custom_table,
    )
    canonical = json.dumps(payload, sort_keys=True, separators=(",", ":"))
    digest = hashlib.sha256(canonical.encode("utf-8")).hexdigest()
    return f"{CACHE_KEY_PREFIX}{digest}"


def get_cached_chart(
    birth: BirthInput,
    *,
    sihua_school: str,
    sihua_custom_table: dict[str, Any] | None = None,
) -> dict[str, Any] | None:
    """Return a previously cached dual-chart payload, or ``None``."""
    key = chart_cache_key(
        birth,
        sihua_school=sihua_school,
        sihua_custom_table=sihua_custom_table,
    )
    raw = get_chart_cache().get(key)
    if not raw:
        return None
    try:
        data = json.loads(raw)
    except json.JSONDecodeError:
        logger.warning("Corrupt chart cache entry for %s", key)
        return None
    if not isinstance(data, dict):
        return None
    return data


def set_cached_chart(
    birth: BirthInput,
    *,
    sihua_school: str,
    payload: dict[str, Any],
    ttl_seconds: int = DEFAULT_TTL_SECONDS,
    sihua_custom_table: dict[str, Any] | None = None,
) -> None:
    """Store a dual-chart payload under the normalized cache key."""
    key = chart_cache_key(
        birth,
        sihua_school=sihua_school,
        sihua_custom_table=sihua_custom_table,
    )
    get_chart_cache().set(key, json.dumps(payload, ensure_ascii=False), ttl_seconds)
