"""AI interpretation HTTP API — star/palace cards (NS-38)."""

from __future__ import annotations

from fastapi import APIRouter, HTTPException, status

from app.ai.service import interpret_palace, interpret_star
from app.schemas.interpretation import InterpretationRequest, InterpretationResponse

router = APIRouter(prefix="/ai", tags=["ai"])


@router.post(
    "/interpret",
    response_model=InterpretationResponse,
    summary="AI interpretation card for a tapped star or palace",
    description=(
        "Render a Jinja2 prompt injecting star + palace + brightness + 四化, "
        "compose modern philosophical copy, run the safety filter, and cache repeats."
    ),
)
def interpret(body: InterpretationRequest) -> InterpretationResponse:
    """Return AI text for the chart bottom sheet."""
    if body.target == "star":
        if not body.star_name_zh:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="star_name_zh is required when target=star",
            )
        result = interpret_star(
            star_name_zh=body.star_name_zh,
            palace_name_zh=body.palace_name_zh,
            palace_branch_zh=body.palace_branch_zh,
            brightness_zh=body.brightness_zh,
            sihua_kind_zh=body.sihua_kind_zh,
            locale=body.locale,
        )
    else:
        result = interpret_palace(
            palace_name_zh=body.palace_name_zh,
            palace_branch_zh=body.palace_branch_zh,
            stars_summary=body.stars_summary,
            brightness_zh=body.brightness_zh,
            sihua_kind_zh=body.sihua_kind_zh,
            locale=body.locale,
        )

    primary = result.text_en if body.locale == "en" else result.text_zh
    # Prefer the chart-context section so clients/tests can verify injection.
    marker = "## Chart context"
    if marker in result.prompt:
        start = result.prompt.index(marker)
        excerpt = result.prompt[start : start + 480]
    else:
        excerpt = result.prompt[:480]
    return InterpretationResponse(
        target=result.target,
        text=primary,
        text_zh=result.text_zh,
        text_en=result.text_en,
        cached=result.cached,
        safety_passed=result.safety_passed,
        prompt_excerpt=excerpt,
    )
