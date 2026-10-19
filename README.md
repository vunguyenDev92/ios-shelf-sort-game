# ShelfSort

ShelfSort is an XcodeGen-based iOS project. The repository is designed to build without Firebase credentials; local Firebase configuration is optional and ignored by Git.

## Requirements

- macOS with Xcode and `xcodebuild`
- XcodeGen 2.42.0 or newer
- An available iOS Simulator for tests
- The volume containing this checkout must be mounted

`project.yml` is the source of truth. `ShelfSort.xcodeproj/` and build output are generated and ignored; do not edit the generated project directly.

## Project-local build storage

All project build artifacts and Swift Package data are kept under the checkout's `build/` directory:

```text
build/
├── DerivedData/
├── SourcePackages/
└── PackageCache/
```

This keeps Development Firebase and other Swift Package checkouts on the same volume as the project instead of the default Xcode locations under the user home directory. The Makefile and CI wrapper pass these paths to every `xcodebuild` invocation.

The generated Xcode workspace also requests `build/DerivedData` as its workspace-relative DerivedData location, so opening `ShelfSort.xcodeproj` and using Run in Xcode follows the project-local DerivedData path. Swift Package resolution from the Xcode GUI may still use Xcode's package cache behavior; run `make resolve` before opening Xcode when you need deterministic project-local package checkout and cache paths. The Makefile resolves packages explicitly before build and then skips package updates during that build.

## Commands

```sh
make bootstrap       # Check Xcode command-line tools and XcodeGen
make generate        # Generate ShelfSort.xcodeproj and workspace settings
make resolve         # Resolve Swift Packages into build/SourcePackages
make build           # Build the Development scheme for a generic simulator
make test            # Run the test plan on a selected simulator
make build-device    # Build for a generic iOS device without signing
make ci              # Run CI test and device-build workflow
make clean           # Remove only this project's build/ directory
```

Optional simulator selection:

```sh
SIMULATOR_UDID=<udid> make test
SIMULATOR_NAME="iPhone 17" make test
```

All paths can be overridden for a different mounted workspace or CI volume:

```sh
make ARTIFACT_ROOT=/path/to/build build
make DERIVED_DATA=/path/to/DerivedData \
     SOURCE_PACKAGES=/path/to/SourcePackages \
     PACKAGE_CACHE=/path/to/PackageCache build

ARTIFACT_ROOT=/path/to/build \
DERIVED_DATA_PATH=/path/to/DerivedData \
SOURCE_PACKAGES_PATH=/path/to/SourcePackages \
PACKAGE_CACHE_PATH=/path/to/PackageCache \
make ci
```

For the normal checkout, omit these overrides: the defaults are already inside the repository on the mounted volume.

## Firebase Development configuration

Firebase is configured only for the local Development/Debug workflow when the ignored files are present:

- `Configuration/Firebase/GoogleService-Info-Development.plist`
- `Configuration/Local.xcconfig` (optional local overrides)

The Development bundle identifier and Firebase plist must belong to the same Firebase iOS app. Production remains disabled until its own valid configuration is supplied. Never copy credentials, plist files, identifiers, or API keys from another application. See [Configuration/Firebase/README.md](Configuration/Firebase/README.md) for the complete setup and CI guidance.

## Cleaning old system cache

`make clean` removes only this checkout's `build/` directory. It does not remove Xcode data belonging to other projects. Before removing old data from `~/Library/Developer/Xcode`, stop Xcode and build processes, inspect exact paths and sizes, and remove only stale paths confirmed to belong to this project. Do not delete the entire shared DerivedData or Swift Package cache without checking its contents first.
