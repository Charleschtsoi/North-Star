from fastapi import APIRouter

from app.api import charts, health

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(charts.router)
