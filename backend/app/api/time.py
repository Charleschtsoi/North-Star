"""True Solar Time HTTP API — POST /api/v1/time/solar-convert (NS-53).

Shared calendar module inside the existing FastAPI process (not a
separate microservice). Reused conceptually by 八字 / 紫微 chart prelude
via ``engine.calendar.true_solar``.
"""

from __future__ import annotations

from fastapi import APIRouter, HTTPException, status

from app.schemas.time import SolarConvertRequest, SolarConvertResponse
from engine.calendar.true_solar import SolarConvertError, convert_true_solar

# Product / Notion architecture path: /api/v1/time/solar-convert
router = APIRouter(prefix="/api/v1/time", tags=["time"])


@router.post(
    "/solar-convert",
    response_model=SolarConvertResponse,
    summary="Convert civil time to 真太陽時 (True Solar Time)",
    description=(
        "Accepts civil datetime + IANA timezone + lat/lng. Applies longitude "
        "offset (經度改正) and Equation of Time (均時差). Returns exact TST "
        "ISO datetime, offset minutes, and whether 時辰 changed. "
        "Deterministic library lives in-process — no separate deployable service."
    ),
    responses={
        200: {"description": "True solar conversion with 時辰 change flag"},
        422: {"description": "Invalid coordinates, timezone, or civil datetime"},
    },
)
def solar_convert(body: SolarConvertRequest) -> SolarConvertResponse:
    """POST /api/v1/time/solar-convert — 真太陽時 converter."""
    try:
        result = convert_true_solar(
            body.civil_datetime,
            latitude=body.latitude,
            longitude=body.longitude,
            timezone_name=body.timezone,
        )
    except SolarConvertError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc

    return SolarConvertResponse(**result.to_dict())
