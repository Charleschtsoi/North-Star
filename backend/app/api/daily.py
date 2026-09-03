"""Daily fortune HTTP API (NS-32)."""

from __future__ import annotations

from datetime import date

from fastapi import APIRouter, HTTPException, status

from app.schemas.daily import DailyFortuneRequest, DailyFortuneResponse
from engine.bazi.chart import BirthInput, BaziChartError, CalendarKind, Gender
from engine.daily.transit import (
    DailyTransitError,
    compute_daily_transit,
    serialize_daily_transit,
)

router = APIRouter(prefix="/daily", tags=["daily"])


def _birth_from_body(body: DailyFortuneRequest) -> BirthInput:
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
    "/fortune",
    response_model=DailyFortuneResponse,
    response_model_by_alias=True,
    summary="Unified daily fortune — 八字流日 + 紫微流日",
    description=(
        "Compute today's unified daily fortune merging 八字 day-pillar "
        "十神 interaction with 紫微 流日宮 palace overlay. Returns four "
        "category scores (事業/財運/感情/健康), 宜忌, and a Co-Star-style "
        "one-liner."
    ),
)
def daily_fortune(body: DailyFortuneRequest) -> dict:
    """Unified daily fortune endpoint."""
    try:
        birth = _birth_from_body(body)
        target: date | None = None
        if body.transit_date:
            target = date.fromisoformat(body.transit_date)
        result = compute_daily_transit(
            birth, target, sihua_school=body.sihua_school
        )
        return serialize_daily_transit(result)
    except (BaziChartError, DailyTransitError, ValueError) as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
