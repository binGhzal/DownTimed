# Approved Release-One Foundation Execution Plan

**Source-of-truth revision:** `foundation-r2`  
**Last reconciled:** `2026-07-17T19:30:14+04:00`  
**Branch snapshot:** `codex/downtimed-release-one-approved` at `5a928c05b51d9840cb329a0de91710c567a50a5e`  
**Goal:** Deliver the production-safe foundation for DownTimed release one, then
complete its approved Library, Enjoying, and Logbook scopes without freezing a
store schema or release graph before the evidence supports that choice.  
**Architecture approach:** Thin SwiftUI app composition over persistence-neutral
Domain/Application contracts. Compare local transactional adapters behind one
shared contract; select one explicitly; expose generation-bound recovery states;
then build each release-one scope to completion in dependency order.  
**Technology and subsystem:** Xcode 27, Swift 6, SwiftUI, Observation, Swift
Testing, XCTest/XCUITest, SwiftData comparison adapter, Core Data comparison
adapter, SQLite store families, and XcodeBuildMCP.  
**Canonical handoff:** [`docs/agent-handoff.md`](../../docs/agent-handoff.md)  
**Current status:** **IN PROGRESS**. Core Data is the selected local
transactional engine. Its package-owned generation-bound factory, explicit
first-install journal, legacy-family review/deletion, migration/recovery, and
protected-data contracts are implemented and green. The app still opens the
failed SwiftData comparison adapter; persistence-neutral root-phase mapping and
recovery UI are not implemented. Release still links TestSupport, and the
production schema/private-cloud topology remains a separate blocked gate.  
**First unfinished task:** **In Task 5, add a failing persistence-neutral bootstrap-state contract in
`DownTimedFeatureTests/BootstrapTests.swift` that keeps first install, legacy
review, protected-data retry, migration required/recovery, generation recovery,
ready, and redacted failure distinct before mapping the package factory in the
thin app target without importing persistence types into Feature views.**

**Owner decision locked 2026-07-17:** required ownership/private-iCloud
onboarding completes first; its reviewed choice is committed to a dedicated
versioned, atomic, complete-until-first-authentication protected device-local
receipt outside the canonical store root; only then may store preparation run.
Categories, migration import, and first capture are optional post-install setup.

## Global constraints

- Native Swift and SwiftUI only. No web runtime, JavaScript package manager,
  generated project system, or cross-platform UI.
- Target iPhone and iPad with iOS/iPadOS 26.0 minimum.
- Release-one root navigation is exactly Library, Enjoying, and Logbook.
- Do not add Player, Planner, CloudKit, App Groups, entitlements, or a hosted
  backend without the corresponding explicit architecture decision.
- Keep lime `#C6FF24` as the only non-neutral interface tint. Artwork may provide
  content color; interface chrome may not invent a competing palette.
- Keep the app target thin. Domain, application, persistence, and feature
  behavior belongs in `DownTimedPackage`; persistence records never enter views.
- Core Data is the selected local engine. Do not treat that selection as
  production composition or freeze the production schema/private-cloud topology
  until their separate gates pass.
- Use test-driven development for behavior and XcodeBuildMCP for package plus
  workspace completion evidence.
- Preserve every pre-existing dirty or untracked path. Do not reset, clean, stash,
  blanket-stage, or copy from `DownTimed-Legacy-Web`.
- One release-one scope must satisfy its acceptance evidence before work starts on
  the next dependent scope.

## Scope

This plan is the sole active runtime implementation plan. Tasks 1 through 6A are
the current foundation increment. Tasks 7 through 10 preserve the ordered
release-one continuation so a later session does not create a competing plan.

Included:

- approved private-only product truth;
- tracker shell and current tracker commands;
- production-store comparison, selection, generation recovery, and app wiring;
- Release dependency hygiene;
- production Library organization, Pile, capture, Enjoying, and Logbook;
- required onboarding, privacy, data portability, optional private iCloud, UI,
  accessibility, performance, and release evidence.

## Non-goals

- Player, Planner, Trips, Reader, Ask DownTimed/Foundation Models, Mac, advanced
  Ingredients, component ratings, or expanded provider integrations;
- public/community/social/account features or live synchronized list sharing;
- per-list Face ID;
- cosmetic/supporter monetization before functional release-one completion;
- undocumented replacement of an open product/security decision with a code
  default.

## Source specifications

Trust in this order:

1. [`AGENTS.md`](../../AGENTS.md)
2. [`00 Scope and decisions`](../Product/00-scope-and-decisions.md)
3. [`Architecture`](../Architecture.md)
4. this plan
5. [`Agent handoff`](../../docs/agent-handoff.md)
6. source and executable tests
7. the remaining [Product specification index](../Product/README.md)
8. Figma/comparator research as evidence, never runtime completion proof

## Status legend

- **COMPLETE:** current repository evidence satisfies the bounded task.
- **IN PROGRESS:** safe partial implementation exists and the next action is exact.
- **BLOCKED:** an external decision, authority, or prerequisite prevents safe work.
- **NOT STARTED:** required work has no production implementation.
- **DEFERRED:** intentionally outside the current dependency path.

## Task 1: Reconcile approved product truth

**Status:** COMPLETE  
**Objective:** Make the private-only product direction, companion ownership,
device-local sync opt-out, free functionality, field/rating bounds, independent
list packages, and deferred Reader/intelligence decisions normative.  
**Dependencies:** None.  
**Files:** `Documentation/Product/00-scope-and-decisions.md`, Product index,
Architecture, information architecture, domain/sync, pseudocode, parity,
accessibility, test strategy, flow atlas, comparator ledgers, and the candidate
decision ledger.  
**Consumes:** approved `DEC-*` decisions and dated comparator evidence.  
**Produces:** one consistent private-only release-one specification.  
**Preconditions:** Community/account material is treated as historical evidence,
not a destination requirement.

### Current evidence

- `DEC-PRIVATE-ONLY-001`, companion, sync opt-out, business, field type, rating,
  list-package, Reader, intelligence, and store decisions are present.
- Product 17 is a superseded historical notice.
- Product 21 and Product 22 preserve the approved parity and Library ownership
  clarification.

### Remaining implementation steps

None for this bounded documentation task. Future decisions update the decision
register first and then dependent specifications.

### Verification

```sh
rg -n "DEC-PRIVATE-ONLY-001|DEC-SYNC-OPTOUT-001|DEC-STORE-001" Documentation/Product Documentation/Architecture.md
git diff --check -- Documentation
```

**Expected result:** the decisions resolve consistently and the diff check emits
nothing.  
**Acceptance criteria:** no normative Community/account backend, no account-wide
opt-out, and no functional paywall.  
**Documentation impact:** complete; current implementation status is maintained
through the handoff.  
**Recovery:** correct contradictions in place; never create a second decision
register.  
**Risks:** design/research prose can be mistaken for shipped behavior.

## Task 2: Preserve the approved Figma direction

**Status:** DEFERRED  
**Objective:** Keep one Apple-native visual direction and its component evidence
while separating design approval from complete prototype/runtime proof.  
**Dependencies:** Product truth from Task 1.  
**Files:** `Documentation/Plans/2026-07-15-complete-figma-parity-expansion.md`,
Product 19, Product 21, and dated Figma evidence under the competitor audit.  
**Consumes:** approved navigation, design tokens, Figma file/node evidence.  
**Produces:** a noncanonical design subplan and traceable screenshots/components.  
**Preconditions:** no desktop GUI work shares a leased target with another task.

### Current evidence

- Branch commits record Figma baseline, component workbench, and contradiction
  corrections.
- Product 19 says the direction is approved but the complete prototype and
  Present-mode traversal remain in progress.
- The separate Figma plan still has unchecked steps and is not runtime evidence.

### Remaining implementation steps

Resume only when the persistence/release-one scope needs a missing approved
interaction. Re-capture the current Figma source before changing it, update the
existing direction, compare matching viewport screenshots, and record node IDs.

### Verification

Use the Figma MCP structural/read tools plus same-state screenshot comparison.
No runtime completion claim follows from this task.

**Expected result:** one direction, no conflicting prototype, and honest Planned /
In progress / Verified labels.  
**Acceptance criteria:** no alternate design and no unsupported runtime claim.  
**Documentation impact:** Product 19 remains the Figma ledger.  
**Recovery:** preserve prior node evidence and correct in place.  
**Risks:** branch commits can be mistaken for completion of all unchecked Figma
flows.

## Task 3: Establish the native tracker and workspace baseline

**Status:** COMPLETE for the implemented prototype slice  
**Objective:** Provide a thin app, three-destination adaptive shell, tracker
application contract, deterministic fixtures, and end-to-end tracker journeys.  
**Dependencies:** Task 1.  
**Files:** `DownTimed/`, `DownTimedPackage/Sources/DownTimedDomain/`,
`DownTimedApplication/`, `DownTimedFeature/`, `DownTimedTestSupport/`, and their
tests.  
**Consumes:** stable IDs, tracker commands/projections, native navigation rules.  
**Produces:** manual capture, Just Enjoying start, Quick Log, Pause, Resume,
Cancel Empty, Library/Enjoying/Logbook projections, and compact/split navigation.  
**Preconditions:** deterministic clock/IDs and protocol-based environment.

### Current evidence

- Full package: 543 passed, 0 failed, 0 skipped through XcodeBuildMCP.
- The current serialized `DownTimed-CI` iPhone plan passes 535 tests, 0 failed,
  0 skipped, with no diagnostics. All six UI journeys pass.
- Six UI journeys cover empty Library, accessibility XXXL, manual capture through
  Quick Log, three-tab launch, canonical Pile navigation/search/filter/sort, and
  Library search at accessibility XXXL.

### Remaining implementation steps

None for this bounded tracker foundation. Production Pile, lists, recovery, and
later lifecycle behavior belong to Tasks 5 through 9.

### Verification

```text
XcodeBuildMCP swift_package_test({packagePath:"DownTimedPackage", parallel:false})
XcodeBuildMCP test_sim({progress:true})
```

**Expected result:** package and complete workspace test plans pass.  
**Acceptance criteria:** the implemented tracker slice remains green without
adding a fourth root destination.  
**Documentation impact:** tracker foundation is described as prototype behavior,
not V1 completion.  
**Recovery:** preserve fixture determinism and stable routes.  
**Risks:** all current UI journeys use Debug fixtures and do not prove Release
composition.

## Task 4A: Prove the current Core Data candidate slice

**Status:** COMPLETE for the bounded existing slice  
**Objective:** Prove checked-in models, bounded projections, exact commands and
receipts, source-preserving migration generations, explicit recovery, durable
control files, concurrency safety, and representative tracker load.  
**Dependencies:** Task 3 contracts.  
**Files:** the 26 Swift source files and 4 checked-in resources under
`DownTimedPackage/Sources/DownTimedCoreDataStore/`, plus the 17 test files under
`DownTimedPackage/Tests/DownTimedCoreDataStoreTests/`.
**Consumes:** `TrackerServicing`, tracker domain/application values, SQLite/Core
Data APIs.  
**Produces:** comparison-only `CoreDataTrackerStore`, projection repository,
generation resolver, migrator, recovery, manifest/journal, fingerprint,
quarantine, and checked-in V1/V2 resources.  
**Preconditions:** arbitrary URL openers and binding mutation remain internal.

### Current evidence

- Host `DownTimedCoreDataStoreTests`: 175 passed, 0 failed, 0 skipped.
- Current complete iOS simulator plan is green; host remains authoritative for
  macOS-only process-exit matrices.
- Strict recursive Swift format lint passed for Core Data sources/tests.
- Existing tests cover model/index contracts, bounded queries, detail lookup,
  query-generation consistency, tracker commands/receipts, lifecycle
  concurrency, migration/recovery, control-file durability, fingerprint races,
  representative load, process-exit matrices, Class C configuration, and the
  bounded pinned diagnostic snapshot.

### Remaining implementation steps

None for this historical bounded slice. Task 4B records the completed additional
engine-selection evidence.

### Verification

```text
XcodeBuildMCP swift_package_test({packagePath:"DownTimedPackage", filter:"DownTimedCoreDataStoreTests", parallel:false})
```

```sh
xcrun swift-format lint --strict --recursive \
  DownTimedPackage/Sources/DownTimedCoreDataStore \
  DownTimedPackage/Tests/DownTimedCoreDataStoreTests
```

**Expected result:** 163 or more host tests pass and lint emits nothing.  
**Acceptance criteria:** every current candidate invariant has a passing
executable regression.  
**Documentation impact:** preserve this bounded evidence as the precursor to the
completed Core Data engine decision.  
**Recovery:** preserve both generations and any attempt journal; never delete an
unknown SQLite family.  
**Risks:** passing candidate tests do not provide a production opener or schema.

## Task 4B: Complete Core Data local-engine selection evidence

**Status:** COMPLETE for local-engine selection  
**Objective:** Close the correctness gates needed to recommend or reject Core
Data as the local transactional engine.  
**Dependencies:** Task 4A.  
**Files modified/tested:**

- `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataSubprocessCrashTests.swift`
- `CoreDataGenerationRecoverySubprocessCrashTests.swift`
- `CoreDataTrackerSubprocessCrashTests.swift`
- `CoreDataFileProtectionTests.swift`
- `CoreDataCandidateSnapshotTests.swift`
- corresponding Core Data migration, recovery, tracker, protection, and snapshot
  sources.

**Consumes:** `CoreDataGenerationMigrator.migrate`,
`CoreDataGenerationResolver.resolve/openActive`, `CoreDataGenerationRecovery`,
`CoreDataTrackerStore`, durable control-file primitives, and application
repository contracts.  
**Produces:** process-crash/reopen, selected protection, and deterministic
bounded snapshot evidence sufficient to select the local engine.  
**Preconditions:** no app composition switch and no production schema expansion.

### Current evidence

- Full process-exit matrices cover migration/promotion, adoption/discard,
  destination-audit interruption, tracker mutation, durable semantic failure,
  and exact receipt replay.
- The migration journal has backward-readable format v4 with a durable
  `adopting` phase; retries require the same store UUID and exact post-audit
  fingerprint.
- Class C protection is applied to the directory lease, control files, staging,
  database, WAL/SHM, and rollback journal, with wrong-class fail-closed tests.
- A query-generation-pinned diagnostic snapshot provides stable exact bytes,
  counts, model identity, and digest across paging and reopen.
- Representative tracker reads remain bounded. Final-schema migration,
  rebuild/export/restore performance is intentionally owned by Task 6A and the
  publication gate.

### Remaining implementation steps

None for the local-engine decision. Do not extend the candidate V2 model. The
following remain required at their owning gates:

1. Task 5: persistence-neutral app bootstrap mapping, truthful recovery UI, and
   production composition through the implemented package factory.
2. Task 6A: final-schema rebuild/export/restore and outbox/tombstone contracts.
3. Task 10: representative final-schema measurements and physical-device Class C
   keybag behavior.

### Exact first TDD cycle

No unfinished TDD cycle remains in Task 4B. The next TDD cycle is Task 5.

**Expected result:** every tested abrupt exit yields a verified active generation
or a typed recovery state; exact retry never duplicates a mutation or receipt.  
**Acceptance criteria:** Gate A in `DEC-STORE-001` has current executable
evidence and its residual risks are assigned to later gates.  
**Documentation impact:** `DEC-STORE-001`, Architecture, this plan, and the
handoff record the completed engine gate.  
**Recovery:** retain source, destination, journals, and manifests for inspection;
never clean a failed fixture before its evidence is captured.  
**Risks and edge cases:** WAL family changes, response loss, manifest-ahead state,
copied/restored store inodes, process death during promotion/restoration, lock
state changes, cancellation, low storage, and same-UID namespace mutation.

## Task 4C: Resolve `DEC-STORE-001`

**Status:** COMPLETE  
**Objective:** Explicitly select Core Data or reject it and begin the direct
SQLite fallback based on complete Task 4B evidence.  
**Dependency:** Task 4B complete; repository owner approval for the decision.  
**Files:** `Documentation/Product/00-scope-and-decisions.md`, Architecture,
active plan, and handoff.  
**Consumes:** complete comparison table and measured evidence.  
**Produces:** Core Data as the selected local transactional engine. It does not
produce schema-freeze or cloud-topology authority.  
**Preconditions:** no failed or missing gate is relabeled as accepted silently.

### Current evidence

The owner approved Core Data after the engine-selection and schema/cloud gates
were separated. SwiftData remains failed comparison evidence. Direct SQLite is
a conditional fallback only if a later Core Data-specific invariant fails.

### Remaining implementation steps

None. Continue with Task 5; do not change app composition before its factory and
bootstrap tests pass.

### Verification

```sh
rg -n "DEC-STORE-001|selected production store|schema freeze" \
  Documentation/Product/00-scope-and-decisions.md Documentation/Architecture.md
```

**Expected result:** one unambiguous selected engine with evidence and separate
Gate B/Gate C status.  
**Acceptance criteria:** Task 5 factory work has authority; schema freeze does
not.  
**Documentation impact:** decision register first, dependent documents second.  
**Recovery:** if a later Core Data-specific invariant fails, record the exact
failure before opening the direct SQLite fallback.  
**Risks:** treating V2 as the production schema would bypass Gate C.

## Task 5: Build the production generation-bound factory and recovery bootstrap

**Status:** IN PROGRESS  
**Objective:** Enforce required onboarding disclosure through one serialized,
package-owned receipt gate before any canonical-root access; then open only the
selected authenticated generation and surface onboarding, first install,
protected-data unavailable, migration recovery, failed-active recovery, legacy
review, ready local, and redacted failure states to SwiftUI.  
**Dependencies:** Task 4C.  
**Files:**
`DownTimedPackage/Sources/DownTimedApplication/LocalLibraryBootstrap.swift`,
`DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataLocalLibraryBootstrap.swift`,
`DownTimedPackage/Sources/DownTimedCoreDataStore/OnboardingReceiptFileStore.swift`,
`DownTimedPackage/Tests/DownTimedCoreDataStoreTests/OnboardingReceiptFileStoreTests.swift`,
`DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataLocalLibraryBootstrapTests.swift`,
`DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataTrackerCandidateFactory.swift`,
`DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataFirstInstallAttempt.swift`,
`DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataTrackerCandidateFactoryTests.swift`,
`DownTimed/AppComposition.swift`, `AppEnvironment.swift`, `RootPhase.swift`,
`ContentView.swift`, `RootScene.swift`, and focused tests.  
**Consumes:** selected resolver/factory and application service contracts.  
**Produces:** `AppEnvironment` plus typed recovery actions, never arbitrary URL
opening or empty fallback.  
**Preconditions:** Core Data, Class C protection, sandbox threat boundary, and
the legacy-review policy are selected. The production schema is not frozen.

### Completed package TDD cycles

1. Exact legacy SQLite-family members enter typed review without mutation;
   cancellation preserves bytes and releases the lease.
2. Confirmed deletion is bound to the reviewed cryptographic/filesystem identity
   and fails closed if any member is replaced.
3. First install uses a durable attempt record, audited V2 generation publication,
   resolver-authenticated reopen, and a retained shared lease; interrupted
   boundaries converge safely.
4. Bound V2 reopen, explicit V1 migration, pending migration recovery, exact bound
   generation recovery, and protected-data retry are typed and tested.

### Remaining TDD cycle

1. Add a failing Core Data integration contract for a wished-for
   `CoreDataLocalLibraryBootstrap`: a missing, protected, corrupt, or unsupported
   receipt must return a persistence-neutral prompt without invoking candidate
   preparation and without creating, leasing, listing, opening, or mutating the
   canonical root.
2. Put the persistence-neutral bootstrap state/intent/result protocol in
   `DownTimedApplication`. Implement one serialized actor in
   `DownTimedCoreDataStore` that owns receipt compare-and-set, candidate
   capabilities, transition identity, and the active ready store. Keep the
   receipt directory and canonical root as validated siblings.
3. Prove the exact bounded receipt payload, Class C protection, backup exclusion,
   strict decoding, compare-and-set conflicts, crash/relaunch publication, and
   two-scene serialization. Make the raw production candidate-factory entry point
   internal once the package gate is executable.
4. Add a failing Feature contract over the persistence-neutral protocol. It must
   keep onboarding, first install, legacy review, protected-data unavailable,
   migration required/recovery, generation recovery, ready, and redacted failure
   distinct without importing Core Data into Feature.
5. Let the thin app target construct the package bootstrap only; it must not map
   Core Data cases or sequence receipt and factory calls. Replace
   `SwiftDataTrackerStore.open` only after every state has one truthful
   phase/action and the active stack retains its shared lease.
6. Add UI journeys for required disclosure, legacy review, protected-data retry, and migration
   recovery, including VoiceOver focus/announcement behavior.
7. Rerun focused tests, all 175 Core Data tests, all 543 package tests, and the
   complete workspace plan through XcodeBuildMCP with parallel testing disabled.
8. Update Architecture, this plan, and the handoff.

**Verification:** selected-store tests plus `BootstrapTests` and complete workspace
plan.  
**Expected result:** no launch path opens or creates an unintended store.  
**Acceptance criteria:** every resolver state has one truthful UI/recovery path;
legacy or unknown data never causes deletion or empty creation.  
**Documentation impact:** Architecture bootstrap section and Product flow/test
mapping.  
**Recovery:** retain old generation and show reviewed recovery; never auto-discard.  
**Risks:** a bypassable raw production factory, protected data mistaken for
absence/corruption, receipt/store-root ancestry, receipt restore onto another
device, crash-left control-file temporaries, route restoration across store
generation, recovery action replay, onboarding reset, and concurrent scene launch.

## Task 6: Remove TestSupport from the Release application graph

**Status:** NOT STARTED  
**Objective:** Preserve deterministic UI tests without linking test fixtures into
the production app.  
**Dependencies:** Task 5 production composition seam.  
**Files:** `DownTimed.xcodeproj/project.pbxproj`, app composition, UI-test fixture
entry, and a project-structure regression.  
**Consumes:** production environment factory and deterministic test host/seam.  
**Produces:** clean Release dependency graph plus equivalent UI-test coverage.  
**Preconditions:** do not simply delete linkage and break canonical Pile journeys.

### Remaining TDD cycle

1. Add a failing project/dependency assertion that Release contains no
   `DownTimedTestSupport`.
2. Create a test-only composition seam or dedicated test host.
3. Remove the app product dependency.
4. Run all six UI journeys, Release build validation, and dependency inspection.

**Expected result:** Release has no TestSupport product; Debug UI tests remain
deterministic.  
**Acceptance criteria:** architecture dependency table and built graph agree.  
**Documentation impact:** handoff blocker can be closed.  
**Recovery:** restore only the new test seam if UI fixtures fail; do not re-add
TestSupport to Release.  
**Risks:** conditional Swift imports do not condition Xcode product linkage.

## Task 6A: Freeze the production schema and private-cloud topology

**Status:** BLOCKED on explicit product decisions and executable topology proof  
**Objective:** Freeze only the stable identity, metadata provenance, deletion,
backup/restore, outbox/tombstone, and private-cloud contracts that release-one
data requires.  
**Dependencies:** Tasks 5 and 6; owner decisions in Product 00; a bounded
`CKSyncEngine` spike before cloud fields or entitlements are committed.  
**Files:** Product 00, Architecture, Domain/Application contracts, new selected
Core Data model generation and mapping, future sync boundary, and focused tests.  
**Consumes:** selected Core Data engine/factory, private-only topology,
device-only opt-out, stable IDs, event/receipt contracts.  
**Produces:** one versioned production schema and topology contract for Tasks 7
through 9.  
**Preconditions:** current V2 is candidate evidence only; provider choices remain
replaceable adapters and no entitlement is authorized by this task alone.

### Remaining implementation steps

1. Resolve `DEC-IDENTITY-002`, the generic metadata provenance contract,
   `DEC-DELETE-001`, `DEC-BACKUP-001`, `DEC-RESTORE-ACCOUNT-001`, and the erase
   recovery/device-control policies without inventing owner preferences.
2. Define explicit records for portable identity, user overrides, immutable
   events/receipts, placements, outbox intent, tombstones, generation/account
   fencing, and opaque persisted `CKSyncEngine` state.
3. Add failing model-audit, migration, rebuild/export/restore, account-change,
   offline convergence, and anti-resurrection tests.
4. Run a minimal private-CloudKit topology spike. If an ordering/fence guarantee
   cannot be proved, remove that promise rather than encoding an assumption.
5. Add the checked-in production model/mapping and minimum implementation.
6. Measure representative migration/rebuild/export/restore/cleanup behavior.
7. Update Product 04/05/08/09 and this handoff before Task 7 begins.

**Verification:** focused model/topology contracts, selected-store tests, full
package, workspace, two-device CloudKit matrix, and deterministic portable
round trips.  
**Expected result:** one audited schema/topology whose destructive and remote
claims have exact recovery and retry evidence.  
**Acceptance criteria:** every Gate C decision is explicit; no open decision is
encoded as a default; production model identity is checked in.  
**Documentation impact:** Product 00/04/05/08/09 and Architecture.  
**Recovery:** preserve prior selected-engine models as migration fixtures and
never deploy an unproved CloudKit production schema.  
**Risks:** irreversible identity collapse, unportable backup, data resurrection,
account mixing, false acknowledgement, and CloudKit production-schema
immutability.

## Task 7: Implement production Library organization and capture

**Status:** NOT STARTED  
**Objective:** Persist and operate Pile, Todo, Collection, Smart List, groups,
placements, and capture duplicate/placement review through the selected store.  
**Dependencies:** Tasks 5, 6, and 6A.  
**Files:** Domain/Application capture and Pile contracts, selected store schema and
repository, `LibraryHomeView`, `PileView`, capture views, and tests.  
**Consumes:** `PileQuerying`, `PileTriageServicing`, `CaptureWorkflow`, list entry
invariants, selected repository transactions.  
**Produces:** production Pile query/triage, list/group management, Smart rules,
duplicate review, destination placement, and exact undo receipts.  
**Preconditions:** placement ownership stays separate from item lifecycle; Smart
membership remains derived.

### Remaining TDD cycle

For each bounded sub-scope, add one production repository contract test, observe
RED, implement minimum behavior, rerun focused and regression suites, then add the
matching UI journey. Complete Pile before manual lists, manual lists before Smart
rules, and all destinations before capture placement.

**Verification:** selected-store contracts, Application/Feature tests, iPhone and
iPad UI journeys, export/reopen checks.  
**Expected result:** production data survives reopen and every mutation has exact
scope, receipt, cancel, and recovery.  
**Acceptance criteria:** Product 22 ownership rules and mapped `TEST-LIB-*` cases
pass.  
**Documentation impact:** Product 03/05/08/09 traceability and handoff.  
**Recovery:** use operation receipts and placement-local undo; never delete the
LibraryItem when removing one placement.  
**Risks:** sibling-list mutation, Smart/manual ownership confusion, duplicate
merge loss, stale bulk previews, and Pile presentation drift.

## Task 8: Complete tracker and Logbook release-one workflows

**Status:** NOT STARTED  
**Objective:** Add completion, abandonment, reopening, repeats, progress modes,
editable/correctable Logbook events, TV episodes, notes, ratings, companions, and
release-one statistics without rewriting history.  
**Dependencies:** Task 7 and selected schema.  
**Files:** tracker Domain/Application contracts, selected store schema/repository,
tracker/logbook feature views, and mapped tests.  
**Consumes:** immutable lifecycle/log event model and exact receipts.  
**Produces:** full approved Enjoying and Logbook behavior.  
**Preconditions:** completion never silently forces 100 percent; corrections keep
lineage; repeats create new sessions/events.

### Remaining TDD cycle

Implement one lifecycle/mode end to end at a time: domain transition, repository
atomicity/replay, projection, feature state, accessibility, UI journey, reopen and
crash evidence. Remove `.updateProgress` and `.editLogEvent` placeholders only
when their real workflows pass.

**Verification:** mapped tracker/logbook tests, workspace journeys, representative
load, VoiceOver/Dynamic Type checks.  
**Expected result:** every history-changing action is event-based, idempotent,
correctable, and recoverable.  
**Acceptance criteria:** required `DT-TRACK-*`, `DT-TV-*`, `DT-LOG-*`, and
corresponding `TEST-*` cases pass.  
**Documentation impact:** traceability and status headers.  
**Recovery:** preserve immutable prior events and explicit correction lineage.  
**Risks:** lifecycle/progress conflation, duplicate history, unaired episodes,
timezone semantics, and statistics reading mutable projections.

## Task 9A: Complete local data management and privacy controls

**Status:** BLOCKED on Task 6A decisions  
**Objective:** Ship truthful export, encrypted backup, restore, Trash, permanent
deletion, and device-local erase while the local store remains canonical.  
**Dependencies:** Tasks 6A through 8.  
**Files:** selected-store data-management services, settings/data-management
features, portable format definitions, and mapped tests.  
**Consumes:** generation/export fence, authenticated manifest, selected backup,
restore, deletion, and erase-recovery policies.  
**Produces:** readable export, verified restorable backup, reviewed restore,
30-day Trash if approved, permanent deletion, and truthful device erase.  
**Preconditions:** every destructive action names its recovery capability and
never relies on private-cloud availability.

### Remaining implementation steps

Implement one portable/destructive contract at a time after its Product 00
decision: format and inspect, create, reopen, verify counts/digest, simulate
wrong key or interruption, restore into a new generation, then expose reviewed
UI. Keep human-readable export distinct from a restorable encrypted backup.

**Verification:** round-trip, wrong-key, tamper, low-storage, cancellation,
concurrent-write fence, restore collision, Trash retention, permanent-deletion,
and device-erase tests.  
**Expected result:** no destructive action outruns a verified recovery contract
or mislabels surviving data.  
**Acceptance criteria:** corresponding local data/privacy gates in Product 08
pass.  
**Documentation impact:** decisions, privacy/support copy, and recovery guide.  
**Recovery:** retain the source generation until the new generation or terminal
destructive receipt is verified.  
**Risks:** key loss, inconsistent snapshot, misleading backup labels, and
accidental deletion outside the reviewed scope.

## Task 9B: Complete onboarding and optional private iCloud

**Status:** BLOCKED on Task 6A topology and capability approval  
**Objective:** Provide truthful first-run disclosure and optional private
`CKSyncEngine` delivery while local data remains canonical.  
**Dependencies:** Task 9A plus the proved Task 6A cloud topology.  
**Files:** future `DownTimedSync`, onboarding/settings/status/conflict features,
entitlements only after approval, privacy manifest, and mapped tests.  
**Consumes:** outbox/event/tombstone contracts, opaque persisted engine state,
device-local sync preference, account/device/erase fences.  
**Produces:** default-on-after-disclosure private iCloud, device-only opt-out,
offline local commits, account-change quarantine, and repair/status UI.  
**Preconditions:** no CloudKit request before disclosure acknowledgement; opt-out
never deletes cloud data or changes another device.

### Remaining implementation steps

Add outbox/engine-state crash tests before capability changes. Implement local
commit and replay first, then staged remote pages, account change, device
registration/retirement, tombstone acknowledgement, and any approved erase
barrier. Add CloudKit capability and schema only after the adapter passes the
two-device contract.

**Verification:** disclosure/no-network, device-only opt-out, offline two-device,
duplicate/edit/delete races, engine-state response loss, account change,
registration retirement, process crash, and physical-device evidence.  
**Expected result:** local success never depends on network; remote ambiguity is
quarantined and visible.  
**Acceptance criteria:** corresponding private-cloud gates in Product 08 pass.  
**Documentation impact:** decisions, privacy manifest, support/troubleshooting,
and release evidence.  
**Recovery:** pause/quarantine ambiguous remote work; preserve local canonical
data and exact receipts.  
**Risks:** account mixing, false acknowledgement, data resurrection, lost
nonexportable proof key, and an assumed CloudKit ordering primitive.

## Task 10: UI, accessibility, performance, and publication gate

**Status:** NOT STARTED  
**Objective:** Validate every shipped component and state across required iPhone
and iPad sizes/orientations, appearance, accessibility, performance, Release
build, signed archive, TestFlight, privacy, and App Store requirements.  
**Dependencies:** Tasks 5 through 9B complete.  
**Files:** feature views, test plan/CI, privacy manifest, release documentation,
and App Store metadata after owner input.  
**Consumes:** complete release-one workflows and approved visual system.  
**Produces:** publishable release candidate and checked-in evidence index.  
**Preconditions:** no placeholder route, test fixture dependency, or open
release-blocking decision remains.

### Remaining implementation steps

1. Encode iPhone/iPad, compact/regular, light/dark, Dynamic Type, contrast,
   Reduce Motion/Transparency, RTL, keyboard, VoiceOver, offline, permission,
   protected-data, migration, and recovery matrices.
2. Measure launch, query, scrolling, migration, rebuild, export, sync, memory,
   energy, and storage at representative load.
3. Validate iOS 26 minimum runtime and current iOS runtime.
4. Add privacy manifest, CI, Release dependency checks, archive automation, and
   traceability manifest.
5. Run physical-device accessibility/security tests, signed archive, TestFlight
   upgrade, and App Store review checklist.
6. Update handoff and remove the active-work pointer only after all evidence is
   green.

**Verification:** exact matrix in Product 08 plus `git diff --check`, package,
workspace, device, archive, and TestFlight commands.  
**Expected result:** no failure, skip, placeholder, clipped essential content,
privacy leak, or unreviewed capability.  
**Acceptance criteria:** every release gate has a checked-in current result and
artifact reference.  
**Documentation impact:** README, support/privacy, release notes, evidence index,
and archived handoff.  
**Recovery:** reject the candidate and keep the last verified recovery point;
never weaken tests or deployment target to obtain green output.  
**Risks:** current environment has only iOS 27 simulators and no device/archive
MCP workflow; signing and App Store values require repository-owner input.

## Verification baseline at reconciliation

| Gate | Current result |
| --- | --- |
| Core Data host target | 175 passed, 0 failed, 0 skipped |
| Core Data iOS simulator target | Covered by the current complete workspace run; macOS-only process-exit cases remain host evidence |
| Full package | 543 passed, 0 failed, 0 skipped through XcodeBuildMCP |
| `DownTimed-CI` iPhone simulator | 535 passed, 0 failed, 0 skipped through native XcodeBuildMCP on iPhone 17 Pro; all six UI journeys passed; `-parallel-testing-enabled NO` is required for deterministic Xcode 27 execution |
| Core Data strict Swift format | PASS |
| Documentation relative links | Pending final reconciliation rerun |
| Default Markdown lint | FAIL, 4,300 findings across 54 files under the unconfigured repository default |
| iOS 26 runtime | BLOCKED, only iOS 27.0 simulators installed |
| GitHub PR/issue lookup | PASS through the configured connector: no open PR and no open issue; local `gh` authentication remains invalid |
| iPad/appearance/accessibility full matrix | NOT RUN in this reconciliation |
| Release dependency graph/archive/device/TestFlight | NOT RUN or unavailable |

These results prove the selected-engine package factory and current prototype
baseline only. They do not prove app composition through that factory, truthful
recovery UI, the production schema, or release readiness.

## Plan maintenance

- Update `Last reconciled`, `Current status`, and `First unfinished task` before
  coding whenever branch, HEAD, or worktree materially differs from the handoff.
- Mark a task COMPLETE only after its exact current verification passes.
- Append failures and blocked commands to the handoff; do not hide them in prose.
- Preserve task history and rationale, but remove stale claims that contradict
  source/tests.
- Before ending a session, update this plan and the handoff together.
- Do not commit, push, publish, or open a pull request without separate explicit
  authorization.
