#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

app="/Applications/Mac Server Tracker.app"
staged=".build/Mac Server Tracker.app"
# A real certificate keeps folder permissions across rebuilds; ad hoc (-) doesn't.
found=$(security find-identity -v -p codesigning | awk '/Apple Development/ && !n++ { print $2 }')
identity="${SIGN_IDENTITY:-${found:--}}"

# swift build stamps the minimum macOS as the SDK, which gets the app the old system look.
minimum=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
sdk=$(xcrun --show-sdk-version)
swift build -c release -Xlinker -platform_version -Xlinker macos -Xlinker "$minimum" -Xlinker "$sdk"
rm -rf "$staged"
mkdir -p "$staged/Contents/MacOS"
cp Info.plist "$staged/Contents/"
cp "$(swift build -c release --show-bin-path)/MacServerTracker" "$staged/Contents/MacOS/"
codesign --force --options runtime --timestamp=none --sign "$identity" "$staged"
codesign --verify --strict "$staged"

pkill -f "^$app/Contents/MacOS/MacServerTracker$" || true
rm -rf "$app"
ditto "$staged" "$app"
open "$app"
echo "Installed $app"
