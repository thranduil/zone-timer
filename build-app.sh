#!/bin/bash
set -euo pipefail

cd -- "$(dirname -- "$0")"
swift build --configuration release >&2
binary_directory="$(swift build --configuration release --show-bin-path)"
app="build/Zone Timer.app"

mkdir -p "$app/Contents/MacOS"
install -m 755 "$binary_directory/ZoneTimer" "$app/Contents/MacOS/ZoneTimer"
install -m 644 Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"

printf '%s\n' "$PWD/$app"
