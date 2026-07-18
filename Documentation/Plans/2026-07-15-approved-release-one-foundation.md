# Approved Release-One Foundation Execution Plan

**Source-of-truth revision:** `foundation-r2`

**Last reconciled:** `2026-07-18T22:46:20+04:00`

**Branch snapshot:** `codex/downtimed-v1-release` at `b4966e48e6d4194a7554c4e2c21478ffc78669f8`

**Goal:** Deliver the production-safe foundation for DownTimed release one, then
complete its approved Library, Enjoying, and Logbook scopes without freezing a
store schema or release graph before the evidence supports that choice.

**Architecture approach:** Thin SwiftUI app composition over persistence-neutral
Domain/Application contracts. Compare local transactional adapters behind one
shared contract; select one explicitly; expose generation-bound recovery states;
then build each release-one scope to completion in dependency order.

**Technology and subsystem:** Xcode 27 beta verification environment, Swift 6,
SwiftUI, Observation, Swift
Testing, XCTest/XCUITest, SwiftData comparison adapter, selected Core Data
engine, SQLite store families, and XcodeBuildMCP.

**Canonical handoff:** [`docs/agent-handoff.md`](../../docs/agent-handoff.md)

**Current status:** **IN PROGRESS**. Tasks 5 and 6 are functionally complete:
the thin app composes the package-owned Core Data bootstrap, every approved
bootstrap/recovery state has a persistence-neutral SwiftUI path, and the
shipping target links only `DownTimedFeature` plus `DownTimedCoreDataStore`.
The production schema, Pile/lists, remaining tracker/Logbook workflows, local
data management, and private-iCloud runtime remain blocked behind Task 6A.
The app now states truthfully that private iCloud is only a saved preference in
the current build. The functional sanity increment fixes regular-width Library
dispatch, removes fake unfinished-workflow sheets, isolates sample artwork from
Release, proves production mutations through two Core Data reopens, and adds a
fixture-free shipping-composition journey that passes on iPhone and iPad. An
unsigned generic-device Release archive also passes local validation. A
schema-free Application resolver now proves the locked provider-neutral
metadata field order, exact winning provenance, unknown fallback, active user
override survival, and reset-to-provider behavior without choosing a provider
or changing persistence. Shipping copy is now externalized through 308
generated base-English resource symbols with 308 catalog keys and 337
production call sites, without selecting the unresolved launch-language set;
locale-order, digits, bidirectional isolation, search, casing,
list formatting, plural, catalog-parity, compiler, safe long-pseudo, and RTL
contracts pass on iPhone and iPad. UI-test launches now establish normal text
size and LTR direction by default, with forced RTL isolated to its dedicated
journey; the production app has no direction override and remains locale-driven.
Accessibility-size root tabs preserve full
accessibility names while avoiding regular-width pager overlap. A bounded
SwiftUI performance preflight removes per-row `DateFormatter` construction from
Logbook occurrence rendering and proves selected civil dates survive hostile
environment calendars/time zones. The same schema-independent preflight now
retains one exact snapshot-and-locale Library search index per scene,
pre-normalizes haystacks, preserves query state across adaptive composition,
and corrects Turkish dotted-I and full-width matching. Optimized 500-row
production queries measure 1.025 to 1.188 ms median versus the former 3.263 ms
rebuild path; representative device profiling remains open.
Persisted and
projected English display values remain schema-bound Task 6A work. An Apple-
source topology audit now proves that an
entitlement-free `CKSyncEngine` harness would be API-shape evidence only, not
private-cloud execution proof. This does not make the repository release-ready.
The final current-tree functional audit covered all 55 Markdown documents and
the complete source/test inventory. It confirms nine blocking V1 gaps: the
prototype-only schema; missing production Pile and Library organization;
reduced capture; incomplete tracker/Logbook behavior; incomplete category
identity; absent data management; incomplete global shell actions; unproved
private-iCloud topology; and missing release traceability/evidence. No production
`TODO`, `FIXME`, or textual stub marker hides these gaps. `ShellRouteView` and
the unavailable production Pile remain explicit incomplete product surfaces.
A current-run native product audit further confirms that the present shell is a
hybrid of system and custom adaptation, not a stable V1 design. The owner has
locked landscape as the primary iPad target so its wide canvas provides
simultaneous source, content, and contextual-detail utility; portrait is an
adaptive fallback. Three corrected `1194 x 834` directions are generated and
structural Task 10 UI implementation is paused for the owner's numbered visual
selection. The audit, Apple-framework decisions, awesome-ios evidence, and
remaining owner choices are recorded in
[`Documentation/Design/Audits/2026-07-18/README.md`](../Design/Audits/2026-07-18/README.md).

**First unfinished task:** **Execute the authorized nonshipping development-
container `CKSyncEngine` proof with approved bundle
`app.bizarre.downtimed.cloudspike` and container
`iCloud.app.bizarre.downtimed.cloudspike`. The onboarding-receipt repair is
implemented and verified. Follow Product 00's schema-gate order: prove the
bounded topology, identity edge cases, metadata category behavior, and only then
the five always-applicable Task 6A policy bundles. The retained cloud branch also
requires the device-erase cloud axis, barrier, and registry decisions. Owner
preferences may be collected earlier, but no schema default may encode them out
of order. Do not start Task 7 from the candidate V2 model.**

**Owner decision locked 2026-07-17:** required ownership/private-iCloud
onboarding completes first; its reviewed choice is committed to a dedicated
versioned, atomic, complete-until-first-authentication protected device-local
receipt outside the canonical store root; only then may store preparation run.
Categories, migration import, and first capture are optional post-install setup.

## Global constraints

- Native Swift and SwiftUI only. No web runtime, JavaScript package manager,
  generated project system, or cross-platform UI.
- Target iPhone and iPad with iOS/iPadOS 26.0 minimum.
- Build and design primarily for iOS/iPadOS 27, using availability-safe native
  progressive enhancement while retaining every V1 workflow on iOS/iPadOS 26.
- Release-one root navigation is exactly Library, Enjoying, and Logbook.
- Do not add Player, Planner, CloudKit, App Groups, entitlements, or a hosted
  backend without the corresponding explicit architecture decision.
- Require no developer-operated server or separately paid runtime service.
  Third-party frameworks remain eligible only when they materially improve the
  product without adding hosted infrastructure or an operations burden.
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

Trust product, platform, implementation, and release claims in this order:

1. [`AGENTS.md`](../../AGENTS.md)
2. [`00 Scope and decisions`](../Product/00-scope-and-decisions.md)
3. [`Architecture`](../Architecture.md) and the remaining normative product and
   domain contracts in the [Product specification index](../Product/README.md)
4. Apple's current HIG and installed SDK behavior for native platform semantics
5. source, verified SwiftUI runtime behavior, and executable tests for current
   implementation and release truth
6. this plan
7. [`Agent handoff`](../../docs/agent-handoff.md)
8. Figma/comparator research as downstream brainstorming/alignment evidence,
   never implementation or release authority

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

## Task 2: Maintain downstream Figma alignment

**Status:** DEFERRED  
**Objective:** Keep downstream Figma evidence aligned with locked product/domain
decisions, Apple platform behavior, and verified native runtime without making
Figma an implementation prerequisite or release gate.
**Dependencies:** Product truth from Task 1.  
**Files:** `Documentation/Plans/2026-07-15-complete-figma-parity-expansion.md`,
Product 19, Product 21, and dated Figma evidence under the competitor audit.  
**Consumes:** approved navigation, design tokens, Apple platform behavior,
verified native runtime, and existing Figma file/node evidence.
**Produces:** a noncanonical design subplan and traceable screenshots/components.  
**Preconditions:** no desktop GUI work shares a leased target with another task.

### Current evidence

- Branch commits record Figma baseline, component workbench, and contradiction
  corrections.
- Product 19 says the direction is approved but the complete prototype and
  Present-mode traversal remain in progress.
- The separate Figma plan still has unchecked steps and is not runtime evidence.

### Remaining implementation steps

Resume only when downstream brainstorming/alignment would clarify an already
decided interaction. Re-capture current Figma evidence before changing it,
update it to match product truth and verified native behavior, compare matching
viewport screenshots, and record node IDs.

### Verification

Use the Figma MCP structural/read tools plus same-state screenshot comparison.
No runtime completion claim follows from this task.

**Expected result:** downstream workbench follows one decided direction and keeps
honest Planned / In progress / Verified labels.
**Acceptance criteria:** no Figma artifact overrides product/domain decisions,
Apple behavior, or verified runtime, and no unsupported implementation/release
claim follows from prototype evidence.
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

- The last complete host-package baseline passes all 682 tests after the
  physical Mac was unlocked: Domain 38, Application 153, SwiftData comparison
  68, Feature 180, project structure 13, Core Data 215, and release validation
  15. The final narrow toolbar/session-row edits separately pass all 185 Feature
  tests; a complete post-edit package rerun remains pending. The earlier locked-
  host `EPERM` was environmental; no fixture or assertion was weakened.
- The last complete serialized `DownTimed-CI` coverage passes 639 tests on each
  device family, 0 failed and 0 skipped across 622 non-UI, 9 tracker UI, and 8
  bootstrap UI tests. A complete post-edit workspace rerun remains pending.
- Fixture-free shipping-composition evidence is current on both iPhone and
  iPad. Two consecutive iPhone runs on the same preserved database created
  distinct items and proved capture, start, Quick Log, terminate, relaunch,
  and persistence without erasing data. A current iPad run proves the same
  production composition.
- Nine tracker UI journeys cover empty Library, accessibility XXXL, manual
  capture through Quick Log, three-tab launch, adaptive Home route dispatch,
  canonical Pile navigation/search/filter/sort, and Library search at
  accessibility XXXL, plus long-pseudolocalized XXXL usability and RTL semantic
  order on both device families.
- Production Core Data smoke coverage proves capture, start, and Quick Log
  identities across two close/reopen boundaries.

### Remaining implementation steps

None for this bounded tracker foundation. Production Pile, lists, later
lifecycle behavior, data management, and private iCloud belong to Tasks 6A
through 9B.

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
**Risks:** fixture journeys still use the isolated Debug test host. Separate
shipping-target UI proof and an unsigned generic-device Release archive now
exist, but signed distribution, an accepted non-beta toolchain, iOS 26 runtime,
and physical-device evidence do not.

## Task 4A: Prove the current Core Data candidate slice

**Status:** COMPLETE for the bounded existing slice  
**Objective:** Prove checked-in models, bounded projections, exact commands and
receipts, source-preserving migration generations, explicit recovery, durable
control files, concurrency safety, and representative tracker load.  
**Dependencies:** Task 3 contracts.  
**Files:** the 28 Swift source files and 4 checked-in resource files under
`DownTimedPackage/Sources/DownTimedCoreDataStore/`, plus the 20 test files under
`DownTimedPackage/Tests/DownTimedCoreDataStoreTests/`.
**Consumes:** `TrackerServicing`, tracker domain/application values, SQLite/Core
Data APIs.  
**Produces:** selected `CoreDataTrackerStore`, projection repository,
generation resolver, migrator, recovery, manifest/journal, fingerprint,
quarantine, and checked-in V1/V2 resources.  
**Preconditions:** arbitrary URL openers and binding mutation remain internal.

### Current evidence

- Host `DownTimedCoreDataStoreTests`: 204 passed, 0 failed, 0 skipped.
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

1. Tasks 5 and 6 are complete: persistence-neutral app bootstrap mapping,
   truthful recovery UI, production Core Data composition, and Release graph
   isolation have executable coverage.
2. Task 6A: final-schema rebuild/export/restore, tombstone, and retained private-
   cloud outbox contracts.
3. Task 10: representative final-schema measurements and physical-device Class C
   keybag behavior.

### Exact first TDD cycle

No unfinished TDD cycle remains in Task 4B. The next unfinished TDD cycle is
Task 6A after its owner decisions. The retained private-iCloud path additionally
requires the bounded topology proof.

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

None. Tasks 5 and 6 subsequently passed their factory, bootstrap, UI, and
Release-graph tests. Continue with Task 6A without treating candidate V2 as the
production schema.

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

**Status:** COMPLETE for functional bootstrap composition and recovery UI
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

### Completed application and UI TDD cycles

1. Missing, protected, corrupt, and unsupported receipts remain distinct from
   missing onboarding state and never invoke candidate preparation or touch the
   canonical root.
2. `DownTimedApplication` owns persistence-neutral state/intent/result contracts;
   one serialized `CoreDataLocalLibraryBootstrap` owns receipt and candidate
   sequencing.
3. The thin app target constructs that bootstrap without mapping Core Data cases.
   Ready state retains the selected stack and no Release path imports SwiftData.
4. SwiftUI presents required disclosure, first install, legacy review/keep/delete,
   protected-data retry, migration update/recovery/adopt/discard, generation
   recovery, ready, and redacted failures.
5. Seven serialized UI journeys cover safe cancellation and confirmed legacy
   deletion, migration discard, and generation activation. Unfiltered
   accessibility audits remain enabled.
6. Invalid receipt attention no longer offers a retry that only rereads the same
   bytes. The owner selected reviewed in-app repair on 2026-07-18. Its exact-byte
   and digest-bound replacement path is the next TDD cycle.

### Residual release evidence

- Live VoiceOver focus/speech is not claimed. The audible simulator service was
  disabled at owner request after its launch-focus experiment returned the app
  name. Keep labels, headings, reading order, and audits; repeat live speech
  verification only with renewed owner approval.
- Physical iOS 26 protected-data/keybag behavior remains Task 10 evidence.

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

**Status:** COMPLETE
**Objective:** Preserve deterministic UI tests without linking test fixtures into
the production app.  
**Dependencies:** Task 5 production composition seam.  
**Files:** `DownTimed.xcodeproj/project.pbxproj`, app composition, UI-test fixture
entry, and a project-structure regression.  
**Consumes:** production environment factory and deterministic test host/seam.  
**Produces:** clean Release dependency graph plus equivalent UI-test coverage.  
**Preconditions:** do not simply delete linkage and break canonical Pile journeys.

### Completed TDD cycle

1. Project-structure tests assert the production target links exactly
   `DownTimedFeature` and `DownTimedCoreDataStore`.
2. `DownTimedUITestHost` owns deterministic fixture dependencies, uses
   `SKIP_INSTALL=YES`, and is the UI-test target.
3. Release contains no `DownTimedTestSupport` linkage or host artifact.
4. Four deterministic sample images live in `UITestAssets.xcassets`, which the
   shipping target excludes and the UI-test host includes. Release `Assets.car`
   contains no sample artwork.
5. Release simulator builds, dependency/asset inspection, and current UI
   journeys pass.
6. `DownTimedShippingUITests` targets the real `DownTimed` app under an isolated
   Release-derived configuration with no fixture arguments or package products.
   Its production Core Data capture/start/Quick Log/relaunch journey passes on
   iPhone and iPad.

**Expected result:** Release has no TestSupport product; Debug UI tests remain
deterministic.  
**Acceptance criteria:** architecture dependency table and built graph agree.  
**Documentation impact:** handoff blocker can be closed.  
**Recovery:** restore only the new test seam if UI fixtures fail; do not re-add
TestSupport to Release.  
**Risks:** conditional Swift imports do not condition Xcode product linkage.

## Task 6A: Freeze the production schema and V1 cloud scope

**Status:** IN PROGRESS. The owner retained private iCloud in V1 and authorized
the isolated development-container proof. Production schema and capability
remain blocked until that proof and the remaining ordered policy decisions pass.
**Objective:** Freeze the stable identity, metadata provenance, deletion,
backup/restore, event, placement, and tombstone contracts required by V1. Add
outbox, account/device fencing, persisted `CKSyncEngine` state, and the retained
private-cloud topology only after its bounded proof passes.
**Dependencies:** Tasks 5 and 6; owner decisions in Product 00. The retained V1
private-cloud path requires a bounded `CKSyncEngine` spike before cloud fields
or entitlements are committed.
**Files:** Product 00, Architecture, Domain/Application contracts, new selected
Core Data model generation and mapping, a future sync boundary for the retained
cloud path, and focused tests.
**Consumes:** selected Core Data engine/factory, stable IDs, event/receipt
contracts, and the resolved V1 cloud-scope decision. Private-cloud topology and
device-only opt-out are consumed by the retained cloud path.
**Produces:** one versioned production schema with semantic presentation state,
plus a proved V1 private-cloud topology contract.
**Preconditions:** current V2 is candidate evidence only; provider choices remain
replaceable adapters and no entitlement is authorized by this task alone.

### Current decision-independent evidence

- `resolveMetadataField(_:)` executes the locked provider-neutral per-field
  order across active user-authored, canonical-decision, accepted-import,
  preferred-provider, other policy-selected current-provider, and one
  prefiltered local-snapshot fallback covering eligible nonexpired or last-known
  inputs.
- The result preserves the exact winning source and opaque provenance, including
  whether the local fallback is current or last-known, and an empty candidate
  set remains unknown instead of fabricating display data.
- Provider eligibility, locale/cache policy, category choice, and same-tier
  ranking happen before this boundary and remain open.
- `UserOverrideCleared` is correctly modeled as reset-to-provider: no active
  override candidate enters resolution, so the next eligible provider value can
  win. An earlier intentional-blank assumption was rejected by independent
  review and removed test-first.
- Eight focused resolver tests, all 153 Application tests, and all 215 Core Data
  target tests pass. The complete package/workspace rerun after later UI edits
  remains pending. No schema, provider adapter, CloudKit capability, or
  entitlement was added.
- The reviewed onboarding-receipt repair is implemented. Focused receipt repair
  coverage passes 6/6 and the complete Core Data target passes 215/215. Repair
  re-discloses the choice, compares exact observed bytes and digest under the
  exclusive receipt-directory lease, and never treats invalid as missing.
- `CoreDataTrackerWriteRepository` currently persists `Added locally`,
  `Not started`, and `Quick Log`; `TrackerProjections` emits `Just Enjoying` and
  `Started`. These are schema-bound presentation values, not acceptable
  localization primitives. The final schema/projections must store semantic
  state and localize only at the `DownTimedFeature` presentation boundary.
- [Apple's `CKSyncEngine` session](https://developer.apple.com/videos/play/wwdc2023/10188/)
  documents CloudKit and Remote notifications capabilities as real integration
  prerequisites. Its [official sample](https://github.com/apple/sample-cloudkit-sync-engine)
  additionally requires a valid development container, Developer Program
  signing, and a real device or Mac for push behavior; simulators cannot
  register for remote notifications.
- Manual `sendChanges` and `fetchChanges` can make a provisioned spike
  deterministic, but they do not prove scheduler or push behavior. Persisted
  opaque engine state, a durable app-owned outbox, account-change quarantine,
  response-loss adoption, and two-device convergence remain unimplemented.
- The current repository has no CloudKit import, entitlement, container,
  `CKSyncEngine` state store, outbox, tombstone, or sync target. The installed
  SDK accepted a local one-save `RecordZoneChangeBatch` with
  `atomicByZone = true`, which proves only API shape and no server guarantee.
- Host-keychain signing evidence now exists and is recorded in the handoff. The
  isolated bundle/container identifiers are approved; a CloudKit-enabled
  capability/profile and physical-device push evidence remain absent. No honest
  entitlement-free substitute exists for the required topology proof.

### Remaining implementation steps

The decision register now distinguishes locked generic identity/provenance
contracts from the category-specific spikes that remain. The unfinished steps
are:

1. Execute the authorized nonshipping development-container proof with bundle
   `app.bizarre.downtimed.cloudspike` and container
   `iCloud.app.bizarre.downtimed.cloudspike`. Allow CloudKit plus Remote
   notifications only on that isolated host,
   connect a signed device or Mac path, and create/delete only the approved test
   zones. Require fresh owner confirmation immediately before deleting the exact
   test zone. Every required ordering, fencing, convergence, and anti-
   resurrection guarantee must be proved. Failure leaves V1 private iCloud
   blocked; it does not authorize a weaker promise or managed-sync fallback.
2. Prove the remaining category-specific identity edge cases.
3. Prove the remaining category-specific metadata-provider behavior. The
   provider-neutral field resolver is already executable; do not mistake it for
   category/provider approval.
4. Resolve `DEC-DELETE-001`, `DEC-BACKUP-001`,
   `DEC-RESTORE-ACCOUNT-001`, `DEC-ERASE-RECOVERY-001`, and the
   always-applicable local-retention axis of
   `DEC-DEVICE-ERASE-QUARANTINE-001`. Also resolve its retained-cloud post-cleanup
   axis, `DEC-ERASE-BARRIER-001`, and `DEC-DEVICE-REGISTRY-001`.
5. Define explicit records for portable identity, user overrides, immutable
   events/receipts, placements, tombstones, generation fencing, and semantic
   presentation state. Replace persisted/projected English display values and
   localize at the Feature boundary; do not exact-string-map existing English
   values or patch only selected callers. Add cloud outbox intent,
   account/device fencing, and opaque persisted `CKSyncEngine` state.
6. Add failing model-audit, migration, rebuild/export/restore, local destructive-
   action, account-change, offline-convergence, and anti-resurrection tests.
7. Add the checked-in production model/mapping and minimum implementation.
8. Measure representative migration/rebuild/export/restore/cleanup behavior.
9. Update Product 04/05/08/09 and this handoff before Task 7 begins.

**Verification:** focused model contracts, selected-store tests, full package,
workspace, deterministic portable round trips, and the two-device CloudKit
matrix.
**Expected result:** one audited V1 schema with exact destructive recovery
contracts plus proved private-cloud behavior. This does not mark Task 9B
complete.
**Acceptance criteria:** every V1-applicable Gate C decision is explicit; no
open decision is encoded as a default; production model identity is checked in.
**Documentation impact:** Product 00/04/05/08/09 and Architecture.  
**Recovery:** preserve prior selected-engine models as migration fixtures and
never deploy an unproved CloudKit production schema.  
**Risks:** irreversible identity collapse, unportable backup, data resurrection,
account mixing, false acknowledgement, and CloudKit production-schema
immutability.

## Task 7: Implement production Library organization and capture

**Status:** BLOCKED on Task 6A production schema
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

### Current bounded foundation evidence

- Pile/list Home links dispatch correctly in compact and regular navigation.
- The isolated UI-test host supplies a canonical Pile query and passes search,
  filter, sort, Review, Refresh, and accessibility checks on iPhone and iPad.
- Production `AppEnvironment` still has `pileQuery == nil`, so the user-reachable
  Pile truthfully renders unavailable.
- Production list cards are user-reachable but still render `ShellRouteView`.
  Data Management and Settings also map to that shell but have no current UI
  producer.

These facts validate presentation plumbing only. They do not start or complete
Task 7.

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
**Consumes:** immutable lifecycle/log event model, semantic event state localized
at the Feature boundary, and exact receipts.
**Produces:** full approved Enjoying and Logbook behavior.  
**Preconditions:** completion never silently forces 100 percent; corrections keep
lineage; repeats create new sessions/events.

### Contract decisions required before implementation

- Update Progress needs owner-approved unit identity, numeric
  precision/representation/step, effective occurrence representation, mutation
  semantics, total ownership, canonical digest bytes, and legacy Simple Counter
  policy. Current production persistence has no tracking-configuration or
  progress-event entity.
- Edit Log needs Task 6A lineage/tombstone/recovery records plus explicit
  correction-reason UI and LocalDate versus legacy Instant editing rules.
  Recommended invariant: Logbook correction/removal rebuilds Logbook and Stats
  only. Canonical item/session progress changes only through a progress command.
- Notes and people remain separate records. Device provenance is not displayed
  until an approved contract stores it.

### Remaining TDD cycle

Implement one lifecycle/mode end to end at a time: domain transition, repository
atomicity/replay, projection, feature state, accessibility, UI journey, reopen and
crash evidence. `ShellPlaceholderSheet` has been removed. Retain the typed
`.updateProgress` and `.editLogEvent` destination identities without exposing a
control or fake sheet until their real workflows pass. Event descriptions must
derive from semantic state at presentation time, never persisted localized
English text.

**Verification:** mapped tracker/logbook tests, workspace journeys,
representative load, Dynamic Type, accessibility API, and unfiltered audit
checks. Audible VoiceOver automation stays disabled unless the owner explicitly
requests it again.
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
**Objective:** Ship truthful export, an owner-approved protected portable backup,
restore, Trash, permanent deletion, and device-local erase while the local store
remains canonical.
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
UI. Keep human-readable export distinct from a restorable portable backup whose
protection matches the owner-approved policy.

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

`DEC-CLOUD-V1-SCOPE-001` retains private iCloud in V1. This task remains blocked
until the isolated proof, exact production capability approval, and all ordered
Gate C contracts pass. `DEC-CLOUD-001` remains the only approved topology.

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

**Status:** IN PROGRESS for independent preflight; final gate is blocked on
Tasks 6A through 9B, owner release inputs, accepted tooling, and signing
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

1. Lock one of the three current landscape iPad directions, derive its iPhone
   and portrait-fallback composition, then rebuild the shell and complete
   capture, Library, Pile, item detail, Enjoying, Logbook, onboarding, empty,
   loading, error, and recovery states with one coherent native adaptive
   hierarchy. Landscape is the primary iPad design target and must provide
   simultaneous source, content, and contextual-detail utility where the
   selected root benefits from it.
2. Encode iPhone/iPad, compact/regular, light/dark, Dynamic Type, contrast,
   Reduce Motion/Transparency, RTL, keyboard, accessibility API/audit, offline,
   permission, protected-data, migration, and recovery matrices. Do not run
   audible VoiceOver automation unless the owner explicitly requests it.
3. Measure launch, query, scrolling, migration, rebuild, export, sync, memory,
   energy, and storage at representative load.
4. Validate iOS 26 minimum runtime and current iOS runtime.
5. Re-audit the implemented privacy manifest against the final binary; add CI,
   signed archive/export automation, and the traceability manifest. Release
   dependency checks and unsigned generic-device archive proof already pass.
6. Run physical-device accessibility and protected-data tests, signed archive,
   TestFlight upgrade, and App Store review checklist.
7. Resolve `DEC-LOCALIZATION-001`, then run the approved language and final
   completed-workflow screenshot matrices against the checked-in base-English
   catalog. Schema-independent long-pseudolocalization and RTL preflight now
   pass on iPhone and iPad; Task 6A still owns semantic replacement of persisted
   and projected English display values.
8. Update handoff and remove the active-work pointer only after all evidence is
   green.

### Current independent preflight evidence

- `DownTimedShippingUITests` executes the real Release-derived composition with
  no fixtures or launch arguments and passes its full persistence journey on
  iPhone and iPad.
- An unsigned generic-device Release archive succeeds with local store
  validation, 0 Xcode-classified warnings/errors, production-only products,
  opaque app icons, the privacy manifest, and the Core Data models/mapping.
- A reviewed 308-key base-English package catalog externalizes shipping copy
  through 308 generated resource symbols used by 337 production call sites.
  Xcode 27's native `NSDoubleLocalizedStrings` corrupts `.stringsdict` selectors,
  so a DEBUG-only harness expands the already-formatted localized value instead.
  Focused iPhone/iPad long-pseudo XXXL journeys prove no format-token leakage,
  essential-action clipping, or blocked Library-to-Pile path. RTL journeys prove
  semantic Add, tab, carousel, progress, chevron, and navigation order.
  Every normal UI-test launch now explicitly resets native text size and LTR
  direction, while only the RTL journey opts into forced RTL. A focused iPad RTL
  run followed by a focused normal run passed opposite geometry assertions on
  the same simulator. The production app then built and launched with no test
  arguments and rendered base-English content at normal scale in LTR.
  The current accessibility-size icon-only visual-label workaround removes one
  pager overlap but is not accepted as the final design because every root must
  keep a visible text label at every supported Dynamic Type size. The current
  package baseline passes 687/687. The current complete iPad workspace gate
  passes 663 logical tests, 0 failed and 0 skipped. The current iPhone non-UI
  gate passes 644 tests; one focused capture-to-Enjoying-and-Quick-Log UI
  journey is failing and remains open. The launch-language set remains an
  explicit owner decision.
- Logbook rows now use structured Foundation formatting instead of creating a
  `DateFormatter` in each render. A render-level regression proves date-only
  events retain their Gregorian selected day under Buddhist-calendar and
  `Pacific/Kiritimati` environments; instants still honor environment locale,
  calendar, and time zone. An optimized host diagnostic measured the formatting
  path 20.8x to 84.4x faster than fresh formatter construction, but this is not
  representative-load, Instruments, physical-device, p95, memory, energy, or
  storage evidence. Xcode 27 simulator trace/export failures leave Task 10 step 2
  open.
- Scoped Library search now owns query/presentation state above the compact/split
  composition boundary and synchronously caches one index by the full
  `LibraryHomeSnapshot` plus full `Locale`. Searchable haystacks normalize once;
  query changes do not rebuild, while snapshot removal and locale changes
  invalidate immediately without exposing stale typed routes. Focused tests
  cover 20 query changes, locale/snapshot invalidation, Turkish dotted/dotless I,
  full-width forms, diacritics, and German `ß`. The optimized production model
  measures 1.025 to 1.188 ms median per 500-row mixed query, about 2.75x to 3.18x
  faster than the measured 3.263 ms rebuild path; value-equal full-snapshot cache
  comparison is 2.894 microseconds. This remains host evidence, not a physical-
  device Instruments or p95 gate.
- Official Apple requirements were refreshed on 2026-07-18. Xcode 26.6 is
  accepted for App Store submission; the installed Xcode 27 beta 3 is
  TestFlight-only. App Store metadata, in-app privacy/support URLs, signing,
  physical-device checks, and final privacy/export answers remain blocked.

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
**Risks:** current environment has only Xcode 27 beta 3 and iOS 27 simulators.
Apple currently accepts that beta for TestFlight testing only, not App Store
submission. An accepted non-beta Xcode release, iOS 26 runtime, device/archive
workflow, signing, and App Store values remain required.

## Verification baseline at reconciliation

| Gate | Current result |
| --- | --- |
| Core Data host target | PASS, all 215 tests, including the deliberate Class A file-protection fixture and receipt-repair contracts, on the unlocked host |
| Core Data iOS simulator target | Covered by the last complete 622-test non-UI workspace slice; macOS-only process-exit cases remain host evidence; complete post-edit workspace rerun pending |
| Full package | Last complete baseline PASS, all 682 tests with 0 failed and 0 skipped: Application 153, Feature 180, project structure 13, Core Data 215, Domain 38, SwiftData comparison 68, and release validation 15. After later narrow UI edits, Feature passes 185/185; complete package/workspace reruns remain pending. |
| `DownTimed-CI` iPad simulator | Last complete plan coverage passes through serialized XcodeBuildMCP execution: 622 non-UI plus 17 UI, for 639 total with 0 failed, 0 skipped, 0 expected failures, and 0 runtime warnings. Current focused RTL then normal-LTR journeys pass on the same simulator after launch-state isolation. A separate post-edit three-journey search batch has two failures under investigation, so complete post-edit workspace authority remains pending. |
| iPhone simulator | Last complete plan coverage passes: 622 non-UI plus 9 tracker and 8 bootstrap/recovery journeys, for 639 total with 0 failed, 0 skipped, 0 expected failures, and 0 runtime warnings on iPhone 17 Pro. The MCP call reached its 300-second transport limit, but the unchanged underlying `xcodebuild` completed and the `.xcresult` reports `639/639`; complete post-edit workspace rerun pending. |
| SwiftUI performance preflight | PARTIAL: removed per-row Logbook `DateFormatter` construction and retained/pre-normalized scoped Library search by exact snapshot plus locale. Render regression preserves a selected Gregorian civil day under Buddhist/Kiritimati environment overrides; search regression preserves immediate invalidation, typed routes, Turkish dotted/dotless I, width, diacritic, and German `ß` behavior. Optimized 500-row host search measures 1.025 to 1.188 ms median versus 3.263 ms before. Representative device trace, p95, hitch, memory, energy, and storage gates remain open. |
| Fixture-free shipping composition | PASS on the current iPhone code plus earlier consecutive iPhone and iPad evidence: real Core Data capture, start, Quick Log, exactly three semantic roots, terminate, relaunch, and distinct persisted identities; no fixture arguments or TestSupport linkage |
| Strict Swift format | PASS across 159 Swift files in `DownTimed`, `DownTimedPackage`, `DownTimedUITests`, and `DownTimedShippingUITests` |
| Documentation relative links | PASS, 198 relative links across 40 current project documents in `AGENTS.md`, `README.md`, `Documentation/**/*.md`, `docs/**/*.md`, and `DesignSources/**/*.md` |
| Default Markdown lint | FAIL, 4,422 findings across 55 files under the unconfigured repository default |
| iOS 26 runtime | BLOCKED, only iOS 27.0 simulators installed |
| App Store accepted toolchain | BLOCKED: only Xcode 27 beta 3 is installed. Current [Apple release notes](https://developer.apple.com/help/app-store-connect/release-notes/) accept it for TestFlight testing only; install Xcode 26.6 or another then-current accepted non-beta release before submission proof. |
| GitHub PR/issue lookup | PASS through the configured connector: no open PR and no open issue; local `gh` authentication remains invalid |
| iPad/appearance/accessibility full matrix | PARTIAL: the last complete 17-journey matrix passes, including Dynamic Type, long-pseudo XXXL, RTL semantic order, and unfiltered accessibility audits. Current focused RTL-to-LTR isolation also passes. Two current post-edit search journeys fail separately and remain open. Audible VoiceOver automation is disabled by owner request; accessibility API and audit coverage remain active. |
| Release dependency graph/archive/device/TestFlight | Release graph structure tests, Release simulator build, production sample-asset exclusion, bundled privacy manifest, and unsigned generic-device archive/local validation pass. Device archive objects compile the live UIKit protected-data branch. Distribution signing, physical device, and TestFlight remain unavailable or not run. |

These results prove the selected-engine package factory, production composition,
truthful recovery UI, TestSupport isolation, and current privacy manifest. They
do not prove the production schema, private-iCloud runtime, complete release-one
workflows, physical-device behavior, signed distribution archive/export, or
release readiness.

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
