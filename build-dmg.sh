#!/bin/bash
set -euo pipefail

cd -- "$(dirname -- "$0")"
app="$(./build-app.sh)"
architecture="$(lipo -archs "$app/Contents/MacOS/ZoneTimer")"
case "$architecture" in
    x86_64) dmg="build/Zone-Timer-Intel.dmg" ;;
    arm64) dmg="build/Zone-Timer-Apple-Silicon.dmg" ;;
    *) printf 'Unexpected executable architecture: %s\n' "$architecture" >&2; exit 1 ;;
esac

codesign --verify --strict "$app"
staging="$(mktemp -d "${TMPDIR:-/tmp}/zone-timer-dmg.XXXXXXXX")"
trap 'rm -rf -- "$staging"' EXIT

ditto "$app" "$staging/Zone Timer.app"
ln -s /Applications "$staging/Applications"
hdiutil create -ov -format UDZO -fs HFS+ -volname "Zone Timer" -srcfolder "$staging" "$dmg"
hdiutil verify "$dmg"
