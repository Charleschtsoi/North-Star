#!/usr/bin/env bash
# Retry uploading an already-built IPA after App Store Connect network drops (-1005).
# Does NOT rebuild — uses ios/build/BeiChen.ipa from the previous fastlane beta run.
set -euo pipefail
cd "$(dirname "$0")/.."

: "${BEICHEN_DEVELOPMENT_TEAM:=BKJ456P59V}"
: "${APP_STORE_CONNECT_API_KEY_ID:=KR4MQ2XVQW}"
: "${APP_STORE_CONNECT_API_ISSUER_ID:=1db5c36d-0f63-4200-bff9-d6e28c05580e}"
: "${BETA_UPLOAD_RETRIES:=5}"

if [[ -z "${APP_STORE_CONNECT_API_KEY_CONTENT:-}" ]]; then
  if [[ -f "${HOME}/Downloads/AuthKey_KR4MQ2XVQW.p8" ]]; then
    export APP_STORE_CONNECT_API_KEY_CONTENT="$(cat "${HOME}/Downloads/AuthKey_KR4MQ2XVQW.p8")"
  else
    echo "Set APP_STORE_CONNECT_API_KEY_CONTENT or place AuthKey_KR4MQ2XVQW.p8 in ~/Downloads" >&2
    exit 1
  fi
fi

IPA="${BETA_IPA:-build/BeiChen.ipa}"
if [[ ! -f "$IPA" ]]; then
  echo "error: IPA not found at $IPA" >&2
  echo "Re-run a full upload instead: ./scripts/push_testflight_0_4_0.sh" >&2
  exit 1
fi

export BEICHEN_DEVELOPMENT_TEAM
export APP_STORE_CONNECT_API_KEY_ID
export APP_STORE_CONNECT_API_ISSUER_ID
export BETA_UPLOAD_RETRIES
export BETA_CHANGELOG="${BETA_CHANGELOG:-北辰 0.4.0 — offline 八字 daily (retry upload)}"

bundle config set --local path 'vendor/bundle'
bundle check >/dev/null 2>&1 || bundle install
bundle exec fastlane upload_ipa ipa:"$IPA"
