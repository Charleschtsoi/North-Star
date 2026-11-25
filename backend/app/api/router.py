from fastapi import APIRouter

from app.api import (
    auth,
    chart_qa,
    charts,
    cross_analysis,
    daily,
    entitlements,
    friendships,
    glossary,
    health,
    interpretation,
    profile,
    push,
    qa,
    rag,
    share,
    time,
)

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(charts.router)
api_router.include_router(daily.router)
api_router.include_router(push.router)
api_router.include_router(profile.router)
api_router.include_router(interpretation.router)
api_router.include_router(qa.router)
api_router.include_router(chart_qa.router)
api_router.include_router(cross_analysis.router)
api_router.include_router(rag.router)
api_router.include_router(friendships.router)
api_router.include_router(entitlements.router)
api_router.include_router(share.router)
api_router.include_router(glossary.router)
api_router.include_router(time.router)
