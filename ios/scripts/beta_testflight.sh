#!/usr/bin/env bash
# Local / CI helper: archive NorthStar and upload to TestFlight via Fastlane.
# Prerequisites: macOS + Xcode 16+, XcodeGen, Ruby gems (bundle install),
# and the secrets documented in ios/TESTFLIGHT.md.
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "error: TestFlight upload requires macOS + Xcode (this host is $(uname -s))." >&2
  exit 1
fi

: "${BEICHEN_DEVELOPMENT_TEAM:?Set BEICHEN_DEVELOPMENT_TEAM to your Apple Team ID}"
: "${APP_STORE_CONNECT_API_KEY_ID:?Missing APP_STORE_CONNECT_API_KEY_ID}"
: "${APP_STORE_CONNECT_API_ISSUER_ID:?Missing APP_STORE_CONNECT_API_ISSUER_ID}"
: "${APP_STORE_CONNECT_API_KEY_CONTENT:?Missing APP_STORE_CONNECT_API_KEY_CONTENT}"

if ! command -v bundle >/dev/null 2>&1; then
  echo "error: Ruby Bundler is required (gem install bundler)." >&2
  exit 1
fi

# Prefer project gems over the ancient system Ruby fastlane (/usr/local/bin).
bundle config set --local path 'vendor/bundle'
bundle check >/dev/null 2>&1 || bundle install
bundle exec fastlane beta "$@"
