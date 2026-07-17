# DownTimed

DownTimed is a native personal downtime tracker for iPhone and iPad. The first
release centers on three system-native destinations: Library, Enjoying, and
Logbook.

## Requirements

- Xcode 27
- iOS/iPadOS 26.0 or later
- Swift 6

Open `DownTimed.xcworkspace`, not the project file. The app bundle identifier is
`app.bizarre.downtimed`.

## Repository layout

- `DownTimed/` — minimal application entry point, app resources, and test plan
- `DownTimedPackage/Sources/DownTimedDomain/` — stable domain contracts
- `DownTimedPackage/Sources/DownTimedFeature/` — SwiftUI feature composition
- `DownTimedPackage/Tests/` — Swift Testing suites
- `DownTimedUITests/` — XCUITest journeys and accessibility checks
- `Config/` — checked-in build settings; no entitlements are enabled yet
- `Documentation/` — authoritative architecture, flows, pseudocode, and QA policy

The web implementation and its build history are preserved separately in the
[DownTimed-Legacy-Web archive](https://github.com/binGhzal/DownTimed-Legacy-Web);
none of its runtime packages, assets, fonts, caches, or local state are
dependencies of this app.

Current implementation work follows the
[approved release-one foundation plan](Documentation/Plans/2026-07-15-approved-release-one-foundation.md).
Resume from the canonical [agent handoff](docs/agent-handoff.md), which records
the exact dirty-worktree snapshot, current verification, blockers, and first
unfinished action.

The current tree is a tested prototype, not a release candidate. Core Data is
the selected local transactional engine, but the app still opens the failed
SwiftData comparison adapter because the production generation-bound Core Data
factory is not implemented. The Release graph still links test support, and the
production schema/private-cloud topology remains a separate unresolved gate.

## Verify

Use XcodeBuildMCP for workspace builds, simulator tests, launches, screenshots,
and UI automation. The package can also be verified directly:

```sh
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer \
  swift test --package-path DownTimedPackage
```
