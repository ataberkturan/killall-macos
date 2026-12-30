#!/bin/zsh
# Builds KillAll for release: signed with Developer ID, notarized by Apple, stapled, zipped and listed in a signed appcast.
# Publishes nothing. It ends by printing the command that creates the draft release.
# Run from the repository root:
#   Scripts/release.sh                  the project's version, from an up-to-date main
#   Scripts/release.sh --test <build>   version 0.0.<build> from the current checkout, to try an update with
# Needs the team's Developer ID certificate, the updates key in the login keychain (account killall-macos) and, once:
#   xcrun notarytool store-credentials killall-notary --team-id <team>
set -euo pipefail

stop() { print -u2 -- "release.sh: $1"; exit 1 }

test_build=
if [[ $# == 2 && $1 == --test && $2 =~ '^[1-9][0-9]{0,5}$' ]]; then
  test_build=$2
elif (( $# )); then
  stop "usage: Scripts/release.sh [--test <build>]"
fi

# A copy without the public key shows an error at launch and can never be updated.
key=$(plutil -extract SUPublicEDKey raw Support/Info.plist 2>/dev/null) && [[ -n $key ]] || stop "Support/Info.plist has no SUPublicEDKey"

commit=$(git rev-parse HEAD)
# The build number is the number of commits. With part of the history missing it would be too low, and nobody would be
# offered the release.
[[ $(git rev-parse --is-shallow-repository) == false ]] || stop "this is a shallow clone; run git fetch --unshallow first"
# The app recognizes a helper left over from an older version by its build number, so every release needs a higher one.
build=$(git rev-list --count HEAD)
out=build/release
publish=$out/publish

if [[ -n $test_build ]]; then
  # A test must never look newer than a release.
  (( test_build < build )) || stop "a test build has to be below $build, the current build number"
  build=$test_build
  version=0.0.$build
  tag=update-test-$build
  notes=$out/notes.md
else
  version=$(sed -n 's/.*MARKETING_VERSION = \([^;]*\);.*/\1/p' KillallMac.xcodeproj/project.pbxproj | sort -u)
  [[ $version =~ '^[0-9]+(\.[0-9]+)+$' ]] || stop "the project needs one MARKETING_VERSION, found: $version"
  tag=v$version
  notes=docs/releases/$version.md

  changes=$(git status --porcelain --untracked-files=normal)
  [[ -z $changes ]] || stop "the working tree isn't clean"
  git fetch --quiet origin main
  main=$(git rev-parse origin/main)
  [[ $commit == $main ]] || stop "HEAD isn't origin/main"
  published=$(git ls-remote --tags origin "refs/tags/$tag")
  [[ -z $published ]] || stop "$tag already exists on origin"
  [[ -s $notes ]] || stop "$notes is missing"
fi

rm -rf "$out"
mkdir -p "$publish"
[[ -z $test_build ]] || print "Test build $build. Not for use." > "$notes"

# Only an export signs the programs inside Sparkle's framework, and Apple refuses the app without that.
xcodebuild -quiet -project KillallMac.xcodeproj -scheme KillallMac -configuration Release \
  -derivedDataPath "$out/DerivedData" -archivePath "$out/KillAll.xcarchive" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build" OTHER_CODE_SIGN_FLAGS=--timestamp archive
xcodebuild -quiet -exportArchive -archivePath "$out/KillAll.xcarchive" -exportPath "$out/export" \
  -exportOptionsPlist Support/ExportOptions.plist
app=$out/export/KillAll.app
codesign --verify --deep --strict "$app"

# Every program in the app, and both architectures of each, because every one has its own signature.
team=$(plutil -extract teamID raw Support/ExportOptions.plist)
programs=0
for file in "$app"/**/*(.D); do
  kind=$(file -b "$file")
  [[ $kind == *Mach-O* ]] || continue
  for arch in arm64 x86_64; do
    name="${file#$app/} ($arch)"
    signature=$(codesign -dvv -a $arch "$file" 2>&1) || stop "$name: $signature"
    [[ $signature == *$'\n'"TeamIdentifier=$team"* ]] || stop "$name isn't signed by team $team"
    [[ $signature =~ 'flags=0x[0-9a-f]+\([^)]*runtime' ]] || stop "$name has no hardened runtime"
    [[ $signature == *$'\n'Timestamp=* ]] || stop "$name has no secure timestamp"
    entitlements=$(codesign -d -a $arch --entitlements - --xml "$file" 2>/dev/null) || stop "$name: can't read its entitlements"
    [[ $entitlements != *(get-task-allow|disable-library-validation|allow-dyld-environment-variables)* ]] || stop "$name has an entitlement a release must not have"
  done
  programs=$((programs + 1))
done
(( programs )) || stop "found no programs in $app"
print "Checked the signatures of $programs programs."

ditto -c -k --keepParent "$app" "$out/submission.zip"
xcrun notarytool submit "$out/submission.zip" --keychain-profile killall-notary --wait
# Fails if Apple turned the build down. `xcrun notarytool log <id>` says why.
xcrun stapler staple "$app"
spctl --assess --type execute --verbose "$app"
rm "$out/submission.zip"

zip=$publish/KillAll-$version.zip
appcast=$publish/appcast.xml
ditto -c -k --sequesterRsrc --keepParent "$app" "$zip"
cp "$notes" "$publish/KillAll-$version.md"
"$out/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast" --account killall-macos \
  --download-url-prefix "https://github.com/ataberkturan/killall-macos/releases/download/$tag/" \
  --embed-release-notes --maximum-deltas 0 "$publish"

# Without the private key generate_appcast fails. When the key doesn't match the app's it only warns and leaves the
# signature out.
in_appcast() { xmllint --xpath "$1" "$appcast" }
items=$(in_appcast 'count(//item)')
[[ $items == 1 ]] || stop "the appcast has $items items instead of 1"
listed=$(in_appcast 'string(//item/*[name()="sparkle:version"])')
[[ $listed == $build ]] || stop "the appcast lists build '$listed' instead of $build"
signed=$(in_appcast 'string(//item/enclosure/@*[name()="sparkle:edSignature"])')
[[ -n $signed ]] || stop "the zip isn't signed in the appcast"
# Sparkle writes this only into a list it signs.
bundle=$(in_appcast 'string(//channel/*[name()="sparkle:bundleIdentifier"])')
[[ $bundle == com.ataberkturan.killall-macos ]] || stop "the appcast is for '$bundle'"

sha=$(shasum -a 256 "$zip" | cut -d ' ' -f 1)
print "SHA-256: $sha"
if [[ -z $test_build ]]; then
  sed -e "s/VERSION/$version/" -e "s/SHA256/$sha/" Support/killall.rb > "$out/killall.rb"
  print "Homebrew cask: $out/killall.rb. Once the release is published, copy it to Casks/ in ataberkturan/homebrew-tap."
fi
print "\nNothing is published. This creates the draft release:"
print -r -- "gh release create $tag --draft ${test_build:+--prerelease }--target $commit --title \"KillAll $version\" --notes-file $notes $zip $appcast"
