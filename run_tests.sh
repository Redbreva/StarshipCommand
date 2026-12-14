#!/bin/zsh
# Runs the tests with SwiftPM's build folder outside iCloud Drive, beside the
# app bundle_app.sh builds. Extra arguments go to swift test.
set -euo pipefail
cd "$(dirname "$0")"
BUILD_DIR="${STARSHIP_COMMAND_BUILD_DIR:-$HOME/Developer/Builds/StarshipCommand}"
mkdir -p "$BUILD_DIR"
swift test --scratch-path "$BUILD_DIR/.build" "$@"
