#!/usr/bin/env bash
# Deploy NorthStar API to Fly.io from the monorepo backend/.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v fly >/dev/null 2>&1 && ! command -v flyctl >/dev/null 2>&1; then
  echo "error: install flyctl — https://fly.io/docs/hands-on/install-flyctl/" >&2
  exit 1
fi

FLY_BIN="$(command -v fly || command -v flyctl)"
APP_NAME="${FLY_APP:-northstar-api}"

echo "Deploying $APP_NAME from $(pwd)…"
"$FLY_BIN" deploy --app "$APP_NAME" --remote-only "$@"

echo
echo "Health:"
curl -fsS "https://${APP_NAME}.fly.dev/health" || true
echo
echo "Next: set ios/Config/Release.xcconfig API_BASE_URL to https://${APP_NAME}.fly.dev (or api.northstar.app after certs)."
