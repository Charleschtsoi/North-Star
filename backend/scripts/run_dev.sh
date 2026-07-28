#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_NAME="${APP_ENV:-dev}"
EXAMPLE="$ROOT/config/env.${ENV_NAME}.example"
LOCAL="$ROOT/config/env.${ENV_NAME}"

if [[ ! -f "$LOCAL" && -f "$EXAMPLE" ]]; then
  cp "$EXAMPLE" "$LOCAL"
  echo "Created $LOCAL from example. Edit secrets as needed."
fi

export APP_ENV="$ENV_NAME"
cd "$ROOT/backend"

if [[ ! -d .venv ]]; then
  python3 -m venv .venv
  .venv/bin/pip install --upgrade pip
  .venv/bin/pip install -r requirements.txt -r requirements-dev.txt
fi

# shellcheck disable=SC1091
source .venv/bin/activate
exec uvicorn app.main:app --host "${API_HOST:-0.0.0.0}" --port "${API_PORT:-8000}" --reload
