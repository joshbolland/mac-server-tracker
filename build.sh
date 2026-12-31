#!/bin/bash
# Builds and installs the app. --bundle stops before installing; other options go to swift build.
set -euo pipefail
cd "$(dirname "$0")"

install=true
[[ ${1:-} == --bundle ]] && { install=false; shift; }

app="/Applications/Mac Server Tracker.app"
staged=".build/Mac Server Tracker.app"
# A real certificate keeps folder permissions across rebuilds; ad hoc (-) doesn't.
found=$(security find-identity -v -p codesigning | awk '/Apple Development/ && !n++ { print $2 }')
identity="${SIGN_IDENTITY:-${found:--}}"
# Notarisation needs a real timestamp, which needs a network.
timestamp=--timestamp=none
[[ $identity == "Developer ID"* ]] && timestamp=--timestamp

# swift build stamps the minimum macOS as the SDK, which gets the app the old system look.
minimum=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
sdk=$(xcrun --show-sdk-version)
build=(swift build -c release "$@")
"${build[@]}" -Xlinker -platform_version -Xlinker macos -Xlinker "$minimum" -Xlinker "$sdk"

rm -rf "$staged"
mkdir -p "$staged/Contents/MacOS"
cp Info.plist "$staged/Contents/"
cp "$("${build[@]}" --show-bin-path)/MacServerTracker" "$staged/Contents/MacOS/"
codesign --force --options runtime $timestamp --sign "$identity" "$staged"
codesign --verify --strict "$staged"
$install || exit 0

pkill -f "^$app/Contents/MacOS/MacServerTracker$" || true
rm -rf "$app"
ditto "$staged" "$app"
open "$app"
echo "Installed $app"
