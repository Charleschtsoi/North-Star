"""Explore conversational AI Q&A HTTP API (NS-44).

POST /ai/qa — ask a chart-grounded question (free limited / premium unlimited).
GET  /ai/qa/quota — inspect remaining free daily allowance.
"""

from __future__ import annotations

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status

from app.ai.qa import (
    ChartFacts,
    QARateLimitExceeded,
    answer_question,
)
from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.qa import (
    ChartFactsPayload,
    CitationPayload,
    QAQuotaResponse,
    QARequest,
    QAResponse,
)
from app.services.entitlements import (
    MemoryEntitlementRepository,
    get_entitlement_repo,
)
from app.services.qa_rate_limit import get_qa_rate_limiter

router = APIRouter(prefix="/ai", tags=["ai"])


def _facts_from_payload(payload: ChartFactsPayload) -> ChartFacts:
    return ChartFacts(
        day_master=payload.day_master,
        pillars_summary=payload.pillars_summary,
        shishen=payload.shishen,
        ming_gong_stars=payload.ming_gong_stars,
        palace_focus=payload.palace_focus,
        star_focus=payload.star_focus,
        dual_identity=payload.dual_identity,
    )


def _quota_response(quota) -> QAQuotaResponse:
    return QAQuotaResponse(
        is_premium=quota.is_premium,
        limit=quota.limit,
        used=quota.used,
        remaining=quota.remaining,
        resets_on=quota.resets_on,
    )


@router.get(
    "/qa/quota",
    response_model=QAQuotaResponse,
    summary="Inspect Explore AI Q&A daily quota",
)
def qa_quota(
    user: Annotated[AuthUser, Depends(require_user)],
    entitlements: Annotated[
        MemoryEntitlementRepository, Depends(get_entitlement_repo)
    ],
) -> QAQuotaResponse:
    """Return free-tier remaining questions (premium → unlimited)."""
    snap = entitlements.snapshot(user.id)
    quota = get_qa_rate_limiter().quota(user.id, is_premium=snap.is_premium)
    return _quota_response(quota)


@router.post(
    "/qa",
    response_model=QAResponse,
    summary="Explore conversational AI Q&A about the user's dual chart",
    description=(
        "Answer a question citing 八字 and/or 紫微 chart facts, grounded in RAG, "
        "with safety moderation. Free: limited daily; Premium (deep_ai): unlimited."
    ),
)
def ask_qa(
    body: QARequest,
    user: Annotated[AuthUser, Depends(require_user)],
    entitlements: Annotated[
        MemoryEntitlementRepository, Depends(get_entitlement_repo)
    ],
) -> QAResponse:
    """Run one Explore chat turn."""
    snap = entitlements.snapshot(user.id)
    facts = _facts_from_payload(body.chart_facts)
    try:
        result = answer_question(
            user_id=user.id,
            question=body.question.strip(),
            facts=facts,
            is_premium=snap.is_premium,
            locale=body.locale,
            conversation_id=body.conversation_id,
        )
    except QARateLimitExceeded as exc:
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail={
                "code": "free_qa_limit",
                "message": "今日免費提問次數已用完，升級星命版可無限提問。",
                "quota": _quota_response(exc.quota).model_dump(),
                "feature": "deep_ai",
            },
        ) from exc

    primary = result.primary(body.locale)
    marker = "## Chart facts"
    if marker in result.prompt:
        start = result.prompt.index(marker)
        excerpt = result.prompt[start : start + 520]
    else:
        excerpt = result.prompt[:520]

    return QAResponse(
        answer=primary,
        answer_zh=result.answer_zh,
        answer_en=result.answer_en,
        citations=[CitationPayload(**c.to_dict()) for c in result.citations],
        systems_cited=list(result.systems_cited),
        rag_chunk_ids=list(result.rag_chunk_ids),
        safety_passed=result.safety_passed,
        grounded=result.grounded,
        quota=_quota_response(result.quota),
        prompt_excerpt=excerpt,
        conversation_id=result.conversation_id,
    )
