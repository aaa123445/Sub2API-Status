# Implementation Handoff

## Goal

Continue the first macOS implementation of a Sub2API menu bar usage monitor. The design is a monochrome, compact popover that follows the system appearance.

## Current architecture

- `Sources/Sub2APIStatus/main.swift` creates an accessory app, an `NSStatusItem`, and an `NSPopover` hosted by SwiftUI.
- `Views.swift` contains the dashboard and connection settings. SwiftUI materials and inherited color scheme provide system light/dark adaptation.
- `UsageClient.swift` performs a direct `GET /v1/usage` request and parses optional fields without inventing unavailable values.
- `KeychainStore.swift` stores the API key in macOS Keychain. The server URL is stored in `UserDefaults`.
- `UsageModel.swift` refreshes every three minutes and retains the last successful snapshot after failures.
- `scripts/package-macos.sh` creates an app bundle with `Resources/AppIcon.icns`, plus versioned ZIP and DMG installers.
- `.github/workflows/release.yml` attaches the ZIP installer on a macOS GitHub runner when a `v*` tag is pushed. The package script also builds a versioned DMG for attaching to the release.
- `SettingsView` checks the public GitHub latest-release endpoint and opens the release page when a newer version is available.

## First tasks on a Mac

The repository is public at `https://github.com/aaa123445/Sub2API-Status`. Clone it on the Mac, then:

1. Run `swift test` and fix any SDK/compiler issues.
2. Run `swift run`, configure a real Sub2API deployment, and inspect the actual `/v1/usage` JSON.
3. Adjust response decoding to match that deployment, especially cache, request, and token statistics.
4. Run `./scripts/package-macos.sh` and verify the app bundle opens and the Keychain prompt behaves correctly.
5. Increment `GitHubUpdateChecker.currentVersion` and the matching build number before publishing a new `v*` release tag. The package script reads its marketing version from the update checker.

## Known boundaries

- The Linux authoring environment cannot compile or sign macOS apps. Validate all Swift/AppKit behavior on macOS.
- The initial key query can only display fields returned by `/v1/usage`. Dashboard totals or cache metrics may require additional read-only API endpoints and credentials.
- The package script builds for the current runner architecture and uses ad-hoc signing. Developer ID signing/notarization and multi-architecture releases are follow-up release work.
