"""雙盤 cross-analysis HTTP API (NS-45 / Product Spec §2.3).

POST /ai/cross-analysis — premium-gated unified theme report
(財運/事業/感情/健康) with conflict detection.
"""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status

from app.ai.cross_analysis import (
    CrossAnalysisPremiumRequired,
    CrossChartContext,
    ThemeSignal,
    infer_polarity,
    run_cross_analysis,
)
from app.auth.deps import require_user
from app.auth.service import AuthUser
from app.schemas.cross_analysis import (
    CrossAnalysisRequest,
    CrossAnalysisResponse,
    ThemeReportPayload,
)
from app.services.entitlements import (
    MemoryEntitlementRepository,
    feature_allowed,
    get_entitlement_repo,
)

router = APIRouter(prefix="/ai", tags=["ai"])


def _signals_from_body(body: CrossAnalysisRequest) -> list[ThemeSignal] | None:
    if not body.themes:
        return None
    out: list[ThemeSignal] = []
    for t in body.themes:
        bp = t.bazi_polarity or infer_polarity(t.bazi_signal)
        zp = t.ziwei_polarity or infer_polarity(t.ziwei_signal)
        out.append(
            ThemeSignal(
                theme=t.theme,
                bazi_signal=t.bazi_signal.strip(),
                ziwei_signal=t.ziwei_signal.strip(),
                bazi_polarity=bp,
                ziwei_polarity=zp,
            )
        )
    return out


@router.post(
    "/cross-analysis",
    response_model=CrossAnalysisResponse,
    summary="雙盤 cross-analysis AI report (premium)",
    description=(
        "Side-by-side 八字×紫微 theme merge for 財運/事業/感情/健康. "
        "When systems diverge, both perspectives are returned. "
        "Requires premium feature ``cross_analysis``."
    ),
)
def post_cross_analysis(
    body: CrossAnalysisRequest,
    user: Annotated[AuthUser, Depends(require_user)],
    entitlements: Annotated[
        MemoryEntitlementRepository, Depends(get_entitlement_repo)
    ],
) -> CrossAnalysisResponse:
    """Run premium 雙盤 cross-analysis."""
    snap = entitlements.snapshot(user.id)
    if not feature_allowed("cross_analysis", is_premium=snap.is_premium):
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail={
                "code": "cross_analysis_premium_required",
                "message": "雙盤對讀為星命版功能，升級後可解鎖財運／事業／感情／健康整合報告。",
                "feature": "cross_analysis",
            },
        )

    ctx = CrossChartContext(
        day_master=body.day_master,
        pillars_summary=body.pillars_summary,
        shishen_summary=body.shishen_summary,
        day_master_strength=body.day_master_strength,
        wuxing_balance=body.wuxing_balance,
        ming_gong_stars=body.ming_gong_stars,
        cai_bo=body.cai_bo,
        guan_lu=body.guan_lu,
        fu_qi=body.fu_qi,
        ji_e=body.ji_e,
        dual_identity=body.dual_identity,
    )

    try:
        result = run_cross_analysis(
            user_id=user.id,
            ctx=ctx,
            signals=_signals_from_body(body),
            is_premium=snap.is_premium,
            locale=body.locale,
        )
    except CrossAnalysisPremiumRequired as exc:
        raise HTTPException(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            detail={
                "code": "cross_analysis_premium_required",
                "message": "雙盤對讀為星命版功能，升級後可解鎖財運／事業／感情／健康整合報告。",
                "feature": "cross_analysis",
            },
        ) from exc

    marker = "## Chart context"
    if marker in result.prompt:
        start = result.prompt.index(marker)
        excerpt = result.prompt[start : start + 520]
    else:
        excerpt = result.prompt[:520]

    return CrossAnalysisResponse(
        dual_identity=result.dual_identity,
        summary=result.primary_summary(body.locale),
        themes=[ThemeReportPayload(**t.to_dict()) for t in result.themes],
        shared_theme_labels=list(result.shared_theme_labels),
        diverged_themes=list(result.diverged_themes),
        systems_cited=list(result.systems_cited),
        rag_chunk_ids=list(result.rag_chunk_ids),
        safety_passed=result.safety_passed,
        grounded=result.grounded,
        prompt_excerpt=excerpt,
    )
