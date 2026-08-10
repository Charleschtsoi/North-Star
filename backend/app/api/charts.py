"""Chart generation HTTP API (NS-20)."""

from __future__ import annotations

from fastapi import APIRouter, HTTPException, status

from app.schemas.charts import ChartGenerateRequest, ChartGenerateResponse
from engine.bazi.chart import BirthInput, BaziChartError, CalendarKind, Gender
from engine.dual import DualChartError, generate_dual_chart

router = APIRouter(prefix="/charts", tags=["charts"])


@router.post(
    "/generate",
    response_model=ChartGenerateResponse,
    response_model_by_alias=True,
    summary="Generate unified 八字 + 紫微 chart",
)
def generate_chart(body: ChartGenerateRequest) -> dict:
    """Ephemeral dual-chart cast — no auth / DB required for TestFlight v0."""
    try:
        birth = BirthInput(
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
        payload = generate_dual_chart(
            birth, sihua_school=body.sihua_school
        )
    except (BaziChartError, DualChartError, ValueError) as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
    return payload
