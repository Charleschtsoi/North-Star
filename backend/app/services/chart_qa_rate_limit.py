"""Daily rate limit for finite Explore 「問問你的盤」 (NS-120).

Distinct from NS-44 open chat quota:
- Free: 1 Q&A per UTC day
- Premium: 5 Q&A per UTC day
"""

from __future__ import annotations

import threading
from dataclasses import dataclass
from datetime import datetime, timezone
from uuid import UUID

FREE_CHART_QA_DAILY_LIMIT = 1
PREMIUM_CHART_QA_DAILY_LIMIT = 5


@dataclass(frozen=True, slots=True)
class ChartQAQuota:
    """Snapshot of remaining finite chart Q&A allowance."""

    is_premium: bool
    limit: int
    used: int
    remaining: int
    resets_on: str  # ISO date (UTC)


class MemoryChartQARateLimiter:
    """Thread-safe per-user daily counter (in-memory / test-friendly)."""

    def __init__(
        self,
        *,
        free_limit: int = FREE_CHART_QA_DAILY_LIMIT,
        premium_limit: int = PREMIUM_CHART_QA_DAILY_LIMIT,
    ) -> None:
        self._lock = threading.Lock()
        self._free_limit = free_limit
        self._premium_limit = premium_limit
        # user_id → (utc_date_iso, count)
        self._counts: dict[UUID, tuple[str, int]] = {}

    def clear(self) -> None:
        with self._lock:
            self._counts.clear()

    def _today(self, now: datetime | None = None) -> str:
        current = now or datetime.now(timezone.utc)
        if current.tzinfo is None:
            current = current.replace(tzinfo=timezone.utc)
        return current.astimezone(timezone.utc).date().isoformat()

    def _limit(self, *, is_premium: bool) -> int:
        return self._premium_limit if is_premium else self._free_limit

    def _used_unlocked(self, user_id: UUID, today: str) -> int:
        entry = self._counts.get(user_id)
        if entry is None or entry[0] != today:
            return 0
        return entry[1]

    def quota(
        self,
        user_id: UUID,
        *,
        is_premium: bool,
        now: datetime | None = None,
    ) -> ChartQAQuota:
        today = self._today(now)
        limit = self._limit(is_premium=is_premium)
        with self._lock:
            used = self._used_unlocked(user_id, today)
        return ChartQAQuota(
            is_premium=is_premium,
            limit=limit,
            used=used,
            remaining=max(0, limit - used),
            resets_on=today,
        )

    def allow(
        self,
        user_id: UUID,
        *,
        is_premium: bool,
        now: datetime | None = None,
    ) -> tuple[bool, ChartQAQuota]:
        q = self.quota(user_id, is_premium=is_premium, now=now)
        return q.remaining > 0, q

    def consume(
        self,
        user_id: UUID,
        *,
        is_premium: bool,
        now: datetime | None = None,
    ) -> ChartQAQuota:
        today = self._today(now)
        with self._lock:
            used = self._used_unlocked(user_id, today)
            self._counts[user_id] = (today, used + 1)
            used_after = self._used_unlocked(user_id, today)
        limit = self._limit(is_premium=is_premium)
        return ChartQAQuota(
            is_premium=is_premium,
            limit=limit,
            used=used_after,
            remaining=max(0, limit - used_after),
            resets_on=today,
        )


_limiter: MemoryChartQARateLimiter | None = None
_limiter_lock = threading.Lock()


def get_chart_qa_rate_limiter() -> MemoryChartQARateLimiter:
    global _limiter
    with _limiter_lock:
        if _limiter is None:
            _limiter = MemoryChartQARateLimiter()
        return _limiter


def reset_chart_qa_rate_limiter() -> None:
    """Test helper — drop the singleton limiter."""
    global _limiter
    with _limiter_lock:
        if _limiter is not None:
            _limiter.clear()
        _limiter = None


__all__ = [
    "FREE_CHART_QA_DAILY_LIMIT",
    "PREMIUM_CHART_QA_DAILY_LIMIT",
    "ChartQAQuota",
    "MemoryChartQARateLimiter",
    "get_chart_qa_rate_limiter",
    "reset_chart_qa_rate_limiter",
]
