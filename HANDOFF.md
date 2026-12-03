# Implementation Handoff

## Goal

Continue the first macOS implementation of a Sub2API menu bar usage monitor. The design is a monochrome, compact popover that follows the system appearance.

## Current architecture

- `Sources/Sub2APIStatus/main.swift` creates an accessory app, an `NSStatusItem`, and an `NSPopover` hosted by SwiftUI.
- `Views.swift` contains the dashboard and connection settings. SwiftUI materials and inherited color scheme provide system light/dark adaptation.
- `UsageClient.swift` performs a direct `GET /v1/usage` request and parses optional fields without inventing unavailable values.
- `KeychainStore.swift` stores the API key in macOS Keychain. The server URL is stored in `UserDefaults`.
- `UsageModel.swift` refreshes every three minutes and retains the last successful snapshot after failures.
- `scripts/package-macos.sh` creates an app bundle and Apple Silicon ZIP.
- `.github/workflows/release.yml` builds the ZIP on a macOS GitHub runner when a `v*` tag is pushed.

## First tasks on a Mac

1. Open this folder in Codex on macOS and run `swift test`; fix any SDK/compiler issues.
2. Create a private GitHub repository and push this local commit. With GitHub CLI authenticated, run `gh repo create sub2api-status --private --source=. --remote=origin --push` from the project folder.
3. Run `swift run`, configure a real Sub2API deployment, and inspect the actual `/v1/usage` JSON.
4. Adjust response decoding to match that deployment, especially cache, request, and token statistics.
5. Run `./scripts/package-macos.sh` and verify the app bundle opens and the Keychain prompt behaves correctly.
6. Push a `v0.1.0` tag after the macOS test passes to produce the first GitHub release ZIP.

## Known boundaries

- The Linux authoring environment cannot compile or sign macOS apps. Validate all Swift/AppKit behavior on macOS.
- The initial key query can only display fields returned by `/v1/usage`. Dashboard totals or cache metrics may require additional read-only API endpoints and credentials.
- The package script builds for the current runner architecture and uses ad-hoc signing. Developer ID signing/notarization and multi-architecture releases are follow-up release work.
