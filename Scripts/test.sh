#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
DEVELOPER_DIR="${DEVELOPER_DIR:-/Library/Developer/CommandLineTools}"
export DEVELOPER_DIR

SDK_ROOT="$(xcrun --sdk macosx --show-sdk-path)"
TEST_BINARY="$(mktemp /private/tmp/mac-power-core-tests.XXXXXX)"
trap 'rm -f "$TEST_BINARY"' EXIT

swiftc -sdk "$SDK_ROOT" \
  "$REPO_ROOT/Sources/MacPowerMenu/Models/Telemetry.swift" \
  "$REPO_ROOT/Sources/MacPowerMenu/Utilities/TelemetryConversions.swift" \
  "$REPO_ROOT/Sources/MacPowerMenu/Utilities/Formatting.swift" \
  "$REPO_ROOT/Sources/MacPowerMenu/Services/HistoryStore.swift" \
  "$REPO_ROOT/Scripts/CoreSelfTest.swift" \
  -o "$TEST_BINARY"

"$TEST_BINARY"
