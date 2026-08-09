#!/usr/bin/env bash
# Retry uploading an already-built IPA after App Store Connect network drops (-1005).
# If no IPA remains, falls back to a full beta build+upload.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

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

export BEICHEN_DEVELOPMENT_TEAM
export APP_STORE_CONNECT_API_KEY_ID
export APP_STORE_CONNECT_API_ISSUER_ID
export BETA_UPLOAD_RETRIES
export BETA_CHANGELOG="${BETA_CHANGELOG:-北辰 0.4.0 — offline 八字 daily (retry upload)}"

bundle config set --local path 'vendor/bundle'
bundle check >/dev/null 2>&1 || bundle install

# Prefer absolute path — Fastlane's cwd is ios/fastlane/.
CANDIDATES=(
  "${BETA_IPA:-}"
  "$ROOT/build/BeiChen.ipa"
  "$ROOT/build/BeiChen.ipa.ipa"
  "$ROOT/fastlane/build/BeiChen.ipa"
)

IPA=""
for candidate in "${CANDIDATES[@]}"; do
  [[ -n "$candidate" && -f "$candidate" ]] || continue
  IPA="$candidate"
  break
done

if [[ -z "$IPA" ]]; then
  # Last-ditch: newest *.ipa under ios/build
  if compgen -G "$ROOT/build/"*.ipa > /dev/null; then
    IPA="$(ls -t "$ROOT/build/"*.ipa | head -1)"
  fi
fi

if [[ -z "$IPA" || ! -f "$IPA" ]]; then
  echo "No existing IPA under $ROOT/build — running full beta build+upload…"
  exec ./scripts/push_testflight_0_4_0.sh
fi

echo "Re-uploading existing IPA: $IPA"
bundle exec fastlane upload_ipa ipa:"$IPA"
