#!/usr/bin/env bash
# Upload BeiChen 0.4.0 (Co-Star × 水墨 offline-first) to TestFlight.
# Run on a Mac with Xcode, after: git checkout cursor/mvp-usable-slice-8b1b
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
export BETA_CHANGELOG="${BETA_CHANGELOG:-北辰 0.4.0 — Co-Star × 水墨 offline 八字 daily suggestions (NS-72–76)}"

./scripts/beta_testflight.sh
