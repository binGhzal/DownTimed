# DownTimed Native iOS Foundation Implementation Plan

> **Superseded execution sequence (2026-07-15):** Retained as implementation
> history. Do not execute unchecked tasks from this file. Continue with the
> [approved release-one foundation plan](2026-07-15-approved-release-one-foundation.md),
> which records the approved private-only decisions and current persistence
> evidence gate.

> **Historical status snapshot (2026-07-14):** This paragraph records what was
> open on that date; it is not current work state. Use the canonical
> [agent handoff](../../docs/agent-handoff.md) for current evidence. Tasks 1–2
> and the adaptive tracker shell had
> advanced beyond this original foundation plan. The SwiftData V3 adapter is a
> tested comparison implementation but failed the migration-recovery and
> bounded-query production gates. `DownTimedCoreDataStore` is the active second
> prototype. Its generation migration now fails closed around live-store
> leases, occupied targets and sidecars, manifest uncertainty, snapshot lifetime,
> and recovery rebinding. Safe active opens validate the current manifest while
> retaining a shared lease; a versioned attempt journal fingerprints the exact
> verified SQLite family and gates explicit adopt/discard recovery, including
> the manifest-ahead/preparing crash window. Checked-in models, process-crash and filesystem-
> durability proof, shared repository semantics, and bounded-load proof were
> still open at that snapshot. Full Capture persistence/UI
> must wait for that comparison rather than extending SwiftData to V4. The
> normative current decision is
> `DEC-STORE-001` in
> [Product scope and decisions](../Product/00-scope-and-decisions.md).

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver the first runnable DownTimed SwiftUI application for iPhone and iPad with the approved Library, Enjoying, and Logbook system, deterministic in-memory data, a pure Swift core package, and repeatable Xcode builds and tests.

**Architecture:** A thin universal SwiftUI app target hosts package-owned scene composition and adaptive navigation. `DownTimedPackage` owns stable domain values, application projections, commands, and a test-only actor-isolated in-memory adapter; app views consume protocol interfaces without SwiftData, CloudKit, provider calls, or persistence objects. Compact scenes use three independent navigation stacks, while regular-width iPad scenes use a `NavigationSplitView` backed by the same stable IDs.

**Tech Stack:** Xcode 27, Swift 6.4 strict concurrency, iOS/iPadOS 26.0 minimum, SwiftUI, Observation, Foundation, Swift Testing, XCTest/XCUITest, SF Symbols, asset catalogs, and XcodeBuildMCP.

## Global Constraints

- Product targets are iOS and iPadOS only; there is no Mac, web, Player, Planner, widget, share, notification, or CarPlay target in this milestone.
- The deployment target is exactly iOS 26.0 and iPadOS 26.0.
- The application bundle identifier is exactly `app.bizarre.downtimed`; no CloudKit container, App Group, or entitlements file exists in this milestone.
- Use system San Francisco typography, semantic system colors, native navigation/tab/search/menu/sheet controls, and device-driven light/dark appearance.
- Lime `#C6FF24` is the sole non-neutral interface tint and is never a content background, card system, headline color, glow, or gradient.
- Liquid Glass belongs only to system navigation and control layers; content rows remain standard SwiftUI lists and sections.
- Routes contain stable typed IDs only. Feature views never import SwiftData, CloudKit, or a persistence model.
- Every behavior change follows a witnessed red-green-refactor cycle. Generated Xcode scaffolding, asset catalogs, and configuration files are the only non-behavioral exceptions.
- All fixture clocks, identifiers, titles, progress, and dates are deterministic. No live network, account, database, or provider is used.
- Legacy source remains isolated in the archived repository. No file may cross
  into the native repository without an explicit migration inventory approving
  that exact file. Never stage `.superpowers/` or use blanket staging/cleanup
  commands.
- Cover art must be newly generated, separately exported, rights-reviewed, and listed in `DesignSources/AssetLedger.md`; do not crop or ship any composite mockup or third-party artwork.

---

### Task 1: Pure Swift domain contracts

**Files:**
- Create: `DownTimedPackage/Package.swift`
- Create: `DownTimedPackage/Sources/DownTimedDomain/StableID.swift`
- Create: `DownTimedPackage/Sources/DownTimedDomain/TrackerModels.swift`
- Create: `DownTimedPackage/Tests/DownTimedDomainTests/StableIDTests.swift`
- Create: `DownTimedPackage/Tests/DownTimedDomainTests/LifecycleOrthogonalityTests.swift`

**Interfaces:**
- Consumes: Foundation `UUID`, `Date`, and the locked lifecycle invariants in [Architecture](../Architecture.md).
- Produces: `StableID<Tag>`, typed ID aliases, `ContentKind`, `LibraryVisibility`, `ListEntryState`, `TrackingSessionState`, and `TrackerItemState` for later application and app targets.

- [x] **Step 1: Create the package manifest and failing stable-ID test**

```swift
// Package.swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "DownTimedPackage",
  platforms: [.iOS(.v26)],
  products: [
    .library(name: "DownTimedDomain", targets: ["DownTimedDomain"]),
  ],
  targets: [
    .target(name: "DownTimedDomain"),
    .testTarget(name: "DownTimedDomainTests", dependencies: ["DownTimedDomain"]),
  ],
  swiftLanguageModes: [.v6]
)
```

```swift
import Foundation
import Testing
@testable import DownTimedDomain

@Test func typedIdentifierRoundTripsWithoutLosingIdentity() throws {
  let raw = UUID(uuidString: "00000000-0000-0000-0000-000000000101")!
  let original = LibraryItemID(rawValue: raw)
  let data = try JSONEncoder().encode(original)
  #expect(try JSONDecoder().decode(LibraryItemID.self, from: data) == original)
}
```

- [x] **Step 2: Run the domain test and verify RED**

Run:

```bash
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer \
  swift test --package-path DownTimedPackage \
  --filter typedIdentifierRoundTripsWithoutLosingIdentity
```

Expected: compilation fails because `LibraryItemID` does not exist.

- [x] **Step 3: Implement typed stable IDs minimally**

```swift
import Foundation

@frozen
public struct StableID<Tag: Sendable>: RawRepresentable, Codable, Hashable, Sendable {
  public let rawValue: UUID

  public init(rawValue: UUID) { self.rawValue = rawValue }
  public init() { self.rawValue = UUID() }
}

public enum ContentRecordTag: Sendable {}
public enum LibraryItemTag: Sendable {}
public enum ListTag: Sendable {}
public enum TrackingSessionTag: Sendable {}
public enum ProgressEventTag: Sendable {}
public enum LogEventTag: Sendable {}
public enum CommandTag: Sendable {}

public typealias ContentRecordID = StableID<ContentRecordTag>
public typealias LibraryItemID = StableID<LibraryItemTag>
public typealias ListID = StableID<ListTag>
public typealias TrackingSessionID = StableID<TrackingSessionTag>
public typealias ProgressEventID = StableID<ProgressEventTag>
public typealias LogEventID = StableID<LogEventTag>
public typealias CommandID = StableID<CommandTag>
```

- [x] **Step 4: Run the stable-ID test and verify GREEN**

Run the command from Step 2. Expected: one passing test and no warnings.

- [x] **Step 5: Write the failing lifecycle-orthogonality test**

```swift
import Testing
@testable import DownTimedDomain

@Test func filingAListEntryDoesNotChangeTrackingOrHistory() {
  let initial = TrackerItemState(
    libraryVisibility: .active,
    listEntryState: .active,
    trackingState: .paused,
    logEventCount: 3
  )
  let updated = initial.settingListEntryState(.completed)
  #expect(updated.listEntryState == .completed)
  #expect(updated.libraryVisibility == .active)
  #expect(updated.trackingState == .paused)
  #expect(updated.logEventCount == 3)
}
```

- [x] **Step 6: Run the lifecycle test and verify RED**

Expected: compilation fails because the lifecycle types do not exist.

- [x] **Step 7: Implement the closed lifecycle values and copy-on-write transition**

```swift
public enum ContentKind: String, Codable, CaseIterable, Sendable {
  case book, audiobook, movie, television, game, album, podcast
}

public enum LibraryVisibility: String, Codable, Sendable {
  case active, archived, trashed
}

public enum ListEntryState: String, Codable, Sendable {
  case active, completed, hidden
}

public enum TrackingSessionState: String, Codable, Sendable {
  case planned, active, paused, completed, abandoned, cancelled
}

public struct TrackerItemState: Equatable, Sendable {
  public var libraryVisibility: LibraryVisibility
  public var listEntryState: ListEntryState
  public var trackingState: TrackingSessionState?
  public var logEventCount: Int

  public init(
    libraryVisibility: LibraryVisibility,
    listEntryState: ListEntryState,
    trackingState: TrackingSessionState?,
    logEventCount: Int
  ) {
    self.libraryVisibility = libraryVisibility
    self.listEntryState = listEntryState
    self.trackingState = trackingState
    self.logEventCount = logEventCount
  }

  public func settingListEntryState(_ state: ListEntryState) -> Self {
    var copy = self
    copy.listEntryState = state
    return copy
  }
}
```

- [x] **Step 8: Run all package tests and commit Task 1 paths only**

Expected: domain tests pass with zero warnings.

---

### Task 2: Application projections, deterministic fixtures, and idempotent adapter

**Files:**
- Modify: `DownTimedPackage/Package.swift`
- Create: `DownTimedPackage/Sources/DownTimedApplication/TrackerProjections.swift`
- Create: `DownTimedPackage/Sources/DownTimedApplication/TrackerService.swift`
- Create: `DownTimedPackage/Sources/DownTimedTestSupport/PreviewFixture.swift`
- Create: `DownTimedPackage/Tests/DownTimedApplicationTests/FixtureProjectionTests.swift`
- Create: `DownTimedPackage/Tests/DownTimedApplicationTests/IdempotentReceiptTests.swift`

**Interfaces:**
- Consumes: Task 1 typed IDs and lifecycle values.
- Produces: `TrackerQuerying`, `TrackerCommanding`, `LibraryHomeSnapshot`, `EnjoyingSnapshot`, `LogbookSnapshot`, `CaptureItemCommand`, `CommandReceipt`, `InMemoryTrackerService`, and `PreviewFixture.canonical`.

- [ ] **Step 1: Write a failing coherent-projection test**

First expand `Package.swift` with `DownTimedApplication`,
`DownTimedTestSupport`, and `DownTimedApplicationTests` products/targets at the
same time their real source and test files are introduced. Do not create empty
placeholder targets during Task 1.

```swift
import Testing
@testable import DownTimedApplication
import DownTimedTestSupport

@Test func canonicalSessionAppearsConsistentlyAcrossTabs() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let library = try await service.libraryHome()
  let enjoying = try await service.enjoying()
  #expect(library.upNext?.itemID == enjoying.continueItem?.itemID)
  #expect(library.upNext?.progressFraction == 0.36)
  #expect(enjoying.continueItem?.progressFraction == 0.36)
}
```

- [ ] **Step 2: Run the test and verify RED because projection/service types are absent**

- [ ] **Step 3: Implement immutable projections and query protocol**

```swift
import Foundation
import DownTimedDomain

public struct MediaSummary: Identifiable, Equatable, Sendable {
  public let id: LibraryItemID
  public var itemID: LibraryItemID { id }
  public let title: String
  public let subtitle: String
  public let detail: String
  public let kind: ContentKind
  public let progressFraction: Double?
  public let assetName: String
}

public struct ListSummary: Identifiable, Equatable, Sendable {
  public let id: ListID
  public let title: String
  public let count: Int
  public let systemImage: String
}

public struct LibraryHomeSnapshot: Equatable, Sendable {
  public let upNext: MediaSummary?
  public let lists: [ListSummary]
  public let recentlyActive: [MediaSummary]
}

public struct EnjoyingSnapshot: Equatable, Sendable {
  public let continueItem: MediaSummary?
  public let inProgress: [MediaSummary]
  public let paused: [MediaSummary]
}

public struct LogbookEntry: Identifiable, Equatable, Sendable {
  public let id: LogEventID
  public let itemID: LibraryItemID
  public let title: String
  public let eventDescription: String
  public let date: Date
  public let kind: ContentKind
  public let assetName: String
}

public struct LogbookSection: Identifiable, Equatable, Sendable {
  public let id: String
  public let title: String
  public let entries: [LogbookEntry]
}

public struct LogbookSnapshot: Equatable, Sendable {
  public let sections: [LogbookSection]
  public let monthSummary: String
  public let yearSummary: String
}

public protocol TrackerQuerying: Sendable {
  func libraryHome() async throws -> LibraryHomeSnapshot
  func enjoying() async throws -> EnjoyingSnapshot
  func logbook() async throws -> LogbookSnapshot
}
```

Every public projection and fixture value has an explicit public initializer;
do not rely on internal memberwise initializers across package targets.

- [ ] **Step 4: Implement the deterministic fixture and actor query adapter**

Use fixed identifiers beginning at `00000000-0000-0000-0000-000000000101`, fixed time `2026-07-13T21:41:00+04:00`, and one coherent title `Harbor of Paper Suns` at chapter 5 of 14 and 36 percent. The list counts are 12, 8, 15, 9, and 6. In-progress titles are `Northbound Static`, `Mosslight Circuit`, and `Copper Sky`; paused is empty. Logbook contains four Today, three Yesterday, and two July 10 entries.

Keep the dependency graph acyclic: `DownTimedApplication` owns the public,
Sendable fixture-input value consumed by `InMemoryTrackerService`;
`DownTimedTestSupport` depends on Application and exposes
`PreviewFixture.canonical`. Application must never import TestSupport. Build all
dates from the fixed instant and `Asia/Dubai` calendar without shared mutable
formatter state. The canonical fixture must be byte-for-byte deterministic.

- [ ] **Step 5: Run the coherent-projection test and verify GREEN**

- [ ] **Step 6: Write a failing idempotent-receipt test**

```swift
@Test func repeatedCommandIDReturnsTheOriginalReceipt() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let command = CaptureItemCommand(
    id: CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000901")!),
    title: "Signal in the Reeds",
    kind: .book
  )
  let first = try await service.capture(command)
  let second = try await service.capture(command)
  #expect(second == first)
  #expect(try await service.libraryHome().recentlyActive.filter { $0.title == command.title }.count == 1)
}
```

- [ ] **Step 7: Implement `TrackerCommanding`, capture command/receipt, and receipt replay inside the actor**

The actor stores receipts by `CommandID`; it checks that dictionary before mutation, appends one item once, stores the immutable receipt, and returns the stored receipt on retries.
Derive the captured item ID deterministically from the command UUID so the
fixture-driven test output does not introduce randomness.

- [ ] **Step 8: Run all package tests and commit Task 2 paths only**

Expected: all package tests pass with zero warnings under Swift 6 strict concurrency.

---

### Task 3: Harden the XcodeBuildMCP scaffold, bootstrap, routing, and adaptive native shell

**Files:**
- Inspect/modify: `DownTimed.xcworkspace/**`
- Inspect/modify: `DownTimed.xcodeproj/**`
- Inspect/modify: `Config/Shared.xcconfig`
- Inspect/modify: `Config/Debug.xcconfig`
- Inspect/modify: `Config/Release.xcconfig`
- Inspect/modify: `Config/Tests.xcconfig`
- Modify: `DownTimed/DownTimedApp.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/App/AppEnvironment.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/App/RootPhase.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/App/RootScene.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Navigation/AppTab.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Navigation/AppRoute.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Navigation/SheetDestination.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Navigation/SceneRouter.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Features/Shell/CompactRootView.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Features/Shell/RegularRootView.swift`
- Create: `DownTimedPackage/Tests/DownTimedFeatureTests/AppTabTests.swift`
- Create: `DownTimedPackage/Tests/DownTimedFeatureTests/NavigationTests.swift`

**Interfaces:**
- Consumes: `TrackerQuerying` and `TrackerCommanding` from Task 2. Feature tests consume `InMemoryTrackerService` and `PreviewFixture.canonical` by depending on TestSupport directly; the feature and app targets never do.
- Produces: one thin universal `DownTimed` app target, package-owned feature tests, `DownTimedUITests`, shared `DownTimed` and `DownTimed-CI` schemes, `AppTab`, typed routes, and compact/regular scene shells.

- [ ] **Step 1: Inspect and harden the existing XcodeBuildMCP scaffold and configurations**

The checked-in `DownTimed.xcworkspace` and `DownTimed.xcodeproj` scaffold already exists. Inspect it through XcodeBuildMCP rather than recreating it, then harden the app target to use `PRODUCT_BUNDLE_IDENTIFIER = app.bizarre.downtimed`, `IPHONEOS_DEPLOYMENT_TARGET = 26.0`, `SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY = complete`, generated Info.plist, iPhone+iPad device family, no unapproved capabilities, and the local `DownTimedPackage` dependency. Do not add external packages or a project generator.

- [ ] **Step 2: Write failing app-tab and route tests**

```swift
import Testing
import DownTimedDomain
@testable import DownTimedFeature

@Test func releaseOneContainsExactlyThreeTabs() {
  #expect(AppTab.allCases == [.library, .enjoying, .logbook])
}

@Test func itemRouteRoundTripsWithStableIdentifier() throws {
  let id = LibraryItemID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)
  let route = AppRoute.item(id: id)
  #expect(try JSONDecoder().decode(AppRoute.self, from: JSONEncoder().encode(route)) == route)
}
```

- [ ] **Step 3: Run `DownTimedTests` and verify RED because tab/routes are absent**

- [ ] **Step 4: Implement exact tab, route, sheet, and per-scene router contracts**

```swift
enum AppTab: String, CaseIterable, Codable, Hashable {
  case library, enjoying, logbook
}

enum AppRoute: Codable, Hashable {
  case pile
  case list(id: ListID)
  case item(id: LibraryItemID)
  case trackingSession(id: TrackingSessionID)
  case logEvent(id: LogEventID)
  case dataManagement
  case settings
}

enum SheetDestination: Identifiable, Hashable {
  case capture
  case updateProgress(TrackingSessionID)
  case editLogEvent(LogEventID)
  var id: String { String(describing: self) }
}

@MainActor @Observable
final class SceneRouter {
  var selectedTab: AppTab = .library
  var libraryPath: [AppRoute] = []
  var enjoyingPath: [AppRoute] = []
  var logbookPath: [AppRoute] = []
  var sheet: SheetDestination?
  var selectedSidebarDestination: SidebarDestination? = .library
  var selectedItemID: LibraryItemID?
  var columnVisibility: NavigationSplitViewVisibility = .all
}
```

- [ ] **Step 5: Implement bootstrap and dependency injection**

`AppEnvironment` holds protocol-typed query/command services and is accepted by
the package-owned feature composition. Feature tests create the canonical
in-memory service once through their direct `DownTimedTestSupport` dependency
and inject it. The Xcode app target remains a thin `ContentView` host and never
depends on TestSupport. Until a selected production store exists, both Debug and
Release app builds present the same honest onboarding/empty-local shell while
retaining the real navigation hierarchy. `RootPhase` supports `launching`,
`onboarding`, `readyLocal`, and `failed(message:)`; tests may enter `readyLocal`
with an injected environment without pretending persistence or cloud exists.

- [ ] **Step 6: Implement adaptive shell**

Compact width uses a `TabView` with one independent `NavigationStack` per tab.
Regular width uses `NavigationSplitView` whose three primary destinations are
Library, Enjoying, and Logbook; Pile and Lists are nested Library destinations,
not additional peers. Collection content and detail use stable IDs. Use
`horizontalSizeClass`, usable width, and accessibility Dynamic Type to select
composition; compact iPad multitasking uses the tab shell.

- [ ] **Step 7: Run app tests and build both simulator destinations**

Use XcodeBuildMCP after setting project, `DownTimed-CI` scheme, Debug configuration, and the iPhone 17 Pro simulator. Repeat with iPad Pro 13-inch (M5). Expected: zero compiler errors and zero strict-concurrency warnings.

- [ ] **Step 8: Commit Task 3 paths only**

---

### Task 4: Native Library, Enjoying, and Logbook screens with approved assets

**Files:**
- Create: `DownTimedPackage/Sources/DownTimedFeature/Features/Library/LibraryView.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Features/Enjoying/EnjoyingView.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Features/Logbook/LogbookView.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Features/ItemDetail/ItemDetailView.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Features/Capture/CaptureView.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Components/MediaRow.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/Components/ProgressAccessibility.swift`
- Create: `DownTimedPackage/Sources/DownTimedFeature/DesignSystem/DownTimedTint.swift`
- Create: `DownTimed/Assets.xcassets/**`
- Create: `DesignSources/AssetLedger.md`
- Create: `DownTimedPackage/Tests/DownTimedFeatureTests/ProgressAccessibilityTests.swift`
- Create: `DownTimedUITests/TrackerShellUITests.swift`

**Interfaces:**
- Consumes: Task 2 projections and Task 3 routing/presentation interfaces.
- Produces: functional roots matching all three approved mockups as one system, original cover assets, semantic accessibility output, and stable UI identifiers.

- [ ] **Step 1: Generate and ledger separate original cover assets**

Generate individual rights-safe covers for the fixture titles. No image may contain a real title, actor, character, franchise logo, copyrighted jacket design, or recognizable comparator styling. Record filename, fixture title, prompt, generation date, tool, rights review, and consuming view in `DesignSources/AssetLedger.md`; import only approved files into `Assets.xcassets`.

- [ ] **Step 2: Write a failing progress accessibility test**

```swift
@Test func knownBookProgressSpeaksUnitTotalAndPercentage() {
  #expect(
    ProgressAccessibility.value(current: 5, total: 14, unit: "chapters") ==
      "5 of 14 chapters, 36 percent"
  )
}
```

- [ ] **Step 3: Run the test and verify RED, then implement the formatter and verify GREEN**

The formatter rounds only the spoken percentage, distinguishes unknown totals, and never relies on lime alone to communicate state.

- [ ] **Step 4: Implement Library with native list hierarchy**

Use `NavigationStack`, large `Library` title, searchable content, native toolbar Search/Add, and standard `List` sections for Up Next, Your Lists, and Recently Active. `See All` for Up Next selects Enjoying; `See All` for Recently Active selects Logbook. Rows navigate by `LibraryItemID`. Use identifiers beginning `dt.library.*` from the architecture preflight.

- [ ] **Step 5: Implement Enjoying with native progress and contextual Quick Log**

Use Continue, In Progress, and Paused sections. Use standard `ProgressView` and
object-specific controls. Present **Log Now** and **Choose Date…** from an
item/session context that already supplies an unambiguous `LibraryItemID`;
submit a `QuickLogCommand` with the validated date-only occurrence directly and
refresh Logbook without creating or changing a session. `Log Now` derives
today from one captured clock/timezone pair. `Choose Date…` uses the native
date-only picker, bounded through today, in an iPhone sheet or iPad anchored
adaptive popover. Do not route Quick Log through `.capture`, because that
destination means **Add to Library**. Do not add a global
`tabViewBottomAccessory` until a separate design defines how it chooses a
subject without ambiguity. Cancel restores focus. Do not implement custom
glass cards, a custom calendar, or a custom floating tab bar.

- [ ] **Step 6: Implement Logbook with native filtering and textual statistics**

Use date-grouped `List` sections, a native scope picker/menu, Search and date-filter toolbar items, rows navigating by `LogEventID`, and plain text month/year summaries. The entire app follows system appearance; Logbook is not forced dark.

- [ ] **Step 7: Add item detail and capture sheets for the visible main journey**

Item detail displays title, kind, progress, and fixture history. Capture accepts a title and content kind, submits one idempotent `CaptureItemCommand`, shows success, dismisses, and refreshes Library. No provider search or persistence claim appears.

- [ ] **Step 8: Add XCUITests for tabs, navigation, Quick Log, and compact/regular composition**

Use semantic identifiers `dt.root`, `dt.tab.library`, `dt.tab.enjoying`,
`dt.tab.logbook`, the item/session-scoped Log Now and Choose Date controls,
`dt.quick-log.date`, `dt.quick-log.cancel`, `dt.quick-log.commit`,
`dt.ipad.sidebar`, `dt.ipad.collection`, and `dt.ipad.detail`. Run the same
fixture on iPhone and iPad.

- [ ] **Step 9: Run app/unit/UI tests and commit Task 4 paths only**

---

### Task 5: CI, design QA, accessibility QA, and native-repo handoff

**Files:**
- Create: `ci/build.sh`
- Create: `ci/test-unit.sh`
- Create: `ci/test-ui.sh`
- Create: `README.md`
- Create: `design-qa.md`
- Modify: `Documentation/Architecture.md`
- Modify: `Documentation/Product/README.md`

**Interfaces:**
- Consumes: all prior tasks and the three selected ImageGen references.
- Produces: repeatable local commands, verified simulator evidence, a reference-vs-runtime QA gate, and an honest milestone record.

- [ ] **Step 1: Add command-local Xcode scripts**

Every script sets `DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer`, uses `.build/DerivedData`, and never changes machine-wide `xcode-select`. Unit tests run the package and app tests. UI tests run named iPhone and iPad destinations.

- [ ] **Step 2: Use XcodeBuildMCP to build, test, install, and launch on iPhone 17 Pro**

After launch, inspect the runtime UI tree, traverse all three tabs, open/dismiss Quick Log, open an item, and capture light and dark screenshots.

- [ ] **Step 3: Repeat build, test, launch, and UI inspection on iPad Pro 13-inch (M5)**

Verify sidebar/collection/detail behavior and compact-width fallback without losing selection.

- [ ] **Step 4: Run accessibility audits and stress launches**

Run loaded, empty, and error states; XXXL accessibility text; Reduce Transparency; Increase Contrast; Differentiate Without Color; RTL; keyboard focus; and VoiceOver semantics where simulator automation supports them. Record unavailable physical-device checks as open release evidence rather than passing them.

- [ ] **Step 5: Perform blocking visual QA**

Place each selected reference beside the matching runtime screenshot at the same viewport and state. Record spacing, clipping, typography, surface, tint, symbol, and content-density differences in `design-qa.md`. Fix every P0/P1/P2 issue and repeat until the file states `final result: passed`; retain only P3 polish notes.

- [ ] **Step 6: Run final verification commands**

```bash
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer \
  swift test --package-path DownTimedPackage
```

Then run the complete iPhone and iPad `DownTimed-CI` test actions through XcodeBuildMCP. Record exact test counts and failures.

- [ ] **Step 7: Request whole-branch code review and fix all Critical/Important findings**

- [ ] **Step 8: Update native README and product status truthfully**

State that Phase 1 is an in-memory native foundation, not production persistence, cloud sync, provider search, import/export, or release completion. Include bundle ID, deployment target, toolchain, build/test commands, remaining topology gates, and asset provenance.

- [ ] **Step 9: Commit Task 5 paths only and present branch-integration options**

Keep legacy executable source isolated in the archived repository. Any future
migration or unarchive operation requires a new file-specific review; signing
and entitlements remain separately authorized release work.
