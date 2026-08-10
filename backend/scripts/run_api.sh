#!/usr/bin/env bash
# Run NorthStar API locally (chart generation + health).
set -euo pipefail
cd "$(dirname "$0")/.."
export PYTHONPATH="${PYTHONPATH:-}:$(pwd)"
export APP_ENV="${APP_ENV:-dev}"
export API_HOST="${API_HOST:-0.0.0.0}"
export API_PORT="${API_PORT:-8000}"

if [[ -f ../config/env.dev ]]; then
  set -a
  # shellcheck disable=SC1091
  source ../config/env.dev
  set +a
fi

if [[ -d .venv ]]; then
  # shellcheck disable=SC1091
  source .venv/bin/activate
fi

exec uvicorn app.main:app --host "$API_HOST" --port "$API_PORT" --reload
