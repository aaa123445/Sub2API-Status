# Sub2API Status

A lightweight macOS menu bar app for viewing Sub2API account usage.

## Initial scope

- Native menu bar item and compact popover.
- System light and dark appearance through SwiftUI materials.
- Sub2API API key stored in macOS Keychain.
- Periodic and manual requests to `GET /v1/usage`.
- Tolerant parsing of balance, remaining quota, request, token, and cache fields.
- macOS app bundle with a monochrome status-monitor icon.
- Release workflow with versioned ZIP and DMG installers.
- Manual GitHub Release update checks in Settings.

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

For a GitHub release, push a version tag such as `v0.2.0`. GitHub Actions attaches the ZIP for the runner architecture. `./scripts/package-macos.sh` also creates a versioned DMG, which can be attached to the same release. The app is ad-hoc signed and will show the normal macOS first-open security prompt.

## Configuration

Open the menu bar popover, choose settings, and enter the Sub2API base URL and API key. The key is kept in Keychain. The app requests `GET {baseURL}/v1/usage` using `Authorization: Bearer <API key>`.

## Usage data source

The menu bar uses the wallet `balance` when present, otherwise the numeric `remaining` quota. USD amounts use the `$` symbol and two decimal places.

The popover shows today's and cumulative usage for the API key used in the request. It reads the corresponding fields under `usage.today` and `usage.total`:

| Metric | Field in each period |
| --- | --- |
| Requests | `requests` |
| Total tokens | `total_tokens` |
| Cache read tokens | `cache_read_tokens` |

Missing fields show `--`. Cache hit rate is calculated from daily input and cache-read tokens as `cache_read_tokens / (input_tokens + cache_read_tokens)`. Account-wide usage across API keys belongs to the signed-in web dashboard and has a separate authentication scope.

Availability monitoring can probe a configured model with a one-token chat completion request. It is opt-in and can be configured with a model, interval, and chart history length in Settings. Each probe consumes one token. The chart keeps up to 120 recent results.

The menu bar popover supports light, dark, and system appearance modes, with graphite, ocean, emerald, and amber accent presets. Settings are persisted locally.
