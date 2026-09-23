"""Free-tier daily rate limit for Explore AI Q&A (NS-44).

Product Spec §6: free users get limited AI Q&A; premium is unlimited.
Default free quota: 3 questions per UTC calendar day.
"""

from __future__ import annotations

import threading
from dataclasses import dataclass
from datetime import date, datetime, timezone
from uuid import UUID

# Free tier daily cap (Product Spec §6 — limited Q&A before 星命版).
FREE_QA_DAILY_LIMIT = 3


@dataclass(frozen=True, slots=True)
class QAQuota:
    """Snapshot of remaining conversational Q&A allowance."""

    is_premium: bool
    limit: int | None  # None = unlimited
    used: int
    remaining: int | None  # None = unlimited
    resets_on: str  # ISO date (UTC) when free counter resets


class MemoryQARateLimiter:
    """Thread-safe per-user daily message counter (in-memory / test-friendly)."""

    def __init__(self, *, free_limit: int = FREE_QA_DAILY_LIMIT) -> None:
        self._lock = threading.Lock()
        self._free_limit = free_limit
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
    ) -> QAQuota:
        today = self._today(now)
        with self._lock:
            used = self._used_unlocked(user_id, today)
        if is_premium:
            return QAQuota(
                is_premium=True,
                limit=None,
                used=used,
                remaining=None,
                resets_on=today,
            )
        remaining = max(0, self._free_limit - used)
        return QAQuota(
            is_premium=False,
            limit=self._free_limit,
            used=used,
            remaining=remaining,
            resets_on=today,
        )

    def allow(
        self,
        user_id: UUID,
        *,
        is_premium: bool,
        now: datetime | None = None,
    ) -> tuple[bool, QAQuota]:
        """Return (allowed, quota_after_check) without incrementing."""
        q = self.quota(user_id, is_premium=is_premium, now=now)
        if is_premium:
            return True, q
        return (q.remaining or 0) > 0, q

    def consume(
        self,
        user_id: UUID,
        *,
        is_premium: bool,
        now: datetime | None = None,
    ) -> QAQuota:
        """Increment free-tier usage; premium is a no-op on the counter."""
        today = self._today(now)
        with self._lock:
            if not is_premium:
                used = self._used_unlocked(user_id, today)
                self._counts[user_id] = (today, used + 1)
            used_after = self._used_unlocked(user_id, today)
        if is_premium:
            return QAQuota(
                is_premium=True,
                limit=None,
                used=used_after,
                remaining=None,
                resets_on=today,
            )
        remaining = max(0, self._free_limit - used_after)
        return QAQuota(
            is_premium=False,
            limit=self._free_limit,
            used=used_after,
            remaining=remaining,
            resets_on=today,
        )


_limiter: MemoryQARateLimiter | None = None
_limiter_lock = threading.Lock()


def get_qa_rate_limiter() -> MemoryQARateLimiter:
    global _limiter
    with _limiter_lock:
        if _limiter is None:
            _limiter = MemoryQARateLimiter()
        return _limiter


def reset_qa_rate_limiter() -> None:
    """Test helper — drop the singleton limiter."""
    global _limiter
    with _limiter_lock:
        if _limiter is not None:
            _limiter.clear()
        _limiter = None


__all__ = [
    "FREE_QA_DAILY_LIMIT",
    "MemoryQARateLimiter",
    "QAQuota",
    "get_qa_rate_limiter",
    "reset_qa_rate_limiter",
]
