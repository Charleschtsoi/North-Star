"""Chart generation HTTP API (NS-20) + 定盤輔助 (NS-23)."""

from __future__ import annotations

from fastapi import APIRouter, HTTPException, Response, status

from app.chart_cache import get_cached_chart, set_cached_chart
from app.schemas.charts import (
    ChartGenerateRequest,
    ChartGenerateResponse,
    DingpanAssistResponse,
)
from engine.bazi.chart import BirthInput, BaziChartError, CalendarKind, Gender
from engine.dual import DualChartError, generate_dual_chart
from engine.ziwei.dingpan import DingpanError, compare_adjacent_shichen

router = APIRouter(prefix="/charts", tags=["charts"])


def _birth_from_body(body: ChartGenerateRequest) -> BirthInput:
    return BirthInput(
        calendar=CalendarKind(body.calendar),
        year=body.year,
        month=body.month,
        day=body.day,
        hour=body.hour,
        minute=body.minute,
        gender=Gender(body.gender),
        latitude=body.latitude,
        longitude=body.longitude,
        timezone_name=body.timezone_name,
        is_leap=body.is_leap,
        zi_policy=body.zi_policy,
    )


@router.post(
    "/generate",
    response_model=ChartGenerateResponse,
    response_model_by_alias=True,
    summary="Generate unified 八字 + 紫微 chart",
    description=(
        "Cast and serialize both 八字 and 紫微 for one birth payload. "
        "Results are cached in Redis by normalized birth inputs + 四化 school. "
        "Latency targets (cached ≤50ms p95 / cold ≤500ms p95): "
        "see docs/api/charts_latency.md. "
        "Response header `X-Cache` is `HIT` or `MISS`."
    ),
    responses={
        200: {
            "description": "Dual-chart JSON (八字 + 紫微) with 日主 · 命宮主星 identity",
            "headers": {
                "X-Cache": {
                    "description": "HIT when served from Redis/memory cache; MISS on cold cast",
                    "schema": {"type": "string", "enum": ["HIT", "MISS"]},
                }
            },
        }
    },
)
def generate_chart(body: ChartGenerateRequest, response: Response) -> dict:
    """Ephemeral dual-chart cast — Redis-cached; no DB required for TestFlight v0."""
    try:
        birth = _birth_from_body(body)
        custom = body.sihua_custom_table
        cached = get_cached_chart(
            birth,
            sihua_school=body.sihua_school,
            sihua_custom_table=custom,
        )
        if cached is not None:
            response.headers["X-Cache"] = "HIT"
            return cached

        payload = generate_dual_chart(
            birth,
            sihua_school=body.sihua_school,
            sihua_custom_table=custom,
        )
        set_cached_chart(
            birth,
            sihua_school=body.sihua_school,
            payload=payload,
            sihua_custom_table=custom,
        )
        response.headers["X-Cache"] = "MISS"
    except (BaziChartError, DualChartError, ValueError) as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
    return payload


@router.post(
    "/dingpan",
    response_model=DingpanAssistResponse,
    response_model_by_alias=True,
    summary="定盤輔助 — compare adjacent 時辰 charts",
)
def dingpan_assist(body: ChartGenerateRequest) -> dict:
    """Return current + neighboring 時辰 summaries with 命宮 / star diffs."""
    try:
        birth = _birth_from_body(body)
        return compare_adjacent_shichen(
            birth, sihua_school=body.sihua_school
        )
    except (BaziChartError, DualChartError, DingpanError, ValueError) as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
