# Mirrim release guide

Mirrim targets macOS 13 or later. The release DMG contains an Apple Silicon (`arm64`) app with the bundle identifier `one.eux.mirrim` and a link to Applications.

The packaging script signs the app with an Apple Development identity. It leaves the disk image unsigned and skips notarization and stapling. This process does not establish Gatekeeper approval for a downloaded copy.

## Prepare the build

Use an Apple Silicon Mac with the macOS 15 SDK or later, a graphical login session for Finder, and `create-dmg`. Install the packaging tool if needed.

```sh
brew install create-dmg
```

1. In [Resources/Info.plist](Resources/Info.plist), set `CFBundleShortVersionString` to the release version in `X.Y.Z` format and increment `CFBundleVersion` for a new build.
2. When cutting a release, move its entries from **Unreleased** in [CHANGELOG.md](CHANGELOG.md) to a dated version heading.
3. Run the local checks on the intended release revision.

```sh
make lint
make test
make verify
```

Local builds and CI use an ad hoc signature. Packaging builds a separate app in a temporary directory under `.build/` and leaves `.build/Mirrim.app` intact.

## Sign and package

Check that the login keychain contains a valid Apple Development certificate with its private key.

```sh
security find-identity -v -p codesigning
make dmg
```

[build-dmg.sh](build-dmg.sh) selects the first valid Apple Development identity and uses its fingerprint to sign the app. To select one explicitly, set `SIGNING_IDENTITY` to its full name or fingerprint. An optional `VERSION` checks the version in the plist and accepts a leading `v`.

```sh
VERSION=0.1.0 SIGNING_IDENTITY='Apple Development: NAME (TEAM_ID)' make dmg
```

If no valid identity matches, the release command stops. Install or renew the development identity in Xcode, verify it appears in the keychain, and retry. Keep personal signing details out of the repository.

The script verifies the bundle metadata, app signature, signing authority, architecture, and version. It creates a 600 × 400 Finder window with the app on the left and Applications on the right, verifies the image, then writes `Mirrim-vX.Y.Z.dmg` in the project root and prints its SHA-256 checksum. A failed build can leave an older DMG in place. Use the checksum from the successful run.

### Test the layout locally

To exercise the same packaging steps without a certificate, run

```sh
./build-dmg.sh --local
```

This creates `.build/Mirrim-vX.Y.Z-local.dmg` with an ad hoc app signature. Keep this image for local testing only.

## Inspect the release image

Run the following from the project root. The checks mount the image read-only and detach it on exit.

```sh
(
  set -e
  version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
  image="Mirrim-v$version.dmg"
  hdiutil verify "$image"
  shasum -a 256 "$image"
  mount_dir=$(mktemp -d /tmp/mirrim-check.XXXXXXXX)
  hdiutil attach -readonly -nobrowse -mountpoint "$mount_dir" "$image"
  trap 'hdiutil detach "$mount_dir" && rmdir "$mount_dir"' EXIT
  app="$mount_dir/Mirrim.app"
  test "$(readlink "$mount_dir/Applications")" = /Applications
  cmp Resources/Info.plist "$app/Contents/Info.plist"
  cmp LICENSE "$app/Contents/Resources/LICENSE"
  test "$(lipo -archs "$app/Contents/MacOS/Mirrim")" = arm64
  codesign --verify --deep --strict --verbose=2 "$app"
  codesign -dv --verbose=4 "$app" 2>&1 | grep '^Authority=Apple Development: '
)
```

Compare the checksum to the packaging output. Keep this exact image for the installation test.

## Test the installed app

Quit any development copy of Mirrim. If Applications already contains a version you need to keep, back it up before replacing it. Open the verified image in Finder, check that the app and Applications link are visible, and drag the app into Applications.

Eject the image, then run this check from the project root. It remounts the image read-only and compares the installed bundle with the packaged copy, even when two builds share the same version number. The app launches only if all checks pass.

```sh
(
  set -eo pipefail
  version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
  mount_dir=$(mktemp -d /tmp/mirrim-install.XXXXXXXX)
  trap 'rmdir "$mount_dir"' EXIT
  hdiutil attach -readonly -nobrowse -mountpoint "$mount_dir" "Mirrim-v$version.dmg"
  trap 'hdiutil detach "$mount_dir" && rmdir "$mount_dir"' EXIT
  app=/Applications/Mirrim.app
  codesign --verify --deep --strict --verbose=2 "$app"
  codesign -dv --verbose=4 "$app" 2>&1 | grep '^Authority=Apple Development: '
  cmp Resources/Info.plist "$app/Contents/Info.plist"
  cmp LICENSE "$app/Contents/Resources/LICENSE"
  diff -qr "$mount_dir/Mirrim.app/Contents" "$app/Contents"
  open "$app"
)
```

Check that only the installed copy runs and the camera stays idle on launch. Open the preview, grant access if prompted, and verify live video. Drag the bottom edge and check that the top center stays fixed. Pin the preview and confirm it stays open when you click outside. Close with the menu bar icon, reopen, then click outside. Check that capture stops both times. Complete the remaining [manual checks](PLAN.md#manual-acceptance-checklist) on the relevant hardware. Record any checks you could not run.

## Prepare the Homebrew cask locally

Maintain `Casks/mirrim.rb` in the separate [euxx/homebrew-casks](https://github.com/euxx/homebrew-casks) repository. The cask installs `Mirrim.app` from the same DMG as the manual download. It preserves macOS download quarantine. Gatekeeper may block the first launch of the unnotarized app.

After packaging, run these checks from the Mirrim project root with both repositories in the same parent directory.

```sh
version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
shasum -a 256 "Mirrim-v$version.dmg"
```

Set `version` without the leading `v` and copy the checksum into `sha256`. Keep the GitHub release URL in the cask. Recalculate the checksum after any rebuild or change to the disk image. The local checksum is provisional until the public download matches.

Check that the cask requires Apple Silicon (`:arm64`) and macOS 13 or later (`:ventura`). Uninstall should quit `one.eux.mirrim`. Limit `zap` to Mirrim’s preferences, caches, and saved state.

```sh
(
  set -e
  cd ../homebrew-casks
  ruby -c Casks/mirrim.rb
  brew style Casks/mirrim.rb
  git diff --check
)
```

## Prepare the public release

For the first release, create the public `euxx/mirrim` repository and configure it as `origin` when publication is approved. Review the files before the first push. Keep DMGs, local performance data, and personal signing details out of Git. The README uses [the app icon](.github/assets/icon.png) and [a simulated preview](.github/assets/screenshot.png). Keep private camera frames out of the repository.

1. Confirm the changelog date and version, then push the intended release commit to `main` after approval. Check that CI passed for that exact commit.
2. Check a clean working tree with `git status -sb`. Record `git rev-parse HEAD`. Build and inspect the signed DMG from this revision and complete the installed-app checks above.
3. Draft English release notes in `.build/release-notes.md` from the matching changelog entry. Include highlights, Apple Silicon and macOS 13 requirements, DMG installation, camera permission, signing and notarization status, and the final SHA-256 checksum. Include the Homebrew command only after installation from the tap works.

## Publish on GitHub

Run these commands only when authorized to publish the validated commit. Use the exact disk image you inspected.

```sh
(
  set -e
  version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
  tag="v$version"
  image="Mirrim-$tag.dmg"
  test -s "$image"
  test -s .build/release-notes.md
  test -z "$(git status --porcelain)"
  test "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/main | cut -f1)"
  git tag -a "$tag" -m "Release $tag"
  git push origin "$tag"
  gh release create "$tag" --repo euxx/mirrim --verify-tag --title "$tag" \
    --notes-file .build/release-notes.md "$image"
)
```

Confirm anonymous access and compare the downloaded bytes with the local image before updating the tap.

```sh
(
  set -e
  version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
  image="Mirrim-v$version.dmg"
  url="https://github.com/euxx/mirrim/releases/download/v$version/$image"
  download=$(mktemp /tmp/mirrim-download.XXXXXXXX)
  trap 'rm -f "$download"' EXIT
  curl -q --fail --location --output "$download" "$url"
  cmp "$image" "$download"
  shasum -a 256 "$download"
)
```

Follow the Releases link in the README and test installation from a fresh browser download separately from the locally built image.

## Update the Homebrew tap

Confirm that `Casks/mirrim.rb` matches the public DMG version and SHA-256. Repeat the [local cask checks](#prepare-the-homebrew-cask-locally) if either value changes. For the first release, enable the Mirrim install command in the tap README and link its entry to `https://github.com/euxx/mirrim`. Keep both lists in alphabetical order.

After the approved tap update is available, use a clean test installation without an existing `/Applications/Mirrim.app`.

```sh
brew update
brew fetch --cask euxx/casks/mirrim --force
brew install --cask euxx/casks/mirrim
brew list --cask --versions mirrim
open /Applications/Mirrim.app
```

Check first launch, camera access, and dismissal. Verify that a normal uninstall quits Mirrim and a reinstall retains its settings. Test `--zap` only with disposable preferences. Once the Homebrew command in the README works, include it in the release notes.
