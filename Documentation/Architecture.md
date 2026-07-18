# DownTimed Native Architecture

Status: normative target architecture
Platform: iOS and iPadOS 26.0 or later
Toolchain: Xcode 27, Swift 6 with complete strict-concurrency checking
Bundle identifier: `app.bizarre.downtimed`

This document is the implementation boundary for the native repository. The
detailed product requirements remain in [Product](Product/README.md), and the
current execution sequence is in the
[approved release-one foundation plan](Plans/2026-07-15-approved-release-one-foundation.md).
The exact branch, dirty-worktree, verification, and resume state is in the
canonical [agent handoff](../docs/agent-handoff.md).
The original [native foundation plan](Plans/native-ios-foundation.md) is retained
as implementation history. If implementation and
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
- DownTimed has no product account, social graph, cross-person publication
  surface, or app-owned backend. Private iCloud, replaceable provider adapters,
  and independent file transfer do not become cross-person authority.
- DownTimed requires no developer-operated server or separately paid runtime
  service. Core workflows remain local and offline. A third-party library is
  eligible only when it removes more owned risk than it adds and does not make a
  hosted project, service account, or operations burden part of the product.
- iOS and iPadOS 27 are the primary experience targets. iOS and iPadOS 26 remain
  the complete minimum baseline, so newer APIs use availability-safe progressive
  enhancement. Standard SwiftUI controls own the current system appearance;
  compatibility code does not imitate newer platform chrome.
- All functional capabilities remain free. Future cosmetic or supporter
  purchases cannot change domain behavior, data access, sync, accessibility,
  automation, repair, export, backup, or restore.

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
├── DownTimedShippingUITests/  # fixture-free production-composition journey
├── DownTimedPackage/
│   ├── Package.swift
│   ├── Sources/
│   │   ├── DownTimedDomain/
│   │   ├── DownTimedApplication/
│   │   ├── DownTimedFeature/
│   │   ├── DownTimedStore/
│   │   ├── DownTimedCoreDataStore/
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

The production app presents typed onboarding, bootstrap, recovery, or ready
states and never links `DownTimedTestSupport`. SwiftPM does not support
conditioning a target dependency on Debug versus Release, so the feature target
must never depend on TestSupport. Feature tests depend on TestSupport directly,
and the separate nonshipping UI-test host injects deterministic adapters through
public composition interfaces. Release and Debug builds of the production app
therefore share the same clean dependency graph.

Current implementation satisfies this boundary: production composes the
generation-bound Core Data bootstrap and links only `DownTimedFeature` plus
`DownTimedCoreDataStore`. The failed SwiftData adapter remains comparison
evidence, and `DownTimedTestSupport` is confined to the UI-test host. Production
schema and private-cloud topology remain separate unfinished gates.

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

`DEC-COMPANION-001` keeps private companion references in the domain separately
from provider-supplied content credits. A local display name is sufficient.
Optional Contacts resolution belongs to a permission-gated device adapter; its
contact identifier is device state, not canonical sync identity, and loss of
permission cannot erase the local companion reference.

`DownTimedImportExport` owns the `DEC-LIST-PACKAGE-001` versioned sent-list
format. Import is staged and duplicate-reviewed, creates a recipient-owned copy,
and never registers a sync relationship with the sender. A Share Extension or
App Group remains unavailable until `DEC-SYSTEM-EXTENSIONS-001` is approved.

The initial custom-field value enum is closed by `DEC-FIELD-TYPES-001` to text,
number, date, link, checkbox, single select, and multi select. Currency and
formula fields are not placeholder cases. Rating ownership is closed by
`DEC-RATING-TARGETS-001` to `LibraryItem`, `TrackingSession`, and `LogEvent`;
the separate display-scale decision cannot expand that target union.

No Reader/extraction package, Ask surface, Foundation Models dependency, or
model-derived persisted state is approved. `DEC-READER-001` and
`DEC-INTELLIGENCE-001` defer those architectures; web-link tracking, local
search, Smart Lists, and deterministic resurfacing remain independent of them.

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

Home projections are intentionally bounded and are never an entity-resolution
index. Every item, tracking-session, and log-event route resolves its typed ID
through a direct application query. An item-detail query returns the canonical
item and its optional active-or-paused session in one actor-isolated read so the
UI cannot offer a second Start action merely because that session fell outside
the Enjoying projection window. Direct-query responses must match the requested
typed ID; a mismatch fails closed. Absence, cancellation, and retryable read
failure remain distinct presentation states, and a canceled or invalidated
request cannot publish after a newer route generation owns the destination.

```mermaid
flowchart LR
  Route["Typed route ID"] --> Direct["Direct stable-ID application query"]
  Direct --> Match{"Response identity matches?"}
  Match -->|Yes| Detail["Immutable detail projection"]
  Match -->|No| Failed["Redacted retryable failure"]
  Direct -->|No record| Missing["Unavailable state"]
  Direct -->|Canceled| Idle["Idle; publish nothing"]
  Home["Bounded home projections"] -.->|display and safe fallback only| Detail
```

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
scene state but shares the store actor. The current composition also shares one
environment-owned invalidation hub: a confirmed or response-unknown mutation
causes sibling scene feature stores to reload coherent projections before they
may submit from stale state. It never shares a `SceneRouter` or
`TrackerFeatureStore` between windows. Drag/drop and gestures are accelerators
only—visible, keyboard, VoiceOver, and context-menu alternatives execute the
same commands.

Bootstrap distinguishes launching, protected-data unavailable, migration,
recovery required, onboarding, and ready-local. It never interprets a locked
store, cloud sign-out, hydration delay, or migration failure as an empty store,
and it never resets data automatically.

Implementation checkpoint: production composition now wires launching,
onboarding, protected-data retry, first install, legacy review, migration,
generation recovery, ready local state, and redacted failures through
persistence-neutral SwiftUI paths. Simulator journeys prove those UI contracts;
physical-device Class C behavior remains release evidence, not a simulator
claim.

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
8. One library item has at most one current tracking session—either active or
   paused—and any number of ended sessions. Pausing keeps that session current
   and therefore continues to exclude a second Start command.
9. Provider metadata is replaceable; user-authored overrides, accepted identity
   decisions, and history win.
10. Queries are paginated and bounded. Scene state, drafts, and scroll position
    are device state, not canonical sync data.

### Quick Log date-semantics contract

Quick Log is an occurrence command, not a hidden zero-length tracking session.
It leaves Library and Enjoying unchanged and appends exactly one Logbook event.
The release UI exposes two native actions from item and session detail:
one-tap **Log Now**, plus **Choose Date…** for a person-selected day.

Under `DEC-LOG-DATE-001`, every newly authored Quick Log carries a validated
proleptic-Gregorian `LocalDate` and the validated system timezone identifier in
which that day was selected. `Log Now` captures the injected clock and current
timezone once and derives today's local date from that pair. Backdating accepts that day or an
earlier valid day. It does not require the item to have existed in DownTimed on
the selected day. A future day is a typed durable failure: it writes no
LogEvent, reserves the command identity, and replays the same failure even if
the wall clock later reaches that day.

The canonical event never converts a date-only value into UTC midnight, local
midnight, noon, or another surrogate `Date`. `recordedAt` remains an exact
Instant and orders otherwise-equal date-only events. Existing timestamped
history remains an explicit legacy-Instant occurrence; migration never guesses
its original civil day or timezone. Logbook grouping uses the stored
year-month-day for `LocalDate` events and the query calendar/timezone only for
legacy Instants.

The Quick Log command ID, item ID, selected `LocalDate`, selecting timezone,
and source form one idempotent meaning. Exact retry returns the immutable
receipt and event. Reusing that ID with a changed day, timezone, item, or
command kind is a conflict. Response-unknown recovery retains the exact frozen
command rather than reconstructing “today.” Success refreshes only Logbook and
invalidates sibling scenes.

The SwiftUI date picker is a view adapter only. It may bind to `Date` to use the
system calendar UI, but confirmation must extract and validate calendar
components in the one captured timezone before building the domain command.
Cancel dismisses without issuing a command. The system DatePicker is bounded
through today; no custom calendar, custom modal chrome, Player, or Planner
surface is introduced.

```mermaid
flowchart TD
  Q0["Item or session detail"] --> Q1{"Quick Log action"}
  Q1 -->|"Log Now"| Q2["Capture clock + timezone once"]
  Q1 -->|"Choose Date…"| Q3["Native date-only picker; today is upper bound"]
  Q3 -->|"Cancel"| Q4["Dismiss; write nothing"]
  Q3 -->|"Log"| Q5["Extract validated LocalDate in captured timezone"]
  Q2 --> Q6["Build stable QuickLog command"]
  Q5 --> Q6
  Q6 --> Q7{"Exact command already recorded?"}
  Q7 -->|"yes"| Q8["Replay immutable success or failure"]
  Q7 -->|"no"| Q9["Validate date/timezone, future bound, then item"]
  Q9 -->|"future"| Q10["Persist typed failure; no event"]
  Q9 -->|"valid"| Q11["Commit one date-only LogEvent + receipt"]
  Q11 --> Q12["Refresh Logbook only"]
```

### Pause, resume, and empty-session cancellation contract

Pause and Resume are separate typed application commands, not cases of one
loosely typed “change state” command. Pause accepts only an active current
session; Resume accepts only a paused current session. Each command carries its
own `CommandID`, the session ID, expected session-lifecycle revision, expected
progress-projection revision and digest, and `occurredAt`. Commands created by
the app use the explicit `.app` source.

Cancel Empty is a third distinct typed command. It accepts an active or paused
session only after the same lifecycle/progress base checks, then requires mode
`.justEnjoying` and the exact empty-v1 progress basis. It is not Complete or
Abandon: it preserves the LibraryItem and cancelled occurrence, releases the
current-session claim, and creates no Logbook occurrence.

After exact-operation replay/conflict handling, the repository validates the
session-lifecycle revision first, then the progress-projection revision, then
the progress digest, and finally the command-specific source state. A successful
transition increments only the session lifecycle revision, preserves the
session as the item's exclusive current session, and appends one lifecycle
event. That event's strongly typed lifecycle-event ID uses the command UUID as
its raw value in the lifecycle-event ID namespace. Pause and Resume never append
a `LogEvent`, never change the LibraryItem tracking-lifecycle revision, and do
not manufacture progress. Cancel Empty follows lifecycle revision, progress
revision, progress digest, source-state, mode, then emptiness validation; it
uses the same typed event-ID and checked-revision rules and creates no
placeholder outbox entry when no adapter is eligible.

The version-one canonical progress digest hashes the exact UTF-8 bytes below,
with the one shown line-feed and no trailing line-feed or other whitespace:

```text
com.downtimed.progress-projection/v1
{"events":[]}
```

Its locked SHA-256 hexadecimal value is
`b507ed3e2ff8baf0142fb25591bbfbefb92e0215b8d7904d31aa85862dc68ea9`.
Changing either the namespace or canonical bytes requires a new digest version;
locale, JSON encoder defaults, and platform formatting may not affect it.

```mermaid
sequenceDiagram
  actor Person
  participant UI as "Session detail"
  participant App as "Application command gateway"
  participant Store as "Store actor transaction"
  Person->>UI: Pause Session or Resume Session
  UI->>App: Separate command; source .app; occurredAt = injected now
  App->>Store: ID + session revision + progress revision/digest
  Store->>Store: Replay or reject command-ID conflict
  Store->>Store: Validate session revision
  Store->>Store: Validate progress revision, then digest
  Store->>Store: Validate active-to-paused or paused-to-active
  Store->>Store: Commit session + typed lifecycle event + receipt
  Note over Store: No LogEvent; no eligible adapter means no outbox entry
  Store-->>UI: Authoritative session snapshot
```

The release UI exposes native `Pause Session` and `Resume Session` actions only
for their valid source states. It does not expose lifecycle backdating. It sets
`occurredAt` from the injected current time, and the repository preserves that
value exactly without inventing a chronological or causal ordering rule from
wall-clock timestamps.

## 7. Persistence and optional delivery

Domain values remain persistence-neutral. Under `DEC-STORE-001`, the first
local-only SwiftData candidate failed its source-preserving migration-recovery
and representative-load bounded-query gates on 2026-07-14. It remains an
executable comparison adapter, but it is not the selected engine and its schema
must not be expanded for Capture. `DEC-STORE-001` selects
`DownTimedCoreDataStore` as the local transactional engine based on its
migration-generation, explicit-lifetime, query-generation, bounded-fetch,
process-exit, and file-protection evidence. That decision does not make the
checked-in V2 model the production schema. The production-factory gate has since
passed: the thin app composes `CoreDataLocalLibraryBootstrap` at one canonical
protected root and Release does not link TestSupport. Persistence records remain
private to their adapter package. The completed architecture must provide
atomic commands/events/projections/outbox/receipts, revisions, deterministic
projection rebuild, pagination and indexes, forward-only tested migrations,
protected-data handling, consistent export fences, and a store generation for
restoration/import/cloud fencing.

`DEC-PROTECTION-001` selects complete-until-first-user-authentication protection
for the entire local persistence family. The selected adapter explicitly applies
that class to the SQLite database and every WAL/SHM or rollback-journal member,
binding manifest, migration-attempt journal, durable operation file, staging
member, and authenticated recovery quarantine. Before the first unlock after a
boot, bootstrap reports protected data as unavailable and never substitutes an
empty store. After that unlock, persistence may remain available across relock
for opportunistic background work. Physical-device keybag behavior remains a
release gate even when package and simulator configuration tests pass.

`DEC-LOCAL-THREAT-001` trusts the release-one iOS app-container boundary and the
exclusive directory lease for cooperating DownTimed processes. Authenticated
fingerprints and descriptor/path checks still reject replacement and corruption,
but a hostile process already holding the same container authority is outside
scope. Any App Group, extension, helper, or externally writable store location
reopens that decision before destructive namespace operations may ship.

The checked-in Core Data candidate advances from `DownTimedTrackerV1` to
`DownTimedTrackerV2` with one validated forward migration. There is no V3 model
resource or V2-to-V3 migration. Opening a V1 store must preserve its item,
session, LogEvent, and operation identities and revisions while producing V2's
lifecycle-event representation. The V1-to-V2 migration backfills one
deterministic Start lifecycle event for each valid existing successful Start
operation/session pair and adds the explicit LogEvent source, defaulting legacy
rows to `.app`. It does not synthesize Pause, Resume, Logbook, or delivery
intent.

Both checked-in versions already use the closed LogEvent occurrence
representation. A date-only occurrence stores validated year, month, day, and
selecting timezone with no Instant field; an Instant occurrence stores its exact
timestamp with every date-only field absent. Partial or mixed rows are
corruption. Any later model version must add a checked-in model, mapping,
source-preserving migration, and executable audit before this architecture may
name it.
Mixed projections group LocalDate rows by their stored civil day and legacy
Instants by the query calendar/timezone, then merge deterministically using
effective day, exact Instant when present, `recordedAt`, and stable event ID.
A failed or interrupted migration follows the bootstrap recovery contract and
is never interpreted as an empty library.

The SwiftData comparison adapter disables autosave and commits validated work
through explicit transactions. The app never installs a model container into the SwiftUI
environment, features never use `@Query`, and framework-local persistent IDs do
not escape as domain identity. SwiftData History is operational observation,
not the semantic event ledger or delivery outbox.

The selected Core Data engine writes and audits a new inactive store generation,
closes it explicitly, then switches an external binding manifest while retaining
the previous generation for recovery. Store stacks hold a shared directory
lease, while migration requires an exclusive lease from source validation
through manifest commit. An occupied destination or sidecar is never deleted as
“orphaned”; a failed manifest commit preserves both generations and a versioned
migration-attempt journal. A verified journal fingerprints the exact destination
store UUID plus an unordered set of each present SQLite family member's suffix,
size, and SHA-256 digest. Ephemeral device/inode identity is used only for live
descriptor/path race validation, not persisted identity.

Recovery persists `preparing`, `verified`, `adopting`, and `discarding` phases.
It refuses to delete a replaced destination. While a journal exists, normal
opens and retries fail closed. Exact-attempt recovery re-audits both generations
before adoption, or re-audits the still-bound source and verifies the
destination fingerprint before discard. A process exit inside destination audit
resumes from the durable adopting phase and refreshes the exact post-audit
fingerprint only for the same store UUID. A manifest-ahead/preparing crash state
can be re-audited and finalized; an occupied unbound destination without
verified identity remains blocked. A failed active generation yields a typed
recovery-required result without changing the binding. The active-open path
validates the current manifest under the shared lease retained by its stack,
closing the resolve/open race. Recovery activation remains a separately reviewed
action because the retained generation may predate valid post-migration writes.

The engine-selection gate proves checked-in generation-bound models/audits,
bounded tracker queries, query-generation and diagnostic snapshots, atomic
command/receipt semantics, durable control-file ordering, lifecycle
concurrency, full migration/recovery and tracker transaction process-exit
matrices, and configured Class C protection for the complete store family.
Direct SQLite is now only a conditional fallback if a later Core Data-specific
invariant cannot be proved. Final-schema export/rebuild/restore performance and
physical-device keybag behavior remain later gates.

### Production factory boundary

Production composition must use one package-owned canonical protected root and
must not accept an arbitrary store URL. The factory holds an exclusive lease
through preflight, legacy detection, first installation, and recovery decision;
an opened active stack retains a shared lease for its lifetime. First install is
a durable generation publication, not an implicit side effect of opening a
missing URL. The existing protected `.downtimed-store.lock` is the sole artifact
allowed during preflight before a typed legacy-review result; it supplies the
exclusive race boundary and is not a candidate generation artifact.

Under `DEC-FIRST-INSTALL-001`, production launch reads a separate protected,
versioned onboarding receipt before invoking this factory. If that receipt is
absent, required ownership/private-iCloud disclosure runs while the canonical
root remains untouched. The reviewed choice is atomically published outside the
canonical root before preflight or first installation. A crash after receipt
publication resumes factory preparation without replaying consent. Category
selection, migration import, and first capture are optional post-install setup;
the receipt contains none of their library data.

Bootstrap exposes typed states for `firstInstallRequired`, `migrationRequired`,
`migrationRecoveryRequired`, `generationRecoveryRequired`, protected data
unavailable, and `legacyReviewRequired`. The exact prerelease family
`DownTimedLocal.store`, `DownTimedLocal.store-wal`,
`DownTimedLocal.store-shm`, or `DownTimedLocal.store-journal` blocks opening,
migration, deletion, and replacement creation until explicit reviewed deletion
under `DEC-LEGACY-STORE-001`. Any other unknown or unbound artifact also fails
closed. Legacy-review detection preserves every family member byte-for-byte and
creates no store, manifest, migration journal, staging directory, rename, or
replacement. No path interprets unreadable, unknown, protected, or legacy data
as an empty library.

The production app now executes this bootstrap boundary. Application contracts
map its receipt, first-install, protected-data, migration, generation-recovery,
legacy-review, ready, and redacted-failure states without importing persistence
types into SwiftUI. Invalid onboarding receipts enter reviewed repair without
touching the canonical root. The repair command binds the exact observed bytes
and digest, compares them again under the receipt-directory lease immediately
before atomic replacement, and resumes bootstrap only after the replacement is
durably verified.

The foundation may use an in-memory adapter but must not describe it as
production persistence. `DEC-SYNC-001` selects a local transactional canonical
store plus an explicit `CKSyncEngine` adapter to the person's private CloudKit
database. Managed SwiftData/CloudKit synchronization is not a production
candidate; the SwiftData candidate is local-only. Before freezing the
production schema, the selected topology must
pass identical offline, duplicate, relationship, progress, completion,
delete/edit, retry, account-change, migration, and export/restore scenarios. A
design that loses data, mixes accounts, or cannot expose repair state fails.

The disclosure presents private iCloud as enabled by default, but effective
binding and replication remain blocked until acknowledgement and no opt-out.
Local use continues when iCloud is unavailable or disabled. Under the decided
`DEC-SYNC-OPTOUT-001`, opt-out is device-only state and never changes another
device's independently held choice. It pauses this device's cloud work without
deleting cloud data; cloud-data deletion remains a separate destructive flow.

Cloud, providers, Spotlight, notifications, and any separately approved
widgets/extensions are
delivery/projection systems. They do not own canonical data or block a local
receipt. Destination states—queued, delivering, synced, conflicted,
quarantined, and failed—are separately inspectable.

Outbox intent is destination-derived: the transaction creates an entry only for
an adapter that is both declared and eligible for that event under the current
policy. When no delivery adapter is eligible, the local mutation, semantic
event, and receipt still commit atomically and the transaction creates no
placeholder outbox entry.

`DEC-PRIVATE-ONLY-001` prohibits a DownTimed account/service or publication
destination. No module, target, route, outbox destination, credential, cache,
or provider abstraction may be introduced as a latent social-service boundary.

## 8. Privacy, security, and accessibility gates

Privacy rules:

- library, history, ratings, and notes remain in the protected local store and
  enter private iCloud or a portable artifact only through explicit allowlists;
- there is no account, social graph, cross-person publication, or app-owned
  service boundary. A recipient-owned list package is independent file transfer,
  not shared state, and private iCloud never creates cross-person authority;
- companions remain local private references rather than content credits,
  accounts, or shared participants. Optional Contacts resolution is
  permission-gated and device-local;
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
| 3A. Local engine selection | Compare SwiftData and Core Data against atomicity, bounded-query, source-preserving migration/recovery, process-exit, snapshot, and protection gates | Complete: Core Data selected; SwiftData retained only as failed comparison evidence |
| 3B. Production factory and bootstrap | Canonical protected root, first install, retained leases, typed migration/recovery/protected/legacy states, and app composition | No arbitrary URL, silent rebind, legacy mutation, or empty fallback; Release app opens only an authenticated generation |
| 3C. Identity, schema, and private-cloud topology | Freeze identity and metadata provenance, deletion/backup/restore, outbox/tombstones, and explicit `CKSyncEngine` account/device topology | Final schema and topology pass local, offline, convergence, recovery, portability, and representative-load contracts |
| 4. Local tracker core | Actor-owned persistent store, migrations, capture/Pile/lists/search/detail, tracking/TV/ratings/notes, and Logbook | Offline end-to-end restart, contract, migration, accessibility, and performance tests pass |
| 5. Data safety | Staged imports, readable export, lossless backup/restore dry run, checksums, rollback, and adversarial tests | Every shipped portability/recovery claim has exact round-trip evidence |
| 6. Private iCloud and optional delivery | Default-on-after-disclosure private-iCloud adapter, device-only opt-out/status/conflict UI, then separately approved providers and redacted system surfaces | Two-device convergence, device-only preference isolation, and privacy tests pass without weakening local authority |
| 7. Release-one hardening | Physical-device matrix, privacy/entitlement/license review, localization, performance, archive, and App Store evidence | Reproducible tracker-first release artifact with no unproved feature claim |
| 8. Advanced roadmap modules | Player and Planner implemented as separately reviewed modules | Each module passes its domain, system, accessibility, data-safety, and physical-device gates before its release |

Player and Planner begin only as separately planned future modules after the
tracker core and data-safety gates are stable. Core tracking may never depend on
either module.

## 11. Blocking decisions that must remain explicit

The following are not safe defaults: production schema and private-cloud
topology; `DEC-SYSTEM-EXTENSIONS-001` plus any Team ID/container/App Group
identifiers; provider terms and identity mappings; backup protection and
cross-account restore; permanent-delete recovery policy; localization matrix;
and supported orientation declarations. Work may proceed behind protocols and deterministic
fixtures, but no implementation or release copy may silently resolve these
decisions.
