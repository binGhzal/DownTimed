# DownTimed Native Architecture

Status: normative target architecture
Platform: iOS and iPadOS 26.0 or later
Toolchain: Xcode 27, Swift 6 with complete strict-concurrency checking
Bundle identifier: `app.bizarre.downtimed`

This document is the implementation boundary for the native repository. The
detailed product requirements remain in [Product](Product/README.md), and the
current execution sequence is in the
[native foundation plan](Plans/native-ios-foundation.md). If implementation and
this document disagree, stop and resolve the architecture rather than creating
a second source of truth.

## 1. Locked product and visual boundary

- DownTimed is a universal SwiftUI app for iPhone and iPad. It has no web or
  Mac target.
- Release one is tracker-first and has exactly three primary destinations:
  **Library**, **Enjoying**, and **Logbook**. Player and Planner are separate
  future projects, not hidden tabs or empty targets.
- The app follows the device's system appearance. It uses system typography,
  semantic colors, SF Symbols, native navigation and tab chrome, and standard
  SwiftUI controls.
- Lime `#C6FF24` is the only non-neutral interface tint. It may indicate
  selection or action emphasis; it is not a content background, headline color,
  gradient, glow, or substitute for text/state semantics.
- Liquid Glass is owned by system navigation and control surfaces. Content uses
  native lists, sections, rows, forms, and sheets rather than glass cards or a
  custom tab bar.
- Local/manual capture, tracking, and history work offline. A successful UI
  action means the local transaction committed, never that a provider or cloud
  service responded.

## 2. Repository and workspace structure

`DownTimed.xcworkspace` is the universal workspace and contains the checked-in
`DownTimed.xcodeproj` plus the local `DownTimedPackage` Swift package.

```text
DownTimed/
├── DownTimed.xcworkspace/
├── DownTimed.xcodeproj/
├── Config/
├── DownTimed/                 # thin app lifecycle host and app resources
├── DownTimedUITests/          # end-to-end, adaptive, and accessibility tests
├── DownTimedPackage/
│   ├── Package.swift
│   ├── Sources/
│   │   ├── DownTimedDomain/
│   │   ├── DownTimedApplication/
│   │   ├── DownTimedFeature/
│   │   ├── DownTimedStore/
│   │   ├── DownTimedImportExport/
│   │   ├── DownTimedSync/
│   │   └── DownTimedTestSupport/
│   └── Tests/
├── Documentation/
├── Fixtures/
├── DesignSources/
└── ci/
```

Only targets with implemented, tested behavior are created. No Player,
Planner, widget, share, notification, CarPlay, or other placeholder target is
allowed. The Xcode project is maintained directly with Xcode/XcodeBuildMCP; do
not introduce XcodeGen, Tuist, CocoaPods, or a web wrapper.

Before the production store exists, the app presents an honest onboarding or
empty-local shell and does not link `DownTimedTestSupport`. SwiftPM does not
support conditioning a target dependency on Debug versus Release, so the
feature target must never depend on TestSupport. Feature tests depend on
TestSupport directly and inject the canonical in-memory adapter through public
composition interfaces. Release and Debug app builds therefore share the same
clean dependency graph until a selected `DownTimedStore` adapter exists.

Shared schemes and deterministic configuration belong in source control.
DerivedData, result bundles, user schemes, signing identities, provisioning
profiles, and local overrides do not. Capabilities use explicit minimal
entitlements only in the phase that implements them; an empty entitlement file
is not architecture.

## 3. Layer boundaries and dependency direction

| Layer | Owns | May depend on | Must not depend on |
|---|---|---|---|
| `DownTimedDomain` | Stable typed IDs, immutable values, commands, events, lifecycle rules, merge decisions, and domain errors | Foundation where value semantics require it | SwiftUI, Observation, SwiftData, CloudKit, URLSession, OSLog |
| `DownTimedApplication` | Use cases, repository/service protocols, projections, pagination, command receipts, and orchestration | Domain | SwiftUI or a concrete store/provider |
| `DownTimedStore` | Actor-isolated persistence adapter, transactions, migrations, indexes, projection rebuilds, and store generation | Domain and Application | SwiftUI or provider UI |
| `DownTimedImportExport` | Versioned adapters, staging, bounded parsers/writers, manifests, checksums, dry runs, and rollback receipts | Domain, Application, Foundation/CryptoKit | Feature views or live credentials |
| `DownTimedSync` | Optional private-iCloud/provider adapters, outbox delivery, cursors, shadows, and conflict evidence | Domain, Application, Store protocols | SwiftUI or canonical secret storage |
| `DownTimedTestSupport` | Deterministic clocks/IDs, fixtures, in-memory adapters, and failure injection | The core targets required by tests | Release app linkage |
| `DownTimedFeature` | SwiftUI presentation, typed routing, adaptive composition, accessibility, and feature-local state | Domain and Application protocols | Persistence records, CloudKit records, or provider calls from views |
| App target | App lifecycle, app resources, and composition of the feature root | `DownTimedFeature` and selected bootstrap dependencies | Business rules, duplicated feature UI, or persistence queries |

```mermaid
flowchart TD
  UI["SwiftUI app"] --> Application["DownTimedApplication"]
  UI --> Domain["DownTimedDomain"]
  UI --> Store["Selected DownTimedStore adapter"]
  Application --> Domain
  Store --> Application
  Store --> Domain
  ImportExport["DownTimedImportExport"] --> Application
  ImportExport --> Domain
  Sync["DownTimedSync"] --> Application
  Sync --> Store
  Sync --> Domain
  Tests["Tests"] --> TestSupport["DownTimedTestSupport"]
  TestSupport --> Application
  TestSupport --> Domain
```

`AppBootstrap` constructs one immutable dependency environment. App-wide
services use typed environment keys; feature-local collaborators use initializer
injection. There is no global service locator, and feature views never query a
persistence framework directly.

## 4. Command and transaction contract

Every mutation has a stable command ID. Retrying an acknowledged command
returns the original immutable receipt and cannot duplicate a record or event.

```mermaid
flowchart LR
  Command["Validated command and stable ID"] --> Replay{"Receipt exists?"}
  Replay -->|Yes| Prior["Return original receipt"]
  Replay -->|No| Load["Load aggregate and base revision"]
  Load --> Validate{"Valid and current?"}
  Validate -->|No| Failure["Typed validation or conflict result"]
  Validate -->|Yes| Commit["One local transaction"]
  Commit --> Records["Canonical records and semantic events"]
  Commit --> Projection["Owned projections"]
  Commit --> Outbox["Eligible delivery intents"]
  Commit --> Receipt["Immutable local receipt"]
  Receipt --> UI["Acknowledge saved locally"]
  Outbox -.-> Delivery["Optional background delivery"]
```

Canonical changes, semantic events, transaction-owned projections, eligible
outbox intents, and the receipt commit atomically. Projection notifications and
delivery wakeups happen after commit. Saving any of those pieces in separate
transactions violates the contract.

## 5. SwiftUI state, routing, and adaptive composition

State lives at the narrowest valid owner:

- transient field/editor state stays in the presenting view or a dedicated
  `@MainActor @Observable` workflow model;
- each scene owns its own selected tab, navigation paths, sheet, selection, and
  column visibility through `SceneRouter`;
- `AppBootstrap` owns launch/recovery phase and the dependency environment;
- canonical data stays in the store actor and reaches views as immutable
  application projections with explicit loading, empty, loaded, and failed
  states.

Navigation values contain stable typed IDs only:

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
  case importSession(id: ImportSessionID)
  case dataManagement
  case settings
}
```

Routes never contain model objects, `AnyView`, tokens, file capabilities, or
private payloads. Restoration stores route IDs plus a store-generation digest;
a mismatch returns to a safe root and re-queries the selected ID.

```mermaid
flowchart TD
  Scene["RootScene evaluates usable width and accessibility reflow"] --> Compact{"Compact composition?"}
  Compact -->|Yes| Phone["TabView with independent Library, Enjoying, and Logbook NavigationStacks"]
  Compact -->|No| Pad["NavigationSplitView with sidebar, collection, and detail"]
  Phone --> Shared["Same routes, commands, copy, privacy, and focus rules"]
  Pad --> Shared
  Pad --> Collapse["Narrow iPad multitasking collapses to compact hierarchy"]
```

On iPhone, each tab preserves an independent navigation stack. On iPad, the
three primary sidebar destinations remain Library, Enjoying, and Logbook;
Pile and Lists are nested Library destinations rather than additional peers.
Stable optional selection drives collection/detail. Each window has independent
scene state but shares the store actor. Drag/drop and gestures are accelerators
only—visible, keyboard, VoiceOver, and context-menu alternatives execute the
same commands.

Bootstrap distinguishes launching, protected-data unavailable, migration,
recovery required, onboarding, and ready-local. It never interprets a locked
store, cloud sign-out, hydration delay, or migration failure as an empty store,
and it never resets data automatically.

## 6. Domain identity and orthogonal lifecycles

A stable content record is distinct from its provider identities, library
presence, placements, tracking sessions, progress, and history. External
identity is the full tuple `(provider, namespace, entityKind, regionOrStorefront,
value)`; titles and provider IDs alone are not canonical keys.

Library visibility, placement state, tracking state, and deletion propagation
are separate state machines:

```mermaid
stateDiagram-v2
  state LibraryVisibility {
    [*] --> Active
    Active --> Archived
    Archived --> Active
    Active --> Trashed
    Archived --> Trashed
    Trashed --> Active: restore
  }

  state PlacementLifecycle {
    [*] --> EntryActive
    EntryActive --> EntryCompleted
    EntryCompleted --> EntryActive
    EntryActive --> EntryHidden
    EntryHidden --> EntryActive
  }

  state SessionLifecycle {
    [*] --> Planned
    Planned --> SessionActive
    SessionActive --> Paused
    Paused --> SessionActive
    SessionActive --> Completed
    SessionActive --> Abandoned
    SessionActive --> Cancelled
    Paused --> Completed
    Paused --> Abandoned
    Paused --> Cancelled
  }
```

Permanent deletion is not a fourth `LibraryVisibility` case. It belongs to a
separate canonical Tombstone lifecycle that prevents cross-device resurrection:

```mermaid
stateDiagram-v2
  [*] --> SoftTrashRecoverable
  SoftTrashRecoverable --> PurgeRequestedBarrier: request permanent deletion
  PurgeRequestedBarrier --> SoftTrashRecoverable: higher-generation restore before lock
  PurgeRequestedBarrier --> CompactAntiResurrectionBarrier: verified compaction
```

The invariants are deliberate:

1. Filing or hiding a Pile/list entry does not start, finish, archive, or delete
   a tracking session or history event.
2. Completing a list entry emits history only through an explicit list policy
   and command.
3. Finishing a session does not remove placements; partial completion preserves
   progress unless the person explicitly chooses fill-and-finish.
4. Logbook is a projection of immutable semantic events, not a lifecycle owner.
   Corrections append lineage rather than rewriting history silently.
5. Rewatch, reread, replay, and relisten create successor sessions/events.
6. Archive and recoverable Trash preserve history. Tombstone generation and
   purge barriers govern permanent deletion independently.
7. Every durable record receives a stable UUID before store or provider work.
8. One library item has at most one active tracking session and any number of
   ended sessions.
9. Provider metadata is replaceable; user-authored overrides, accepted identity
   decisions, and history win.
10. Queries are paginated and bounded. Scene state, drafts, and scroll position
    are device state, not canonical sync data.

## 7. Persistence and optional delivery

Domain values remain persistence-neutral. Persistence records are private to
`DownTimedStore`, and one actor owns each store context. The store provides
atomic commands/events/projections/outbox/receipts, revisions, deterministic
projection rebuild, pagination and indexes, forward-only tested migrations,
protected-data handling, consistent export fences, and a store generation for
restoration/import/cloud fencing.

The foundation may use an in-memory adapter but must not describe it as
production persistence. Before freezing a production schema, an evidence spike
must compare managed SwiftData/private CloudKit with a local transactional store
plus explicit `CKSyncEngine` against identical offline, duplicate, relationship,
progress, completion, delete/edit, retry, account-change, migration, and
export/restore scenarios. A candidate that loses data or mixes accounts fails
regardless of convenience.

Cloud, providers, Spotlight, widgets, notifications, and future extensions are
optional delivery/projection systems. They do not own canonical data or block a
local receipt. Destination states—queued, delivering, synced, conflicted,
quarantined, and failed—are separately inspectable.

## 8. Privacy, security, and accessibility gates

Privacy rules:

- library, history, ratings, and notes remain in the protected local store and
  enter private iCloud or a portable artifact only through explicit allowlists;
- credentials, feed secrets, and cryptographic keys live in Keychain and never
  enter models, CloudKit fields, logs, exports, backups, routes, or fixtures;
- imports and exports use protected operation-owned staging, bounded readers,
  checksums/count reconciliation, cancellation, cleanup receipts, and explicit
  recovery capability labels;
- providers declare hosts, purpose, sent/received fields, retention, terms,
  attribution, rate limits, and offline behavior; App Transport Security stays
  enabled unless a host-specific review approves an exception;
- logs omit or mark private titles, notes, ratings, paths, payloads, tokens, and
  identifiers. No analytics SDK ships initially;
- the privacy manifest, App Store disclosures, entitlements, permissions, and
  actual binary behavior must agree before release.

Accessibility rules:

- prefer semantic controls and system containers; interactive targets are at
  least 44 by 44 points;
- support the largest Dynamic Type sizes and accessibility reflow without
  changing command order or meaning;
- state and progress are expressed in text and accessibility values, never by
  lime or artwork alone;
- every drag, swipe, long press, scrub, and context menu has a visible keyboard
  and assistive-technology alternative;
- respect Reduce Motion, Reduce Transparency, Increase Contrast, Differentiate
  Without Color, Bold Text, Button Shapes, Voice Control, Switch Control,
  Assistive Access, Full Keyboard Access, and system light/dark appearance;
- sheets focus their heading or first invalid field and return focus to their
  invoker; errors say what remains saved and the next action;
- automated accessibility audits cover loaded, empty, error, conflict, and
  destructive-confirmation states on iPhone and iPad. Manual release evidence
  still covers physical devices, VoiceOver, multitasking, keyboard/pointer,
  largest text, reduced effects, long strings, and RTL.

## 9. TDD, CI, and release evidence

Every behavior change uses a witnessed red-green-refactor cycle:

1. Write one failing test naming the invariant or user outcome.
2. Run the narrow test and confirm the intended failure, not a setup failure.
3. Implement the minimum behavior through the declared interface.
4. Run the narrow test, its contract suite, the package suite, then affected app
   and UI tests.
5. Treat compiler and strict-concurrency warnings as failures; inspect the exact
   changed files before a coherent commit.

Required layers include domain, application, adapter-independent store
contracts, persistent store/migration, import/export/backup, sync/provider,
app integration, XCUITest, accessibility, performance, and physical-device
evidence. The in-memory adapter passes the same semantic contracts as the
eventual persistent adapter; simulator results cannot claim physical-device,
protected-data, iCloud, background, or VoiceOver behavior.

XcodeBuildMCP is the local build/test/run authority. CI invokes checked-in
scripts with explicit workspace, shared scheme, destination, DerivedData, and
result-bundle paths. At minimum it runs:

```bash
DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer \
  swift test --package-path DownTimedPackage
```

It then builds/tests `DownTimed.xcworkspace` on representative iPhone and iPad
simulators, runs UI/accessibility smoke tests on both compositions, checks
repository hygiene, dependencies/licenses/privacy manifests, and publishes
failure artifacts without private data. Release evidence records exact
toolchain versions, archive command, migrations, data portability, privacy,
accessibility, performance, physical-device results, known limitations, and a
forward-repair plan.

## 10. Phased implementation

| Phase | Deliverable | Exit gate |
|---|---|---|
| 1. Native foundation | Harden workspace/project, typed domain IDs and lifecycle contracts, deterministic in-memory application projections, and fixture tests | Package tests and clean universal app build |
| 2. Adaptive tracker shell | Typed routing, bootstrap phases, Library/Enjoying/Logbook on compact and regular layouts, original assets, app/UI/accessibility tests | Verified iPhone and iPad journeys with no web, cloud, or persistence dependency |
| 3. Identity and store topology | Identity fixtures and the managed-sync versus explicit-sync evidence spike | User-reviewed topology; only then may the production schema freeze |
| 4. Local tracker core | Actor-owned persistent store, migrations, capture/Pile/lists/search/detail, tracking/TV/ratings/notes, and Logbook | Offline end-to-end restart, contract, migration, accessibility, and performance tests pass |
| 5. Data safety | Staged imports, readable export, lossless backup/restore dry run, checksums, rollback, and adversarial tests | Every shipped portability/recovery claim has exact round-trip evidence |
| 6. Optional delivery | Selected private-iCloud adapter, conflict/status UI, then separately approved providers and redacted system surfaces | Two-device convergence and privacy tests pass without weakening local authority |
| 7. Release hardening | Physical-device matrix, privacy/entitlement/license review, localization, performance, archive, and App Store evidence | Reproducible release artifact with no unproved feature claim |

Player and Planner begin only as separately planned future modules after the
tracker core and data-safety gates are stable. Core tracking may never depend on
either module.

## 11. Blocking decisions that must remain explicit

The following are not safe defaults: production sync topology; Team ID and
future container/App Group identifiers; provider terms and identity mappings;
backup protection and cross-account restore; permanent-delete recovery policy;
final rating display scale; localization matrix; monetization; and supported
orientation declarations. Work may proceed behind protocols and deterministic
fixtures, but no implementation or release copy may silently resolve these
decisions.
