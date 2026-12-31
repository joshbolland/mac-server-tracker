#!/bin/bash
# Drafts a GitHub release of the version in Info.plist, signed and notarised.
# Needs a Developer ID Application certificate, and once:
#   xcrun notarytool store-credentials mac-server-tracker
set -euo pipefail
cd "$(dirname "$0")"

version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
app=".build/Mac Server Tracker.app"
zip=".build/Mac-Server-Tracker-$version.zip"

[[ -z $(git status --porcelain) ]] || { echo "Commit your changes first" >&2; exit 1; }
git fetch -q
[[ $(git rev-parse HEAD) == $(git rev-parse '@{upstream}') ]] || { echo "Push your commits first" >&2; exit 1; }

SIGN_IDENTITY="Developer ID Application" ./build.sh --bundle --arch arm64 --arch x86_64

ditto -c -k --keepParent "$app" "$zip"
xcrun notarytool submit "$zip" --keychain-profile mac-server-tracker --wait
xcrun stapler staple "$app"
spctl --assess --type execute "$app"
# Again, now with the notarisation ticket inside.
ditto -c -k --keepParent "$app" "$zip"

gh release create "v$version" "$zip" --draft --title "$version" --generate-notes --target "$(git rev-parse HEAD)"
