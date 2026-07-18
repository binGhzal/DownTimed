# DownTimed

DownTimed is a native personal downtime tracker for iPhone and iPad. The first
release centers on three system-native destinations: Library, Enjoying, and
Logbook.

## Development requirements

- Xcode 27 for the current development workspace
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
- `DownTimedShippingUITests/` — fixture-free production-composition XCUITest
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

The current tree is a tested foundation, not a release candidate. Production
composes the generation-bound Core Data bootstrap. The failed SwiftData adapter
remains comparison evidence only, and `DownTimedTestSupport` is isolated to the
nonshipping UI-test host. The production schema/private-cloud topology, complete
release-one workflows, accepted App Store toolchain, signed archive, and
TestFlight/App Store evidence remain unresolved gates.

The current machine uses Xcode 27 beta for development verification. Before
submission, rerun release gates with a non-beta Xcode version accepted by App
Store Connect and an iOS 26 runtime or supported physical device.

## Verify

Use XcodeBuildMCP for workspace builds, simulator tests, launches, screenshots,
and UI automation. `DownTimed-CI` runs deterministic fixture journeys;
`DownTimed-Shipping-UI` launches the real production composition without test
fixtures or launch arguments.

Use the checked-in release-validation entrypoint for the complete local gate.
It requires every workspace, scheme, test-plan, and simulator destination input,
then runs host package tests, `DownTimed-CI`, and `DownTimed-Shipping-UI` in that
order with one build/test worker. It stops at the first failure, does not update
package dependencies, and does not require a signing identity:

```sh
scripts/validate-release.sh \
  --validation-mode development \
  --developer-dir /Applications/Xcode-beta.app/Contents/Developer \
  --workspace "$PWD/DownTimed.xcworkspace" \
  --ci-scheme DownTimed-CI \
  --ci-test-plan DownTimed \
  --shipping-scheme DownTimed-Shipping-UI \
  --shipping-test-plan DownTimedShippingUI \
  --destination 'platform=iOS Simulator,id=<SIMULATOR-UUID>' \
  --evidence-directory '<ABSOLUTE-EVIDENCE-DIRECTORY>'
```

Replace `--developer-dir` with the App Store-accepted Xcode installation for
submission evidence. Choose a new absolute evidence directory for each run. The
script writes deterministic CI and shipping `.xcresult` bundles plus compact JSON
test summaries there and refuses to overwrite prior evidence. This local test
output does not select a durable archive-retention location.
`scripts/validate-release.sh --help` documents all inputs; `--dry-run` prints the
exact command plan without executing tests.
