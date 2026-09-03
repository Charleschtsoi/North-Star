from fastapi import APIRouter

from app.api import auth, charts, daily, health

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(charts.router)
api_router.include_router(daily.router)
