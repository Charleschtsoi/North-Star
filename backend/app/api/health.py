"""Health check endpoints for load balancers and local smoke tests."""

from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter

from app.config import get_settings

router = APIRouter(tags=["health"])


@router.get("/health")
def health() -> dict[str, object]:
    settings = get_settings()
    return {
        "status": "ok",
        "service": settings.app_name,
        "env": settings.app_env,
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "version": "0.1.0",
    }


@router.get("/ready")
def ready() -> dict[str, object]:
    """Readiness probe — extend with DB/Redis checks in NS-02+."""
    return {"status": "ready"}
