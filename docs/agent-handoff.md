# Agent Handoff

## Handoff metadata

- Source-of-truth revision: `foundation-r2`
- Last reconciled: `2026-07-17T19:30:14+04:00`
- Handoff status: **PARTIAL**. The package factory and current package/workspace
  gates are green. The post-onboarding installation boundary is decided and the
  app-bootstrap RED is executable; visual owner decisions, production
  composition, and release-only evidence remain open.
- Repository: `.`
- Current branch: `codex/downtimed-release-one-approved`
- Current HEAD: `5a928c05b51d9840cb329a0de91710c567a50a5e`
- Upstream: none configured.
- Default base: local `origin/main` at
  `58e37490070e7ac2ed0026802fc6ef6d683f2c92`; HEAD is 4 commits ahead and 0
  behind. `origin/HEAD` is not configured.
- Worktree: dirty before reconstruction and never cleaned, reset, stashed,
  restored, staged, or committed by this work.
- Canonical active plan:
  [`Documentation/Plans/2026-07-15-approved-release-one-foundation.md`](../Documentation/Plans/2026-07-15-approved-release-one-foundation.md)
- Related issue or pull request: the configured GitHub connector found no open
  pull request and no open issue. Local `gh` authentication is invalid, so the
  connector result is the current read-only authority.
- Reconstructed-objective confidence: **high** for the selected local engine,
  package-factory state, app-bootstrap next task, and release-one order; **medium** for Gate C
  policies that still require owner decisions and executable CloudKit evidence.

## Resume in 60 seconds

1. Work from repository root, `.`.
2. Read, in order:
   - [`AGENTS.md`](../AGENTS.md)
   - this handoff
   - the [active plan](../Documentation/Plans/2026-07-15-approved-release-one-foundation.md)
   - [`DEC-STORE-001`](../Documentation/Product/00-scope-and-decisions.md#dec-store-001--local-transactional-store-prototype-comparison)
   - [`DEC-LEGACY-STORE-001`](../Documentation/Product/00-scope-and-decisions.md#dec-legacy-store-001--prerelease-local-store-handling)
   - [Architecture, persistence and optional delivery](../Documentation/Architecture.md#7-persistence-and-optional-delivery)
3. Compare the live repository with this snapshot:

   ```sh
   git branch --show-current
   git rev-parse HEAD
   git status --short --branch
   git rev-list --left-right --count HEAD...origin/main
   ```

4. Through XcodeBuildMCP, rerun the host/package baseline after any persistence
   change. Last verified: 175 Core Data tests and 543 total package tests, all
   green with parallel execution disabled.
5. Continue **Task 5, receipt-gated package bootstrap and recovery UI** with one
   failing integration contract in
   `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataLocalLibraryBootstrapTests.swift`:
   a missing protected onboarding receipt must return onboarding without invoking
   candidate preparation and without creating or leasing the canonical root.
6. Implement one persistence-neutral protocol in `DownTimedApplication` and one
   serialized `CoreDataLocalLibraryBootstrap` actor in `DownTimedCoreDataStore`.
   The actor, not `AppComposition` or Feature closures, must own receipt
   compare-and-set, candidate capabilities, transition identity, and the active
   ready store. Make the raw production candidate entry point internal once this
   gate is executable.
7. Only after the package gate and its crash/concurrency/protection matrix are
   green, adapt `AppBootstrap` to the neutral protocol and replace
   `SwiftDataTrackerStore.open`. Feature must not import Core Data; the thin app
   target constructs dependencies but performs no Core Data case mapping.

## Mission and definition of done

### Verified mission

Deliver a private, local-first, Apple-native iPhone and iPad release whose root
navigation is exactly Library, Enjoying, and Logbook. The current foundation
increment must compose the selected Core Data engine through one production
generation-bound factory, remove TestSupport from Release, then freeze the
production schema/private-cloud topology before feature expansion.

Player, Planner, social/account features, a web runtime, Mac, and unapproved
entitlements are outside release one.

### Definition of done for the active foundation plan

1. Core Data remains selected as the local transactional engine based on current
   atomicity, bounded-query, migration/recovery, process-exit, snapshot, and
   protection evidence.
2. Production bootstrap opens only one authenticated generation at a canonical
   protected root and exposes typed first-install, migration, recovery,
   protected-data, and legacy-review states without arbitrary URLs or empty
   fallback.
3. `DownTimedTestSupport` is absent from the Release application graph while UI
   tests retain deterministic fixture injection.
4. Gate C explicitly resolves identity, metadata provenance, deletion,
   backup/restore, outbox/tombstones, and private-cloud topology before the
   production schema freezes.
5. Package tests, the complete workspace test plan, iPhone/iPad checks, and
   Release-graph checks pass with current recorded evidence.
6. This handoff and plan name the next bounded release-one scope instead of
   claiming publication readiness.

### Not yet proven release completion

The repository is not a publishable V1. Production Pile/lists, full tracking and
Logbook workflows, local data management, private iCloud, minimum-iOS-26
evidence, physical-device Class C behavior, privacy manifest, signing, archive,
TestFlight, App Store metadata, and complete accessibility/performance matrices
remain incomplete or blocked.

## Source-of-truth order

1. [`AGENTS.md`](../AGENTS.md), repository constraints and resume pointer.
2. [`Documentation/Product/00-scope-and-decisions.md`](../Documentation/Product/00-scope-and-decisions.md), locked and open decisions.
3. [`Documentation/Architecture.md`](../Documentation/Architecture.md), layer,
   persistence, privacy, and release boundaries.
4. The [active plan](../Documentation/Plans/2026-07-15-approved-release-one-foundation.md), ordered execution state.
5. This handoff, current repository snapshot and verification state.
6. `DownTimed/`, `DownTimedPackage/Sources/`, and executable tests.
7. Remaining normative Product documents indexed by
   [`Documentation/Product/README.md`](../Documentation/Product/README.md).
8. Figma and comparator ledgers as design/research evidence, never runtime proof.
9. GitHub issue/pull-request state when available through the configured
   read-only connector.

When sources disagree, preserve the stricter architecture or explicit open
decision. Current implementation never becomes silent decision authority.

## Repository snapshot

- Original reconstruction snapshot: `2026-07-16T22:02:07+04:00`.
- One worktree exists on `codex/downtimed-release-one-approved` at `5a928c0`.
- Recent branch commits, newest first:
  - `5a928c0 docs: record Figma contradiction corrections`
  - `7a6f523 docs: record Figma component workbench`
  - `9aa46c5 docs: repair Figma baseline evidence`
  - `a38e032 docs: baseline Figma parity expansion`
- No upstream and no `origin/HEAD` symbolic ref are configured.
- No staged files existed at the original snapshot or current reconciliation.
- Original pre-edit state: 40 modified tracked files, 5 deleted tracked files,
  and 516 untracked paths.
- State before this decision reconciliation: 42 modified tracked files, 5
  deleted tracked files, and 523 untracked paths.
- The first documentation pass added the active pointer/handoff reconciliation.
  The bounded implementation expansion added two new Core Data source files and
  four new Core Data test files; it also edited existing untracked Core Data
  files, which path-count deltas cannot reveal.
- Every other pre-existing modified, deleted, and untracked path remains
  preserved as potentially valuable user work.

## Current state summary

**VERIFIED FACT:** Core Data is the selected local transactional engine. The
host Core Data target passes 175 tests. The complete package passes 543 tests.
The complete iPhone simulator plan passes 535 tests, including all six UI
journeys; macOS-only process-exit suites remain host evidence.

**VERIFIED FACT:** Engine selection is not production composition. The app still
opens `SwiftDataTrackerStore`; the package-owned canonical-root Core Data factory
and its typed first-install/legacy/migration/recovery/protected-data contract now
exist, but are not mapped into persistence-neutral app phases. Release still
links `DownTimedTestSupport`.

**VERIFIED FACT:** Class C protection and the app-sandbox/exclusive-lease threat
boundary are locked. Simulator/package tests prove configuration and fail-closed
behavior, not physical iOS keybag enforcement.

**VERIFIED FACT:** Native XcodeBuildMCP completed the current full
`DownTimed-CI` plan on iPhone 17 Pro with 535 passed, 0 failed, 0 skipped and no
diagnostics when Xcode parallel testing was explicitly disabled.

**STRONG INFERENCE:** Task 5 can proceed without the final schema because it owns
only canonical-root discovery, legacy review, first install, authenticated
generation opening, and typed bootstrap states.

## Completed work

### Native tracker foundation

- `DownTimedApp` delegates composition through `AppBootstrap` and `ContentView`.
- `AdaptiveRootView` preserves Library, Enjoying, and Logbook across compact and
  regular layouts.
- `TrackerFeatureStore` supports manual capture, Just Enjoying start, Quick Log,
  Pause, Resume, Cancel Empty, query refresh, retry, and cross-scene invalidation.
- Current host package evidence: 543 passed, 0 failed, 0 skipped.

### SwiftData comparison adapter

- V1 through V3 tracker schemas, explicit saves, operation envelopes,
  local-date occurrence semantics, and lifecycle events exist under
  `DownTimedPackage/Sources/DownTimedStore/`.
- It failed source-preserving migration recovery and bounded-query selection
  gates. Retain it as comparison evidence; do not expand its schema.

### Core Data engine gate

- Checked-in V1/V2 models and mapping resources with exact audits.
- Bounded destination queries, stable-ID detail reads, and query-generation
  snapshots.
- Atomic tracker commands, durable semantic failures, exact receipt replay, and
  concurrency evidence.
- Source-preserving migration with authenticated generations, durable
  `preparing`/`verified`/`adopting`/`discarding` journal phases, and exact
  adopt/discard recovery.
- Real process-exit matrices for migration/promotion, recovery audit and
  discard, tracker mutation, semantic failure, and receipt replay.
- Class C protection across root, lease, database family, control files, and
  staging.
- Bounded pinned diagnostic snapshot with exact raw bytes, counts, model
  identity, and SHA-256 digest.
- Current evidence: 175 host Core Data tests, current complete simulator-plan
  coverage, and strict touched-file Swift format pass.

### Locked architecture decisions

- `DEC-STORE-001`: Core Data selected for the local engine only.
- `DEC-LEGACY-STORE-001`: prerelease store disposable only after typed detection
  and explicit reviewed deletion.
- `DEC-PROTECTION-001`: complete until first user authentication.
- `DEC-LOCAL-THREAT-001`: app sandbox plus exclusive lease; hostile same-container
  process outside scope.

## Work in progress

### Task 5 production factory

The public package-owned factory is implemented with one protected canonical
root, exclusive preflight/install lease, shared lease retained by an active
stack, durable first-install attempt, exact legacy-family review/deletion,
authenticated generation reopen, explicit V1 migration, migration/generation
recovery, and protected-data retry.

The remaining Task 5 work is persistence-neutral phase/action mapping in Feature,
thin-app adaptation from `CoreDataTrackerCandidatePreparation`, and truthful
recovery UI journeys. The partial state remains safe because app composition has
not switched from SwiftData yet.

### Documentation and design evidence

The approved visual direction, Figma workbench, comparator captures, and runtime
Pile snapshots remain dated evidence. Present-mode traversal and many failure
states are incomplete; none is runtime or release proof.

The 2026-07-17 read-only runtime audit was independently checked against cited
source. Verified shipped behavior includes exactly three roots, native
`TabView`/`NavigationStack`/`NavigationSplitView`, compact/split adaptation, and
semantic/system styling. Verified gaps, assigned to their owning tasks, are:

- `ShellRouteView` still renders placeholders for list, item, tracking session,
  Logbook detail, Data Management, and Settings routes;
- `TrackerDestinationView.showsLibraryToolbarAction` exposes Add Item while the
  store is loading or failed rather than only when ready;
- `splitHomeSelectionBinding` always reads `nil`, so expanded Library selection
  cannot remain visibly selected;
- Pile “Review” and issue “Refresh” actions lack an explicit 44-point minimum
  target;
- Reduce Motion currently controls route transitions, but broader motion and
  focus restoration require runtime/device evidence.

Open owner choices are deliberately unresolved rather than guessed:

1. **Root sidebar coexistence:** when the system root sidebar is visible, either
   collapse Library's destination source column or retain both with an explicitly
   approved four-column layout. Recommendation: collapse the destination source
   column to avoid duplicate navigation hierarchy and width pressure.
2. **K02A selected field type:** either keep the large lime full-width selection
   as a documented bounded exception or replace it with native selected-row
   treatment. Recommendation: use the native selected/checkmark treatment; it
   matches the locked Apple-native direction and keeps lime as action/emphasis.
3. **Copper Sky rights record:** the current raster visibly contains a helmeted
   human pilot, contrary to the old ledger. The ledger is corrected to require
   owner re-review before final-rights approval.

Resolved bootstrap boundary: `DEC-FIRST-INSTALL-001` requires the ownership and
private-iCloud disclosure first, then a dedicated versioned, atomically replaced,
complete-until-first-authentication protected receipt outside the canonical
store root, then store preparation. Categories, migration import, and first
capture are optional post-install setup. The receipt contains no secrets or
library draft data.

The coordinated onboarding/launch/App Store-preview implementation brief remains
unverified because the bounded delegation failed during result serialization.
No duration, export size, runtime asset, or App Store claim from that failed task
is accepted.

## Not started

Required release-one production work not yet implemented:

- Task 5 app composition, persistence-neutral bootstrap, and recovery UI;
- Task 6 Release graph cleanup;
- Task 6A production identity/schema/private-cloud topology freeze;
- production Pile, Todo, Collection, Smart List, groups, capture placement, and
  duplicate review;
- full progress, completion, abandonment, reopening, repeats, TV tracking,
  correction-aware Logbook, notes, ratings, companions, and statistics;
- export, encrypted backup, restore, Trash, permanent deletion, and device erase;
- default-on-after-disclosure private iCloud through explicit `CKSyncEngine`;
- privacy manifest, CI, Release archive, signing, TestFlight, App Store metadata,
  physical-device accessibility/security, and iOS 26 evidence.

## Changed-file ledger

The Git state column records the original pre-reconstruction state. Grouping is
used only where every path has the same role and caution.

| Path | Pre-edit Git state | Role in the work | Verified current behavior | Remaining work | Evidence | Risk or caution |
| --- | --- | --- | --- | --- | --- | --- |
| `AGENTS.md` | clean | Hermes startup context | Points to this handoff and plan | Maintain pointer until active goal completes | file review | Documentation-pass change |
| `docs/agent-handoff.md` | absent | Canonical live state | Contains exact resume contract | Update after every material session | unique-title check | Do not create a competing handoff |
| `README.md`; `Documentation/Architecture.md`; `Documentation/Product/{00-scope-and-decisions,README}.md`; active plan | modified or untracked | Current product, architecture, plan, and status truth | Records Core Data selection and separate Gate B/Gate C | Resolve remaining owner decisions | source review | Current reconciliation edits these files |
| Other modified Product/plan documents | modified or untracked | Normative/historical product and design contracts | Preserve private-only release-one direction | Update only when shipped behavior changes | repository inventory | Large pre-existing edits; avoid broad rewrites |
| `.gitignore` | modified | Repository hygiene | One pre-existing rule change | Review before staging | diff inventory | Do not discard |
| `.superpowers/sdd/{figma-task-2-report,figma-task-3-report,progress}.md` | deleted | Prior scratch/status | Absent | Preserve deletion pending owner review | Git status | Historical context remains in Git only |
| `.xcodebuildmcp/config.yaml` | modified | Local test defaults | Resolves workspace, scheme, iPhone simulator, DerivedData | Keep credentials out | `session_show_defaults` | Machine-local path requires staging review |
| `Documentation/Research/Competitor-Audit-2026-07-15/**` | 392 untracked files | Sofa/Listy/Figma evidence | Dated corpus exists | Do not rescrape without new need | untracked inventory | Preserve provenance/privacy |
| `Documentation/Research/Runtime-Audit-2026-07-16/**` | 5 untracked files | Runtime Pile evidence | Dated screenshots and limits exist | Not current full QA | untracked inventory | Preserve |
| `DesignSources/**`; `DownTimed/Assets.xcassets/**` | untracked/modified | Asset provenance and original artwork | App assets compile in prior workspace run | Review rights and final icon | source review | Asset presence is not release approval |
| `DownTimed.xcodeproj/project.pbxproj`; `DownTimed/DownTimed.xctestplan`; `DownTimed/DownTimedApp.swift`; `DownTimed/AppComposition.swift` | modified/untracked | App composition and test graph | App still opens SwiftData; test plan includes package/UI targets | Task 5 Core Data composition and Task 6 TestSupport removal | source/project review | Release graph contradicts target architecture |
| `DownTimedPackage/Package.swift` | modified | Package topology | Declares Domain, Application, Feature, SwiftData, Core Data, TestSupport and tests | Preserve directed dependencies | 543-test package run | App target links wrong products |
| `DownTimedPackage/Sources/DownTimedApplication/**`; tests | modified/untracked | Tracker, capture, pagination, Pile contracts | Current prototype contracts pass | Add production repositories after Gate C | package tests | Contract changes affect schema |
| `DownTimedPackage/Sources/DownTimedDomain/**`; tests | modified/untracked | Stable IDs and domain invariants | Current domain suite passes | Freeze production identity in Task 6A | package tests | Identity changes require migration |
| `DownTimedPackage/Sources/DownTimedFeature/**`; tests | modified/untracked/deleted | SwiftUI shell, Library/Pile/tracker state and routes | Three roots and prototype journeys exist | Wire production bootstrap/data; replace placeholders | package and historical workspace tests | Pile is fixture-only |
| `DownTimedPackage/Sources/DownTimedStore/**`; tests | untracked | Failed SwiftData comparison | Adapter tests pass its bounded behavior | No schema expansion | 543-test package run | Not production engine |
| `DownTimedPackage/Sources/DownTimedCoreDataStore/**` | 25 untracked paths at original handoff; now 26 Swift files plus 4 resources | Selected Core Data engine and package factory | 175 host tests and complete workspace plan pass | Task 5 app mapping; later final schema | focused/package/workspace runs | Entire package remains untracked |
| `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/**` | 12 untracked files at original handoff; now 17 | Engine, factory, migration/recovery/protection/crash/concurrency evidence | Current host/workspace gates green | Add app bootstrap/UI contracts next | focused/package/workspace runs | macOS-only crash suites require host tests |
| `DownTimedPackage/Sources/DownTimedTestSupport/**`; related tests | modified/untracked | Deterministic fixtures | Prototype/UI fixtures work | Remove from Release graph without losing tests | source/project review | Must not become production dependency |
| `DownTimedUITests/DownTimedUITests.swift` | modified | End-to-end simulator journeys | Current six-journey run passed | Production recovery, full iPad/appearance matrix, iOS 26 | current workspace result | Existing journeys do not cover recovery states |

Implementation files changed during the bounded evidence expansion:

- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataGenerationMigrator.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataTrackerStore.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataDirectoryLease.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataFileProtection.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataSQLiteStoreFamily.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataStoreStack.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/DurableControlFile.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataCandidateSnapshotReader.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataMigrationAttempt.swift`
- `DownTimedPackage/Sources/DownTimedCoreDataStore/CoreDataGenerationRecovery.swift`
- `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataSubprocessCrashTests.swift`
- `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataTrackerSubprocessCrashTests.swift`
- `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataFileProtectionTests.swift`
- `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataCandidateSnapshotTests.swift`
- `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/CoreDataGenerationRecoverySubprocessCrashTests.swift`

The current decision-reconciliation phase altered documentation only. An invalid
unverified migration-measurement test created by a delegated task was removed
before reconciliation; it is not part of the implementation or evidence.

## Relevant architecture and data flow

### Current application path

```text
DownTimedApp
  -> AppBootstrap
  -> AppComposition.makeEnvironment
  -> SwiftDataTrackerStore.open
  -> AppEnvironment
  -> ContentView / RootScene / AdaptiveRootView
  -> TrackerFeatureStore
  -> TrackerServicing
```

Production Pile data is absent. Debug fixtures supply deterministic Pile/query
services for current UI tests.

### Selected Core Data engine path

```text
checked-in V1/V2 model + mapping
  -> CoreDataGenerationMigrator
  -> attempt-owned staging + audit + fingerprint
  -> durable preparing / verified / adopting journal
  -> descriptor-bound promotion
  -> StoreBindingManifest active-generation switch
  -> CoreDataGenerationResolver
  -> CoreDataTrackerStore / projection repository
```

Normal active opens retain a shared directory lease. Migration and recovery hold
an exclusive lease. Pending attempts block normal opening. Recovery adopts or
discards only exact authenticated stores; replacements and unknown files fail
closed.

### Implemented package factory path

```text
CoreDataTrackerCandidateFactory.prepare
  -> canonical protected root
  -> exclusive lease
  -> exact legacy / unknown / attempt / manifest preflight
  -> typed bootstrap state
  -> durable first install OR reviewed recovery action
  -> active stack retaining shared lease
  -> AppEnvironment
```

`CoreDataTrackerCandidateFactory`, `prepare(configuration:)`, its durable
first-install attempt, and the focused contract tests are implemented. This path
is package evidence only until the thin app target maps every preparation result
into persistence-neutral application/feature state.

### Current error paths

- SwiftData open failure becomes redacted `RootPhase.failed` on the current app
  path.
- Core Data migration/recovery/protected/legacy states are typed in the package
  but are not composed into persistence-neutral app phases or truthful UI.
- `.updateProgress`, `.editLogEvent`, list, Settings, and Data Management routes
  remain placeholders or incomplete shells.

## Decisions and rationale

- **VERIFIED FACT:** Core Data is selected for Gate A only because its current
  executable evidence proves the required local-engine semantics.
- **VERIFIED FACT:** current Core Data V2 is not the production schema.
- **VERIFIED FACT:** SwiftData failed; direct SQLite is conditional fallback, not
  a parallel implementation.
- **VERIFIED FACT:** the exact prerelease store is disposable only after explicit
  reviewed deletion. Review is required even though data is test-only.
- **VERIFIED FACT:** Class C and the app-sandbox threat boundary are locked.
- **VERIFIED FACT:** explicit private `CKSyncEngine` remains the approved future
  delivery topology; managed SwiftData/CloudKit is rejected.
- **VERIFIED FACT:** Release must not link `DownTimedTestSupport`.
- **VERIFIED FACT:** root navigation remains Library, Enjoying, and Logbook.
- **OPEN UNKNOWN:** deletion recovery strictness, portable backup protection,
  cross-account seed import, erase recovery/device control, localization,
  supported orientations, signing team, and App Store inputs remain unresolved.

## Invariants and constraints

- Native Swift/SwiftUI only. No JavaScript runtime or generated project system.
- iPhone and iPad, minimum iOS/iPadOS 26.0.
- Thin app target; persistence records never enter views.
- System typography, semantic colors, native controls, and lime `#C6FF24` as the
  only non-neutral interface tint.
- No Player, Planner, CloudKit, App Group, extension, or entitlement without its
  explicit architecture gate.
- Stable domain IDs are independent of Core Data object IDs.
- One active tracking session per item; commands and receipts are idempotent.
- Migration never overwrites unknown data or treats unreadable/protected data as
  empty.
- Legacy review never mutates data until explicit confirmation.
- User edits remain authoritative over provider metadata.
- Pile/list membership is placement, not lifecycle.
- No secret, credential, private database, cache, DerivedData, result bundle, or
  local signing state belongs in tracked source.
- Use TDD and run host package plus XcodeBuildMCP workspace evidence.
- Preserve all pre-existing dirty/untracked work. Never reset, clean, stash,
  restore, or blanket-stage.

## Documentation impact

| Document | Result |
| --- | --- |
| `AGENTS.md` | Already points to the sole handoff and active plan; unchanged in this reconciliation. |
| `README.md` | Updated stale “Core Data unselected” release status. |
| `docs/agent-handoff.md` | Reconciled as the sole canonical live handoff. |
| Active plan | Tasks 4B/4C completed, Task 5 made first, Task 6A added, Task 9 split. |
| `Documentation/Architecture.md` | Records selected engine, four recovery phases, factory boundary, and separate schema/cloud gate. |
| `Documentation/Product/00-scope-and-decisions.md` | Resolves engine and legacy-store decisions without freezing schema. |
| `Documentation/Product/README.md` | Updates locked boundary and legacy policy. |
| Other Product/Figma/research documents | Reviewed by inventory; unchanged because they are normative future or dated evidence rather than current engine status. |

## Verification ledger

| Timestamp | Command | Working directory | Result | Exit code | Meaning | Follow-up |
| --- | --- | --- | --- | ---: | --- | --- |
| `2026-07-17T00:38:56+04:00` | XcodeBuildMCP `swift_package_test({packagePath:"DownTimedPackage", filter:"DownTimedCoreDataStoreTests", parallel:false})` | `.` | PASS | 0 | 163 passed, 0 failed, 0 skipped, including macOS process-exit matrices | Rerun after Task 5 changes |
| `2026-07-17T00:39:39+04:00` | XcodeBuildMCP `swift_package_test({packagePath:"DownTimedPackage", parallel:false})` | `.` | PASS | 0 | 531 passed, 0 failed, 0 skipped | Rerun after Task 5 changes |
| `2026-07-16T23:50:00+04:00` | `xcrun swift-format lint --strict --recursive DownTimedPackage/Sources/DownTimedCoreDataStore DownTimedPackage/Tests/DownTimedCoreDataStoreTests` | `.` | PASS | 0 | Selected-engine source/test subtree is format-clean | Rerun after Task 5 changes |
| `2026-07-17T00:22:36+04:00` | branch/HEAD/upstream/worktree/log/diff/untracked snapshot commands | `.` | PASS with expected unavailable refs | mixed | Branch/HEAD unchanged; no upstream or `origin/HEAD`; dirty tree preserved | Recompute before ending |
| `2026-07-17T00:23:00+04:00` | XcodeBuildMCP `test_sim({progress:false})` | `.` | BLOCKED | tool timeout | Current complete workspace call exceeded 300 seconds; no pass/fail result returned | Diagnose/rerun before claiming current workspace green |
| `2026-07-17T00:29:23+04:00` | XcodeBuildMCP `test_sim({progress:false, extraArgs:["-only-testing:DownTimedCoreDataStoreTests"]})` | `.` | PASS | 0 | 149 passed, 0 failed, 0 skipped on iPhone 17 Pro, iOS 27 | Host remains required for macOS-only crash tests |
| `2026-07-17T00:30:00+04:00` | `git diff --check` | `.` | PASS | 0 | No whitespace error in tracked diff at audit point | Rerun after documentation edits |
| `2026-07-17T00:35:00+04:00` | personal-path, template-marker, relative-link, unique-handoff, and stale-claim checks over the reconciled documents | `.` | PASS | 0 or expected no-match 1 | Seven document link sets resolve; exactly one canonical handoff; no personal path, template marker, or stale selection phrase | None |
| `2026-07-17T00:38:36+04:00` | `markdownlint-cli2 '**/*.md'` | `.` | FAIL | 1 | Unconfigured default reports 4,300 findings across 54 files | Establish a separate Markdown policy; do not hide or broad-reformat here |
| `2026-07-17T00:41:08+04:00` | final branch/HEAD/status/ahead/merge-base/diff/untracked snapshot plus `git diff --check` | `.` | PASS | 0 | Branch/HEAD unchanged; 42 modified, 5 deleted, 523 untracked, 0 staged; 4 ahead/0 behind; no whitespace errors | Preserve tree and compare before resuming |
| `2026-07-17 current session` | `swift test --package-path DownTimedPackage --filter DownTimedCoreDataStoreTests --no-parallel` | `.` | PASS | 0 | 175 passed, 0 failed, 0 skipped, including the deterministic split-read concurrency regression | Rerun after persistence changes |
| `2026-07-17 current session` | XcodeBuildMCP `swift-package test --package-path DownTimedPackage --parallel false` | `.` | PASS | 0 | 543 passed, 0 failed, 0 skipped; no diagnostics | Rerun after package changes |
| `2026-07-17T18:44:03+04:00` | Native XcodeBuildMCP `test_sim({progress:true, extraArgs:["-parallel-testing-enabled","NO"]})` | `.` | PASS | 0 | 535 passed, 0 failed, 0 skipped on iPhone 17 Pro; all six UI journeys passed; no diagnostics; result bundle retained by XcodeBuildMCP | Keep serialized until Xcode 27 runner instability is separately resolved |
| `2026-07-17T18:48:10+04:00` | branch/HEAD/status plus `git diff --check` | `.` | PASS | 0 | Branch/HEAD unchanged; 48 modified, 76 untracked, 0 staged; no whitespace errors before final documentation edits | Rerun after final edits |

Historical 509-pass and timeout rows remain provenance only. The current
serialized 535-pass run supersedes them for workspace status.

## Known failures and blockers

### Selected engine not production-composed

- Symptom: `AppComposition.makeEnvironment` still opens
  `SwiftDataTrackerStore`; the public package factory is not adapted into
  persistence-neutral app state.
- Reproduction: `rg -n "SwiftDataTrackerStore|DownTimedCoreDataStore" DownTimed/AppComposition.swift DownTimed.xcodeproj/project.pbxproj`.
- Ownership: Task 5.
- Predates current documentation reconciliation: yes.
- Evidence needed: bootstrap-state contract tests, thin-app mapping, and recovery
  UI journeys.
- Next safe diagnostic: the exact BootstrapTests RED named in the active plan.

### Legacy prerelease review is package-only

- Symptom: `DownTimedLocal.store` detection, byte-preserving review,
  cancellation, identity-bound deletion, and separate first install exist in the
  package, but the running app has no review screen or destructive confirmation.
- Ownership: Task 5.
- Predates current documentation reconciliation: yes.
- Evidence needed: persistence-neutral phase/action mapping and UI tests that use
  only temporary fixture roots. Never inspect or delete a real store.

### Release links TestSupport

- Symptom: `DownTimedTestSupport` remains an app product dependency in all
  configurations.
- Reproduction: `rg -n "DownTimedTestSupport" DownTimed.xcodeproj/project.pbxproj`.
- Ownership: Task 6.
- Evidence needed: replacement deterministic seam and Release graph test.

### Gate C product and topology decisions

- Symptom: identity/provenance, deletion, backup/restore, erase/device fencing,
  outbox/tombstones, and exact `CKSyncEngine` topology are not frozen.
- Ownership: owner policy plus Task 6A architecture/testing.
- Evidence needed: explicit decisions and executable local/cloud contracts.
- Next safe diagnostic: resolve deletion recovery strictness first; no schema
  change or CloudKit capability is authorized.

### Xcode 27 test-runner serialization

- Symptom: a default all-target run intermittently crashed inside Swift Testing's
  `Runner._applyScopingTraits`; the affected 67-test target passed in isolation.
- Reproduction status: nondeterministic. The complete plan is deterministic and
  green with `-parallel-testing-enabled NO`.
- Ownership: test tooling until a product assertion or source crash is observed.
- Evidence needed: retain serialized CI now; investigate runner updates or a
  minimal framework reproducer separately rather than weakening tests.

### Physical/minimum/release evidence

- Only iOS 27 simulators exist; iOS 26 remains unverified.
- Physical-device before-first-unlock/relock Class C behavior remains unverified.
- No verified privacy manifest, effective certificate/profile match, archive,
  TestFlight, or App Store evidence exists. A team setting is present but is not
  archive-signing proof.
- These predate this reconciliation and belong to Task 10 after production
  workflows are complete.

### Documentation lint policy

- The repository has no Markdown configuration. `markdownlint-cli2 '**/*.md'`
  reports 4,300 findings across 54 files, dominated by inherited line-length,
  table-style, duplicate-heading, and list-spacing findings.
- This is a real failing check, not a reason to broad-reformat unrelated product
  documents during feature work.
- Establish a separate repository Markdown policy before treating default
  `markdownlint-cli2` as a release gate.

## Environment and prerequisites

- Xcode 27.0, build `27A5218g`.
- Apple Swift 6.4; package tools version 6.2; Swift language mode 6.
- Minimum target: iOS/iPadOS 26.0.
- XcodeBuildMCP defaults: `DownTimed.xcworkspace`, `DownTimed-CI`, iPhone 17 Pro,
  iOS 27.0.
- Available simulators: 11, all iOS 27.0; iPad Pro 13-inch is available.
- `xcrun swift-format` and `markdownlint-cli2` are installed.
- Signing identity/profile resolution remains unverified. No credential or secret
  value is required or recorded here.

## Exact next actions

1. **Task 5, bootstrap-state RED.** Add the persistence-neutral focused contract
   in `BootstrapTests.swift`. Keep first install, legacy review,
   protected-data retry, migration required/recovery, generation recovery,
   ready, and redacted failure distinct; Feature must not import Core Data.
2. **Task 5, thin-app adapter.** Map
   `CoreDataTrackerCandidatePreparation` in `AppComposition`; replace the current
   SwiftData open only after every state has one truthful action and the ready
   environment retains the shared lease.
3. **Task 5, recovery UI.** Add focused feature tests and UI journeys for review,
   retry, recovery, cancellation, destructive confirmation, VoiceOver focus, and
   redacted failure.
4. **Task 6, Release graph.** Add the dependency assertion, replace the UI-test
   fixture seam, remove `DownTimedTestSupport` from Release, and rerun UI tests.
5. **Task 6A.** Resolve owner policy questions and prove the final schema/cloud
   topology before Task 7.
6. After every bounded step, run strict format, Core Data host target, full
   package, affected simulator target, complete workspace plan, and
   `git diff --check`; update this handoff and plan. Do not commit without new
   explicit authority.

## Do not redo

- Do not reopen SwiftData selection without materially new framework evidence.
- Do not prototype direct SQLite in parallel; it is conditional fallback only.
- Do not rewrite Core Data generation, lease, fingerprint, migration, recovery,
  protection, or snapshot mechanisms without a failing invariant.
- Do not treat current V2 as the production schema.
- Do not repeat Sofa/Listy/Figma scraping; the dated corpus exists.
- Do not delete, migrate, or open a real `DownTimedLocal.store` during factory
  tests.
- Do not add CloudKit, App Groups, extensions, Player, Planner, or entitlements
  before their gates.
- Do not remove TestSupport linkage until a deterministic replacement seam is
  tested.

## Deferred or out of scope

- Player, Planner, Trips, Reader, Foundation Models/Ask DownTimed, advanced
  Ingredients, component ratings, Mac, and expanded provider integrations.
- Public/social/community/account behavior and live synchronized list sharing.
- Per-list Face ID, permanently excluded.
- Widgets and Share extensions beyond release one.
- Cosmetic/supporter purchases until functional release-one behavior is complete.

## Open questions

1. **Permanent deletion recovery strictness.** Product 00 specifies 30-day Trash
   and reviewed permanent deletion but does not decide whether a verified
   recovery point outside the deletion scope is mandatory. This affects schema,
   backup, and erase copy. Owner answer required; no default will be assumed.
2. **Portable backup protection.** Password-encrypted portable archive,
   Apple-account-bound encryption, or explicit-warning unencrypted archive is
   unresolved. Ordinary export and restorable backup remain distinct.
3. **Cross-account import.** Decide whether to reject all cross-account restore
   or permit a separately named reviewed seed-as-new-account import.
4. **Device/cloud erase policy.** Recovery point, local quarantine, control
   barrier, device registration/retirement, takeover, and retention rules remain
   open and require both owner policy and CloudKit proof.
5. **Localization and orientations.** Launch language remains open. Current
   orientation build settings exist while architecture copy still calls the
   policy unresolved; reconcile before release.
6. **Release inputs.** Signing team, privacy responses, App Store metadata, and
   TestFlight access require owner input later.

## Recovery and rollback

- Never reset, clean, stash, restore, or blanket-checkout this worktree.
- Compare branch, HEAD, and status first.
- If a new step fails, remove only artifacts created by that step with a targeted
  patch after proving they were absent from the baseline.
- Preserve authenticated generations, manifests, journals, and recovery evidence;
  never delete an unfamiliar store family or create an empty substitute.
- If documentation becomes stale, reconcile this file and the active plan before
  coding instead of creating another status document.

## Handoff maintenance protocol

Every future working session must:

1. compare branch, HEAD, and status with this snapshot;
2. update this handoff before coding when they differ materially;
3. update task status only after current verification;
4. append real verification results, including failures and blocked commands;
5. change the first exact next action before ending;
6. keep the project-context pointer concise; and
7. remove or archive the active-work pointer when the goal is complete.
