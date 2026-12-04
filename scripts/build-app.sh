#!/usr/bin/env bash
# Builds "Wind-down.app" into ./build.
#
#   scripts/build-app.sh                       # ad-hoc signed, for your own Mac
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" scripts/build-app.sh
#                                              # signed for sharing (then notarize)
#
# Any arguments are passed on to `swift build`. The Homebrew formula passes --disable-sandbox,
# since SwiftPM can't sandbox its manifest build inside Homebrew's own build sandbox.
set -euo pipefail

cd "$(dirname "$0")/.."
APP="build/Wind-down.app"
IDENTITY="${SIGN_IDENTITY:--}"

# UNIVERSAL=1 builds for Apple silicon and Intel (needs full Xcode, not just the command line tools).
ARCH_FLAGS=()
if [[ "${UNIVERSAL:-0}" == "1" ]]; then ARCH_FLAGS=(--arch arm64 --arch x86_64); fi

swift build -c release --product WindDown ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} "$@"
BIN="$(swift build -c release --product WindDown ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} "$@" --show-bin-path)/WindDown"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/WindDown"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

if [[ "$IDENTITY" == "-" ]]; then
  codesign --force --sign - --entitlements Support/WindDown.entitlements "$APP"
else
  codesign --force --options runtime --timestamp \
    --entitlements Support/WindDown.entitlements \
    --sign "$IDENTITY" "$APP"
fi

echo "Built $APP"
