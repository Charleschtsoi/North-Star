"""Finite Explore 「問問你的盤」 HTTP API (NS-120).

POST /ai/chart-qa — one chart-grounded turn (free 1/day · premium 5/day · max 3 turns).
GET  /ai/chart-qa/quota — inspect remaining daily allowance.
"""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status

from app.ai.chart_qa import (
    CLOSE_EN,
    CLOSE_ZH,
    ChartQAFacts,
    ChartQARateLimitExceeded,
    ChartQATurnExceeded,
    answer_chart_question,
)
from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.chart_qa import (
    ChartQACitationPayload,
    ChartQAFactsPayload,
    ChartQAQuotaResponse,
    ChartQARequest,
    ChartQAResponse,
)
from app.services.chart_qa_rate_limit import get_chart_qa_rate_limiter
from app.services.entitlements import (
    MemoryEntitlementRepository,
    get_entitlement_repo,
)

router = APIRouter(prefix="/ai", tags=["ai"])


def _facts_from_payload(payload: ChartQAFactsPayload) -> ChartQAFacts:
    return ChartQAFacts(
        day_master=payload.day_master,
        pillars_summary=payload.pillars_summary,
        shishen=payload.shishen,
        ming_gong_stars=payload.ming_gong_stars,
        palace_focus=payload.palace_focus,
        star_focus=payload.star_focus,
        dual_identity=payload.dual_identity,
    )


def _quota_response(quota) -> ChartQAQuotaResponse:
    return ChartQAQuotaResponse(
        is_premium=quota.is_premium,
        limit=quota.limit,
        used=quota.used,
        remaining=quota.remaining,
        resets_on=quota.resets_on,
    )


@router.get(
    "/chart-qa/quota",
    response_model=ChartQAQuotaResponse,
    summary="Inspect finite chart Q&A daily quota (NS-120)",
)
def chart_qa_quota(
    user: Annotated[AuthUser, Depends(require_user)],
    entitlements: Annotated[
        MemoryEntitlementRepository, Depends(get_entitlement_repo)
    ],
) -> ChartQAQuotaResponse:
    """Return remaining finite Q&A turns for today."""
    snap = entitlements.snapshot(user.id)
    quota = get_chart_qa_rate_limiter().quota(user.id, is_premium=snap.is_premium)
    return _quota_response(quota)


@router.post(
    "/chart-qa",
    response_model=ChartQAResponse,
    summary="Finite chart-grounded 「問問你的盤」 turn",
    description=(
        "Answer one follow-up citing natal 八字/紫微 facts. "
        "Max 3 turns per entry; free 1/day, premium 5/day; ≤120 words; "
        "offline canned path via prefer_offline."
    ),
)
def ask_chart_qa(
    body: ChartQARequest,
    user: Annotated[AuthUser, Depends(require_user)],
    entitlements: Annotated[
        MemoryEntitlementRepository, Depends(get_entitlement_repo)
    ],
) -> ChartQAResponse:
    """Run one finite chart Q&A turn."""
    snap = entitlements.snapshot(user.id)
    facts = _facts_from_payload(body.chart_facts)
    try:
        result = answer_chart_question(
            user_id=user.id,
            question=body.question.strip(),
            facts=facts,
            is_premium=snap.is_premium,
            entry_id=body.entry_id.strip(),
            turn_index=body.turn_index,
            locale=body.locale,
            context_key=body.context_key,
            prefer_offline=body.prefer_offline,
        )
    except ChartQATurnExceeded as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={
                "code": "chart_qa_turn_limit",
                "message": CLOSE_ZH,
                "message_en": CLOSE_EN,
                "turn_index": exc.turn_index,
            },
        ) from exc
    except ChartQARateLimitExceeded as exc:
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail={
                "code": "chart_qa_daily_limit",
                "message": "今日提問次數已用完，明天再來，或升級星命版多問幾次。",
                "quota": _quota_response(exc.quota).model_dump(),
                "feature": "deep_ai",
            },
        ) from exc

    primary = result.primary(body.locale)
    return ChartQAResponse(
        answer=primary,
        answer_zh=result.answer_zh,
        answer_en=result.answer_en,
        citations=[ChartQACitationPayload(**c.to_dict()) for c in result.citations],
        systems_cited=list(result.systems_cited),
        grounded=result.grounded,
        safety_passed=result.safety_passed,
        offline=result.offline,
        session_done=result.session_done,
        turns_remaining=result.turns_remaining,
        close_message_zh=result.close_message_zh,
        close_message_en=result.close_message_en,
        explore_lesson_hint=result.explore_lesson_hint,
        topic=result.topic,
        word_count=result.word_count,
        quota=_quota_response(result.quota),
        entry_id=result.entry_id,
        turn_index=result.turn_index,
    )
