# MacPowerMenu

MacPowerMenu is a lightweight, local-only macOS menu-bar utility for live battery and adapter telemetry. It combines a glanceable signed wattage display with battery health details, a recent power graph, settings, and raw-value diagnostics.

Positive battery wattage means the battery is charging. Negative wattage means the battery is powering the Mac. Adapter rated or negotiated wattage is labeled separately and is never presented as instantaneous charging power.

## Features

- Native SwiftUI `MenuBarExtra`; no Dock icon
- Battery percentage and charging/discharging/AC/full state
- Signed instantaneous battery watts calculated from voltage × current
- Voltage, current, temperature, cycle count, condition, and capacities
- Adapter connection, name, and rated/negotiated wattage when exposed
- In-memory Apple Charts history with configurable 15–120 minute retention
- Configurable refresh interval, display format, sign, temperature unit, pause, and launch at login
- Diagnostics window showing raw values, normalized values, units, source, validity, and timestamp
- Graceful `Unavailable` values with no force unwraps or privileged helper

## Requirements

- macOS 14 or later
- Apple Silicon Mac (the app is designed and initially checked on an M4 Pro MacBook Pro)
- Full Xcode 16 or later for the `.xcodeproj` app build and Xcode tests

The repository also contains a Swift Package manifest so core compilation can be checked with Command Line Tools. Xcode is still required to produce and sign the normal `.app` bundle and exercise launch at login.

## Build and run

Open `MacPowerMenu.xcodeproj`, select the **MacPowerMenu** scheme, choose **My Mac**, and click Run. Or use:

```sh
open MacPowerMenu.xcodeproj
xcodebuild -project MacPowerMenu.xcodeproj -scheme MacPowerMenu -destination 'platform=macOS' build
```

Run Xcode unit tests with:

```sh
xcodebuild -project MacPowerMenu.xcodeproj -scheme MacPowerMenu -destination 'platform=macOS' test
```

The portable core self-test can be run without XCTest/Testing libraries:

```sh
SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
swiftc -sdk "$SDKROOT" \
  Sources/MacPowerMenu/Models/Telemetry.swift \
  Sources/MacPowerMenu/Utilities/TelemetryConversions.swift \
  Sources/MacPowerMenu/Utilities/Formatting.swift \
  Sources/MacPowerMenu/Services/HistoryStore.swift \
  Scripts/CoreSelfTest.swift -o /tmp/mac-power-core-tests
/tmp/mac-power-core-tests
```

## Measurements

The supported IOKit power-source API supplies percentage and AC state. Battery voltage, signed amperage, temperature, cycles, capacities, health condition, and adapter details come from `AppleSmartBattery` IORegistry properties that vary by macOS version and hardware. The telemetry layer validates and normalizes values in one place.

See [docs/telemetry-sources.md](docs/telemetry-sources.md) for every source, raw unit, conversion, and reliability note.

## Project structure

```text
Sources/MacPowerMenu/
├── Models/       Telemetry snapshots, diagnostics, and history samples
├── Services/     IOKit provider, sampler, history, and launch at login
├── Settings/     Persisted preferences
├── Utilities/    Conversions and formatting
└── Views/        Popover, chart, settings, and diagnostics
Tests/            Xcode/SwiftPM unit tests
Scripts/          Framework-independent core self-test
docs/             Measurement provenance and conversion notes
```

## Known limitations

- Several useful `AppleSmartBattery` and adapter keys are undocumented and can disappear or change on future macOS/hardware.
- Adapter wattage/name is often not exposed. The app shows `Unavailable` in that case.
- History is intentionally in memory and resets when the app quits.
- Launch at login requires running the signed app bundle built by Xcode; it is not meaningful for the raw SwiftPM executable.
- Battery condition text is not exposed on every Mac.

## Screenshots

Screenshots will be added after the first Xcode app-bundle run and visual pass.

## Privacy

MacPowerMenu runs entirely on the Mac. It makes no network requests, has no account system, sends no analytics, and writes only user preferences. Power history remains in memory.

## Development notes

The UI depends on a `TelemetryProviding` protocol, so previews and tests can use deterministic mock snapshots. Sampling is serialized, refresh intervals are conservative, polling pauses on request, and missing properties never crash the app.
