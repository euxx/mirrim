#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

fail() {
  echo "error: $*" >&2
  exit 1
}

command -v create-dmg >/dev/null || fail "Install create-dmg with 'brew install create-dmg'."
version=$(plutil -extract CFBundleShortVersionString raw -expect string -o - Resources/Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Expected a version in X.Y.Z format."
requested=${VERSION:-$version}
[[ "${requested#v}" == "$version" ]] || fail "Requested version $requested differs from $version in Info.plist."

if [[ $# == 0 ]]; then
  # Pass the fingerprint to codesign so duplicate certificate names are unambiguous.
  identity=$(security find-identity -v -p codesigning |
    awk -F '"' -v requested="${SIGNING_IDENTITY:-}" '
      $2 ~ /^Apple Development: / {
        split($1, fields, " ")
        if (requested == "" || requested == $2 || requested == fields[2]) {
          print fields[2]
          exit
        }
      }')
  [[ -n "$identity" ]] || fail "No matching valid Apple Development signing identity. See RELEASE.md."
  output="Mirrim-v$version.dmg"
elif [[ $# == 1 && "$1" == --local ]]; then
  identity=-
  output=".build/Mirrim-v$version-local.dmg"
  echo "Building an ad hoc disk image for local testing only."
else
  fail "Usage: ./build-dmg.sh [--local]"
fi

mkdir -p .build
work=$(mktemp -d .build/dmg.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
app="$work/root/Mirrim.app"

make verify APP="$app" BUILD_FLAGS="-c release --arch arm64" SIGN_IDENTITY="$identity"
[[ "$(lipo -archs "$app/Contents/MacOS/Mirrim")" == arm64 ]] || fail "Expected an arm64 executable."
[[ "$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")" == "$version" ]] ||
  fail "The packaged app version changed during the build."
if [[ "$identity" != - ]]; then
  codesign -dv --verbose=4 "$app" 2>&1 | grep '^Authority=Apple Development: ' >/dev/null ||
    fail "Expected an Apple Development signature."
fi

create-dmg \
  --volname "Mirrim" \
  --window-pos 200 200 \
  --window-size 600 400 \
  --icon-size 100 \
  --icon "Mirrim.app" 200 190 \
  --app-drop-link 400 190 \
  "$work/Mirrim.dmg" "$work/root"

hdiutil verify "$work/Mirrim.dmg"
mv -f "$work/Mirrim.dmg" "$output"
shasum -a 256 "$output"
