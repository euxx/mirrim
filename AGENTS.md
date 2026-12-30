# Mirrim development guide

Use [PLAN.md](PLAN.md) for product behavior, implementation decisions, and manual acceptance checks. Keep [README.md](README.md) focused on installation, everyday use, and privacy. Record user-visible changes under [Unreleased](CHANGELOG.md#unreleased).

## Local development

Use Swift Package Manager and the root Makefile on macOS. Building requires Xcode or the Command Line Tools with the macOS 15 SDK or later. Keep the deployment target at macOS 13 and guard newer APIs.

| Command | Purpose |
| --- | --- |
| `make run` | Build and open the local app bundle with its menu bar and camera permission metadata. |
| `make format` | Apply the repository’s Swift formatting rules in place. Review the resulting changes. |
| `make lint` | Check shell syntax and enforce Swift formatting for the manifest, sources, tests, and scripts. |
| `make test` | Run the SwiftPM test suite without opening a camera. |
| `make verify` | Build the Release app at `.build/Mirrim.app`, sign it ad hoc, and verify its metadata, resources, and signature. |
| `make dmg` | Package an arm64 app signed with Apple Development. See the [release guide](RELEASE.md). |

## Automated checks

Run the same checks as [CI](.github/workflows/ci.yml) from the project root.

```sh
make lint
make test
make verify
```

CI runs on pushes and pull requests targeting `main`. Keep automated tests independent of real camera access. Use the [manual acceptance checklist](PLAN.md#manual-acceptance-checklist) for permissions, physical capture, window interactions, and performance. Keep recordings and personal data out of test fixtures.

## Project conventions

- Write interface text, accessibility labels, documentation, and code comments in English.
- Follow [.swift-format](.swift-format) with four spaces and a 120-character line limit.
- Keep the existing SwiftPM targets and use AppKit and AVFoundation. Discuss new dependencies before adding them.
- Keep the preview local and ephemeral. Preserve the 1080p preference, per-opening session lifetime, and immediate stop request on dismissal.
- Keep `Package.swift` and `Resources/Info.plist` consistent when changing system requirements. Edit `Scripts/GenerateIcon.swift` to change the generated icon.
- Keep local builds and raw performance samples under `.build/`. The versioned release DMG goes in the project root and is ignored by Git. Never commit personal signing credentials.
