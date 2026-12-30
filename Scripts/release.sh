#!/bin/zsh
# Builds KillAll for release: signed with Developer ID, notarized by Apple, stapled and zipped into build/release.
# Run from the repository root. Needs the team's Developer ID certificate and, once:
#   xcrun notarytool store-credentials killall-notary --team-id <team>
set -euo pipefail

out=build/release
app=$out/DerivedData/Build/Products/Release/KillAll.app
# The app recognizes a helper left over from an older version by its build number, so every release needs a higher one.
build=$(git rev-list --count HEAD)

rm -rf "$out"
mkdir -p "$out"
xcodebuild -quiet -project KillallMac.xcodeproj -scheme KillallMac -configuration Release \
  -derivedDataPath "$out/DerivedData" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO CURRENT_PROJECT_VERSION="$build" OTHER_CODE_SIGN_FLAGS=--timestamp build
codesign --verify --deep --strict "$app"

ditto -c -k --keepParent "$app" "$out/submission.zip"
xcrun notarytool submit "$out/submission.zip" --keychain-profile killall-notary --wait
# Fails if Apple turned the build down. `xcrun notarytool log <id>` says why.
xcrun stapler staple "$app"
spctl --assess --type execute --verbose "$app"

version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
ditto -c -k --keepParent "$app" "$out/KillAll-$version.zip"
rm "$out/submission.zip"
shasum -a 256 "$out/KillAll-$version.zip"
