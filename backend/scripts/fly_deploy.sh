#!/usr/bin/env bash
# Deploy NorthStar API to Fly.io from the monorepo backend/ (NS-79 Tier 1).
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v fly >/dev/null 2>&1 && ! command -v flyctl >/dev/null 2>&1; then
  echo "error: install flyctl — https://fly.io/docs/hands-on/install-flyctl/" >&2
  exit 1
fi

FLY_BIN="$(command -v fly || command -v flyctl)"
APP_NAME="${FLY_APP:-northstar-api}"
HEALTH_URL="https://${APP_NAME}.fly.dev/health"

echo "Deploying $APP_NAME from $(pwd)…"
"$FLY_BIN" deploy --app "$APP_NAME" --remote-only --config fly.toml "$@"

echo
echo "Waiting for health (cold start may take ~30–60s)…"
ok=0
for i in 1 2 3 4 5 6 7 8 9 10; do
  if curl -4 -fsS --connect-timeout 10 --max-time 30 "$HEALTH_URL" >/tmp/ns79-health.json 2>/dev/null; then
    ok=1
    break
  fi
  sleep 6
done

if [[ "$ok" -eq 1 ]]; then
  echo "Health OK:"
  cat /tmp/ns79-health.json
  echo
else
  echo "warning: $HEALTH_URL did not return 200 yet — check: $FLY_BIN status -a $APP_NAME" >&2
fi

echo
echo "iOS Staging/Release already point at https://${APP_NAME}.fly.dev (or api.northstar.app after certs)."
echo "Smoke chart: curl -4 -fsS -X POST https://${APP_NAME}.fly.dev/charts/generate -H 'Content-Type: application/json' -d '{...}'"
