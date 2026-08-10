# syntax=docker/dockerfile:1
# NorthStar FastAPI image — Fly.io (Tier 1) and later ECS/App Runner (NS-02).

FROM python:3.12-slim AS base

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    APP_HOME=/app

WORKDIR ${APP_HOME}

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --upgrade pip \
    && pip install -r requirements.txt

COPY app ./app
COPY engine ./engine
COPY alembic.ini ./alembic.ini
COPY alembic ./alembic

# Non-root user for Fargate
RUN useradd --create-home --uid 10001 appuser \
    && chown -R appuser:appuser ${APP_HOME}
USER appuser

ENV APP_ENV=staging \
    API_HOST=0.0.0.0 \
    API_PORT=8000 \
    PYTHONPATH=/app

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD curl -fsS "http://127.0.0.1:${API_PORT}/health" || exit 1

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
