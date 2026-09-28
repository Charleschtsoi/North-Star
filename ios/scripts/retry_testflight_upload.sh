#!/usr/bin/env bash
# Retry TestFlight after a flaky upload.
#
# - If ASC already accepted the build (-19232 / "must be higher than …"),
#   the local IPA is stale → full beta rebuild with a new build number.
# - Only re-sends an existing IPA when FORCE_IPA_RETRY=1 (rare; network-only fail
#   before ASC registered the CFBundleVersion).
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
export BETA_CHANGELOG="${BETA_CHANGELOG:-NorthStar 0.6.0 — 命盤 八字/紫微, 每日, 合盤, Explore Q&A + 命理學堂, IG share, 四化派別, 星命版}"

# Default path after a -19232 duplicate-version error: rebuild with next build #.
if [[ "${FORCE_IPA_RETRY:-0}" != "1" ]]; then
  echo "Building a fresh IPA with the next TestFlight build number…"
  echo "(Set FORCE_IPA_RETRY=1 only if ASC never registered the previous CFBundleVersion.)"
  # Drop stale artifacts so we don't accidentally re-upload build ≤3.
  rm -f "$ROOT/build/NorthStar.ipa" "$ROOT/build/NorthStar.app.dSYM.zip" 2>/dev/null || true
  exec ./scripts/push_testflight_0_6_0.sh
fi

bundle config set --local path 'vendor/bundle'
bundle check >/dev/null 2>&1 || bundle install

CANDIDATES=(
  "${BETA_IPA:-}"
  "$ROOT/build/NorthStar.ipa"
  "$ROOT/fastlane/build/NorthStar.ipa"
)

IPA=""
for candidate in "${CANDIDATES[@]}"; do
  [[ -n "$candidate" && -f "$candidate" ]] || continue
  IPA="$candidate"
  break
done

if [[ -z "$IPA" || ! -f "$IPA" ]]; then
  echo "No IPA to force-retry — running full beta…"
  exec ./scripts/push_testflight_0_6_0.sh
fi

echo "FORCE_IPA_RETRY=1 — re-uploading $IPA"
bundle exec fastlane upload_ipa ipa:"$IPA"
