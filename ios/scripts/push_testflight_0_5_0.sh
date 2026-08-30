#!/usr/bin/env bash
# Upload NorthStar 0.5.0 (legacy). Prefer ./scripts/push_testflight_0_5_1.sh on main.
# Run on a Mac with Xcode + Apple credentials (see ios/TESTFLIGHT.md).
set -euo pipefail
cd "$(dirname "$0")/.."

: "${BEICHEN_DEVELOPMENT_TEAM:=BKJ456P59V}"
: "${APP_STORE_CONNECT_API_KEY_ID:=KR4MQ2XVQW}"
: "${APP_STORE_CONNECT_API_ISSUER_ID:=1db5c36d-0f63-4200-bff9-d6e28c05580e}"

if [[ -z "${APP_STORE_CONNECT_API_KEY_CONTENT:-}" ]]; then
  if [[ -f "${HOME}/Downloads/AuthKey_KR4MQ2XVQW.p8" ]]; then
    export APP_STORE_CONNECT_API_KEY_CONTENT="$(cat "${HOME}/Downloads/AuthKey_KR4MQ2XVQW.p8")"
  else
    echo "Set APP_STORE_CONNECT_API_KEY_CONTENT or place AuthKey_KR4MQ2XVQW.p8 in ~/Downloads" >&2
    exit 1
  fi
fi

export BEICHEN_DEVELOPMENT_TEAM
export APP_STORE_CONNECT_API_KEY_ID
export APP_STORE_CONNECT_API_ISSUER_ID
export BETA_CHANGELOG="${BETA_CHANGELOG:-NorthStar 0.5.0 — 命盤 natal brief + 格局/喜用/神煞小注 (NS-12, NS-83–85); NorthStar branding}"

./scripts/beta_testflight.sh
