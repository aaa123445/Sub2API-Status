# Sub2API Status

A lightweight macOS menu bar app for viewing Sub2API account usage.

## Initial scope

- Native menu bar item and compact popover.
- System light and dark appearance through SwiftUI materials.
- Sub2API API key stored in macOS Keychain.
- Periodic and manual requests to `GET /v1/usage`.
- Tolerant parsing of balance, remaining quota, request, token, and cache fields.
- Release workflow for macOS Apple Silicon app bundles.

The `/v1/usage` endpoint does not expose every dashboard metric on every Sub2API deployment. Fields absent from the response remain unavailable in the UI. The app does not infer cache hit rate from missing data.

## Build and run on macOS

Requirements: macOS 13 or later and Xcode Command Line Tools with Swift 5.9 or later.

```sh
swift test
swift run
```

For an app bundle:

```sh
./scripts/package-macos.sh
open "build/Sub2API Status.app"
```

For a GitHub release, push a version tag such as `v0.1.0`. GitHub Actions builds and attaches a ZIP asset for the runner architecture. The initial artifact is ad-hoc signed and will show the normal macOS first-open security prompt.

## Configuration

Open the menu bar popover, choose settings, and enter the Sub2API base URL and API key. The key is kept in Keychain. The app requests `GET {baseURL}/v1/usage` using `Authorization: Bearer <API key>`.
