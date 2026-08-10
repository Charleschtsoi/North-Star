#!/usr/bin/env bash
# Generate NorthStar.xcodeproj from project.yml (requires XcodeGen on macOS).
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "XcodeGen is required. Install with: brew install xcodegen"
  exit 1
fi

if [[ ! -f project.yml ]]; then
  echo "error: project.yml not found in $(pwd)" >&2
  exit 1
fi

xcodegen generate
echo "Generated NorthStar.xcodeproj — open with: open NorthStar.xcodeproj"
