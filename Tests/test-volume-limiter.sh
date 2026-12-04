#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p /private/tmp/codex
test_root="$(mktemp -d /private/tmp/codex/volume-limiter-tests.XXXXXX)"
trap 'rm -rf "$test_root"' EXIT
xcrun swiftc -swift-version 5 -module-cache-path "$test_root/ModuleCache" \
  "$project_root/SwiftNativeBrightness/Enums/PrefKey.swift" \
  "$project_root/SwiftNativeBrightness/Support/KeyboardStep.swift" \
  "$project_root/SwiftNativeBrightness/Support/VolumeLimiter.swift" \
  "$project_root/Tests/VolumeLimiterTests.swift" -o "$test_root/volume-limiter-tests"
"$test_root/volume-limiter-tests"
