# Build GridWave

For everyday use, [download the universal DMG](https://github.com/WenyuGao1/GridWave/releases/tag/v1.0.0-preview.1). These instructions are for developers.

## Public preview

The project uses SwiftUI, Swift Charts, WidgetKit, App Intents, MapKit and AppKit. The deployment target is macOS 14. The build was tested with Xcode 27.2. Use a recent Xcode with Icon Composer support and Python 3 for the packaging checks.

```sh
Scripts/preview.sh
open .build/Preview/Build/Products/Release/GridWave.app
```

This command builds arm64 and x86_64 copies of both targets. It uses ad-hoc signing and checks the sandbox entitlements. No personal certificate or provisioning profile is bundled. The app and extension keep separate caches and preferences. Widgets use their own timeline and refresh intent. A personal EIA key entered in the app may be unavailable to a widget.

To create a disk image, use an isolated Python environment for the two Finder layout packages.

```sh
python3 -m venv .build/packaging
source .build/packaging/bin/activate
python3 -m pip install ds-store==1.3.1 mac-alias==2.2.2
Scripts/package.sh
```

The script prints the path to a new DMG and its SHA-256 checksum. The DMG contains the app, its widget extension and a link to Applications.

## Development build

The original Xcode settings and local installation script target the maintainer's Apple Development identity. To use your own team, update the signing settings for both targets, the group identifier in Shared/Model.swift and the matching entitlements. The original local install script checks the maintainer's identifiers. Use the preview build above to run without a signing team.

With development signing configured, run `Scripts/build.sh Debug test`. The test suite uses local fixtures. The chart and widget previews are saved under .build.

## Project guide

- **App** contains the dashboard, menu bar, map, comparisons and settings.
- **Widget** defines the timeline and layout for four widget sizes.
- **Shared** handles providers, units, timestamps, caching and the refresh intent.
- **Resources** includes the region index, bilingual strings, layered icon and historical data.
- **Tests** covers parsing, cache behaviour, unavailable data, widget rendering and refresh.

See [methodology](METHODOLOGY.md), [coverage](REGIONS.md) and [third-party data terms](DATA_SOURCES.md). Keep keys, personal signing files and data caches out of Git.
