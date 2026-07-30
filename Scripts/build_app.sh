#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
DEVELOPER_DIR="${DEVELOPER_DIR:-/Library/Developer/CommandLineTools}"
export DEVELOPER_DIR

OUTPUT="${1:-$REPO_ROOT/dist/MacPowerMenu.app}"
CONFIGURATION="${CONFIGURATION:-release}"

if [[ "$(basename "$OUTPUT")" != "MacPowerMenu.app" ]]; then
  echo "Output bundle must be named MacPowerMenu.app: $OUTPUT" >&2
  exit 2
fi

if [[ "${SKIP_TESTS:-0}" != "1" ]]; then
  "$SCRIPT_DIR/test.sh"
fi

swift build \
  --package-path "$REPO_ROOT" \
  --configuration "$CONFIGURATION" \
  --product MacPowerMenu

BIN_DIR="$(swift build \
  --package-path "$REPO_ROOT" \
  --configuration "$CONFIGURATION" \
  --show-bin-path)"
EXECUTABLE="$BIN_DIR/MacPowerMenu"

if [[ ! -x "$EXECUTABLE" ]]; then
  echo "Built executable not found: $EXECUTABLE" >&2
  exit 1
fi

OUTPUT_PARENT="$(dirname "$OUTPUT")"
mkdir -p "$OUTPUT_PARENT"
STAGING_ROOT="$(mktemp -d "$OUTPUT_PARENT/.MacPowerMenu.XXXXXX")"
trap 'rm -rf "$STAGING_ROOT"' EXIT

APP="$STAGING_ROOT/MacPowerMenu.app"
mkdir -p "$APP/Contents/MacOS"

cp "$EXECUTABLE" "$APP/Contents/MacOS/MacPowerMenu"
cp "$REPO_ROOT/Sources/MacPowerMenu/Info.plist" "$APP/Contents/Info.plist"
plutil -replace CFBundleExecutable -string MacPowerMenu "$APP/Contents/Info.plist"

codesign \
  --force \
  --options runtime \
  --sign - \
  "$APP"

plutil -lint "$APP/Contents/Info.plist"
codesign --verify --deep --strict --verbose=2 "$APP"

if [[ -e "$OUTPUT" ]]; then
  rm -rf "$OUTPUT"
fi

mv "$APP" "$OUTPUT"
trap - EXIT
rm -rf "$STAGING_ROOT"

echo "Built $OUTPUT"
