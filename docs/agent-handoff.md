# Agent Handoff

## Handoff metadata

- Source-of-truth revision: `foundation-r2`
- Last reconciled: `2026-07-18T22:46:20+04:00`
- Handoff status: **PARTIAL**. Tasks 5 and 6 are functionally complete. The
  production app composes the Core Data bootstrap, recovery UI is executable,
  TestSupport is isolated to a nonshipping host, and the Release manifest is
  bundled. The current functional sanity increment also fixes regular-width
  Library navigation, removes fake unfinished-workflow sheets, isolates sample
  artwork from Release, proves production Core Data mutations across two
  reopens, and adds a fixture-free shipping-composition UI journey that passes
  on iPhone and iPad. An unsigned generic-device Release archive also passes
  local validation. A schema-free metadata resolver now executes the locked
  provider-neutral field precedence while retaining exact winning provenance;
  it makes no provider, schema, CloudKit, or entitlement choice. An Apple-source
  audit confirms that entitlement-free `CKSyncEngine` execution would not prove
  real topology. A reviewed 308-key base-English package catalog now exposes
  308 generated resource symbols across 337 production call sites and passes
  exact source/catalog, plural, dynamic-template, locale-presentation, compiler,
  long-pseudolocalization, RTL, package, and device-family gates. A DEBUG-only
  post-format long-string
  harness avoids Xcode 27's malformed native `.stringsdict` pseudolocalization,
  and the UI-test launcher now resets normal text size and LTR direction for
  every ordinary journey while isolating forced RTL to its dedicated journey.
  Shipping code has no layout-direction override and remains locale-driven.
  Accessibility-size root tabs preserve full accessibility names while
  avoiding regular-width pager overlap. The launch-language set remains
  unresolved. A schema-independent SwiftUI performance preflight also removes
  per-row `DateFormatter` construction from Logbook occurrence rendering and
  preserves date-only civil days under hostile calendar/time-zone environments;
  a second schema-independent preflight retains one exact snapshot-and-locale
  Library search index per scene, pre-normalizes its haystacks, preserves query
  state across adaptive composition changes, and fixes Turkish dotted-I and
  full-width matching without changing typed route identity or first-wins
  ordering. Optimized 500-row production queries now measure 1.025 to 1.188 ms
  median versus the former 3.263 ms rebuild path. Representative device
  profiling remains open. Persisted English presentation values also require
  semantic schema/projection replacement during Task 6A. Five always-applicable
  Task 6A owner decisions still block Tasks 7 through 9 and publication.
  Provisioned topology proof blocks the retained private-iCloud path. A final
  current-tree audit of all 55
  Markdown documents plus source/tests confirms nine functional V1 blockers;
  the repository remains a tested foundation, not a complete release. A
  current-run product UI audit now also confirms that the zoom/RTL symptoms sit
  inside a larger structural design problem: conflicting adaptive navigation,
  underused iPad space, incomplete capture and detail workflows, inconsistent
  root composition, and weak lime-on-light selection contrast. Apple-framework
  and awesome-ios audits are recorded in
  `Documentation/Design/Audits/2026-07-18/README.md`. Three corrected landscape
  iPad directions at `1194 x 834` are visible in the owner conversation;
  portrait-first concepts are superseded and structural UI implementation is
  paused for the owner's numbered selection.
- Repository: `.`
- Current branch: `codex/downtimed-v1-release`
- Current HEAD: `b4966e48e6d4194a7554c4e2c21478ffc78669f8`
- Upstream: the current branch has no configured tracking branch.
- Default base: local `origin/main` at
  `b4966e48e6d4194a7554c4e2c21478ffc78669f8`; HEAD is 0 commits ahead and 0
  behind. `origin/HEAD` resolves to `origin/main`.
- Worktree: 99 tracked status entries, including 8 tracked deletions, plus 32
  untracked paths and 9 staged entries, at the
  reconciliation snapshot. All belong to the active implementation increment;
  preserve them without reset, clean, stash, or blanket staging.
- Canonical active plan:
  [`Documentation/Plans/2026-07-15-approved-release-one-foundation.md`](../Documentation/Plans/2026-07-15-approved-release-one-foundation.md)
- Related issue or pull request: the configured GitHub connector found no open
  pull request and no open issue. Local `gh` authentication is invalid, so the
  connector result is the current read-only authority.
- Reconstructed-objective confidence: **high** for the selected local engine,
  package-factory state, Task 6A next action, and release-one order; **medium**
  for Gate C policies that still require owner decisions and executable CloudKit
  evidence.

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

4. Preserve the current XcodeBuildMCP baseline: all 687 package tests pass. The
   complete iPad workspace gate passes 663 logical tests, 0 failed and 0
   skipped. The current iPhone non-UI gate passes 644 tests; the focused
   `testManualCaptureCanBecomeEnjoyingAndAQuickLog` UI journey has one current
   failure and remains open. An isolated accessibility-XXXL iPad capture run
   produced screenshots, then the tool timed out after its test runners exited;
   exact stale `xcodebuild` PID 53512 was terminated and its result bundle was
   preserved. The visible production iPad profile was restored and verified in
   normal LTR at default text size. All simulator runs remain serialized.
5. Read the current product/design audit and preserve the owner's new landscape-
   first iPad constraint. Do not implement structural UI until the owner selects
   one of the three corrected landscape directions or requests a refinement.
6. Execute the owner-authorized nonshipping development-container proof with
   approved bundle `app.bizarre.downtimed.cloudspike` and container
   `iCloud.app.bizarre.downtimed.cloudspike`. Follow Product 00's
   schema-gate order: bounded private-CloudKit topology, category identity edge
   cases, category metadata behavior, then the five always-applicable Task 6A
   policy bundles plus the cloud-only axis, barrier, and registry decisions. No
   production schema or entitlement change precedes the ordered proof.
7. Start Task 7 only after every Task 6A gate checks in the production model and
   mapping.
8. Before publication evidence, install an App Store accepted Xcode release and
   iOS 26 runtime. The current machine has only Xcode 27 beta 3 and iOS 27
   simulators; Apple currently accepts that beta for TestFlight testing, not App
   Store submission.

## Mission and definition of done

### Verified mission

Deliver a private, local-first, Apple-native iPhone and iPad release whose root
navigation is exactly Library, Enjoying, and Logbook. The current foundation
increment must compose the selected Core Data engine through one production
generation-bound factory, remove TestSupport from Release, then freeze the
production schema/private-cloud topology before feature expansion.

iOS and iPadOS 27 are the primary experience targets; iOS and iPadOS 26 remain
the complete deployment baseline. The product requires no developer-operated
server or separately paid runtime service. Appwrite, Supabase, and self-hosted
backend infrastructure are excluded; optional private iCloud remains the only
open V1 cloud branch because Apple operates it and the local store stays
canonical.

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
4. Gate C preserves the locked generic identity/provenance contracts and proves
   their category edge cases, deletion, backup/restore, outbox/tombstones, and
   private-cloud topology before the production schema freezes.
5. Package tests, the complete workspace test plan, iPhone/iPad checks, and
   Release-graph checks pass with current recorded evidence.
6. This handoff and plan name the next bounded release-one scope instead of
   claiming publication readiness.

### Not yet proven release completion

The repository is not a publishable V1. Production Pile/lists, full tracking and
Logbook workflows, local data management, private iCloud, minimum-iOS-26
evidence, physical-device Class C behavior, distribution signing, TestFlight,
App Store metadata, an App Store accepted non-beta toolchain, and complete
accessibility/performance matrices remain incomplete or blocked. The current
privacy manifest is implemented and bundled. The current generic-device archive
is unsigned and is not submission proof.

## Source-of-truth order

1. [`AGENTS.md`](../AGENTS.md), repository constraints and resume pointer.
2. [`Documentation/Product/00-scope-and-decisions.md`](../Documentation/Product/00-scope-and-decisions.md), locked and open decisions.
3. [`Documentation/Architecture.md`](../Documentation/Architecture.md), layer,
   persistence, privacy, and release boundaries, plus remaining normative Product
   and domain documents indexed by
   [`Documentation/Product/README.md`](../Documentation/Product/README.md).
4. Apple's current HIG and installed SDK behavior for native platform semantics.
5. `DownTimed/`, `DownTimedPackage/Sources/`, verified SwiftUI runtime behavior,
   and executable tests for current implementation and release truth.
6. The [active plan](../Documentation/Plans/2026-07-15-approved-release-one-foundation.md), ordered execution state.
7. This handoff, current repository snapshot and verification state.
8. Figma and comparator ledgers as downstream brainstorming/alignment evidence,
   never implementation or release authority.
9. GitHub issue/pull-request state when available through the configured
   read-only connector.

When sources disagree, preserve the stricter architecture or explicit open
decision. Current implementation never becomes silent decision authority.

## Repository snapshot

- Original reconstruction snapshot: `2026-07-16T22:02:07+04:00`.
- One worktree exists on `codex/downtimed-v1-release` at
  `b4966e48e6d4194a7554c4e2c21478ffc78669f8`.
- The current branch has no configured upstream; `origin/HEAD` resolves to
  `origin/main`.
- No staged files existed at the original snapshot or current reconciliation.
- Current implementation state: 60 modified tracked paths, 8 tracked deletions,
  29 untracked paths, and 0 staged paths at the earlier snapshot. The live
  reconciliation has 91 modified/added tracked paths, 8 tracked deletions, 31
  untracked paths, and 9 staged entries. HEAD remains unchanged.

## Current state summary

**VERIFIED FACT:** Core Data is the selected and production-composed local
transactional engine. The last complete package baseline passes 682/682, with
Application 153 and Core Data 215. That unlocked-host run includes the deliberate
Class A file-protection fixture, receipt repair, and every macOS-only process-
exit suite. After final narrow UI edits, Feature passes 185/185; complete package
and workspace reruns remain pending. Last complete iPhone and iPad workspace
non-UI slices pass 622 each. Eight
bootstrap UI journeys pass on both iPhone and iPad, including confirmed
destructive/recovery wiring.

**VERIFIED FACT:** The production target links only `DownTimedFeature` and
`DownTimedCoreDataStore`. SwiftData and TestSupport are isolated to the
nonshipping UI-test host.

**VERIFIED FACT:** A separate Release-derived UI-test target launches the real
shipping composition with no fixture arguments or TestSupport linkage. Its
capture, start, Quick Log, three-root, terminate, relaunch, and persistence
journey passes on the current iPhone code and retains earlier passing iPhone and
iPad evidence.

**VERIFIED FACT:** Class C protection and the app-sandbox/exclusive-lease threat
boundary are locked. Simulator/package tests prove configuration and fail-closed
behavior, not physical iOS keybag enforcement.

**VERIFIED FACT:** Native XcodeBuildMCP covered the complete current
`DownTimed-CI` plan on iPad Pro 13-inch and iPhone 17 Pro: 622 non-UI plus 17 UI
tests, totaling 639 passed on each with no failures, skips, expected failures,
or runtime warnings. Each MCP call reached its fixed 300-second transport limit,
but its one underlying `xcodebuild` continued unchanged. Both final logs ended
`TEST EXECUTE SUCCEEDED`, and both `.xcresult` summaries report `639/639`.
Fixture-free shipping composition passes on the current iPhone code; earlier
preserved-data iPhone and iPad passes remain valid provenance.

## Completed work

### Native tracker foundation

- `DownTimedApp` delegates composition through `AppBootstrap` and `ContentView`.
- `AdaptiveRootView` preserves Library, Enjoying, and Logbook across compact and
  regular layouts.
- `TrackerFeatureStore` supports manual capture, Just Enjoying start, Quick Log,
  Pause, Resume, Cancel Empty, query refresh, retry, and cross-scene invalidation.
- Current affected host evidence: 153 Application tests passed, 0 failed, 0
  skipped, including the metadata resolver and exact-identity owner-resolution
  contracts. The last complete combined host-package baseline passes 682/682.

### Base-English localization foundation

- `DownTimedFeature` owns a reviewed 308-key English string catalog with 13
  plural rule sets and no selected additional launch language. All 308 keys have
  generated resource symbols; 337 production call sites use those symbols.
- Exact source/catalog key, English default, translator comment, and normalized
  dynamic-template parity fail closed in project-structure tests. The catalog
  compiles to `.strings` and `.stringsdict` through `xcstringstool`.
- Explicit-locale coverage proves date order, localized digits, bidirectional
  isolation, full-width years, localized list conjunctions, search keywords,
  and locale-aware casing. A Foundation scan covered all 1,071 available locale
  identifiers with no unsupported Gregorian `yMd` field pattern.
- Shipping localization extraction finds no remaining raw string-key API in
  `DownTimedFeature`; the exact 308-key catalog/generated-symbol contract covers
  every production call site.
- Xcode 27's native `-NSDoubleLocalizedStrings YES` corrupts `.stringsdict`
  selectors before interpolation, exposing tokens such as `%#@value@`. The
  DEBUG-only `-DownTimedUseLongPseudolocalization` harness instead expands the
  already-formatted localized value. Focused tests prove no raw format tokens,
  essential-action clipping, or inaccessible Library-to-Pile path at
  accessibility XXXL on iPhone and iPad.
- RTL journeys prove the leading Add action, semantic root-tab and carousel
  order, progress/chevron behavior, and Library-to-Pile path mirror correctly.
  At accessibility sizes, root tabs render icon-only while retaining full
  accessibility labels and identifiers; this removes the iPad `Next Page`
  overlap without shrinking text.
- The last complete package baseline is 682/682. After final narrow UI edits,
  generated localization parity passes 3/3, localization runtime passes 8/8,
  Feature passes 185/185, and one capture-to-Enjoying UI journey passes. Complete
  post-edit package/workspace reruns remain pending. Last complete workspace
  evidence is 639 tests on each of iPhone and iPad.
  `DEC-LOCALIZATION-001` still requires the owner to
  choose English-only launch or an exact reviewed language set. Application and
  Core Data currently emit or persist English display values (`Added locally`,
  `Not started`, `Quick Log`, `Just Enjoying`, and `Started`). Task 6A must
  replace those with semantic state and localize only at the Feature
  presentation boundary; exact-English mapping and partial caller patches are
  prohibited.

### Functional sanity increment

- Library Add Item appears only for a ready, nonempty snapshot; loading and
  failed states no longer expose a false action.
- Regular-width Library Home uses native links and correctly promotes Pile and
  list routes into their Library sources. Item/data/settings remain stable
  detail selections. Compact and regular route matrices have unit and UI proof.
- Pile Review and Refresh expose at least 44-point touch targets. Pile
  navigation, native search, filter, and sort pass on iPhone and iPad.
- Item, tracking-session, and Logbook-event routes render real read-only detail
  views. Only list, Data Management, and Settings still use `ShellRouteView`.
- `ShellPlaceholderSheet` is removed. Typed `.updateProgress` and
  `.editLogEvent` identities remain for Task 8, but no control presents fake or
  incomplete content.
- A production Core Data smoke test performs capture, close/reopen, start, Quick
  Log, another close/reopen, then verifies exact Library, Enjoying, and Logbook
  identities.
- Four deterministic artwork fixtures moved to `UITestAssets.xcassets`, which is
  excluded from the shipping target and included only in the UI-test host.
  Release `Assets.car` inspection confirms no sample artwork ships.

### Schema-independent performance preflight

- `TrackerLogOccurrenceText` no longer constructs and configures a
  `DateFormatter` for every Logbook row render. Production Logbook projections
  remain bounded at 500 rows, so this removes a verified scaling cost without
  touching the unresolved production schema.
- The replacement retains structured `Date` and `Date.FormatStyle` values.
  Instants use the SwiftUI locale, calendar, and time zone. Date-only events force
  the domain's Gregorian calendar, retain the occurrence-selected time zone, and
  omit time.
- A pure-format test initially passed with `Text(date, format:)`, but an
  `ImageRenderer` regression then proved SwiftUI re-overrode the explicit style:
  a stored `2026-07-12` could render as Buddhist year 2569 or `2026-07-13` under
  `Pacific/Kiritimati`. The final eager `Text(date.formatted(style))` path passes
  full-pixel equality across Gregorian/UTC and Buddhist/Kiritimati environments.
- An isolated optimized Swift 6.4 diagnostic measured fresh-formatter versus
  current formatting at 20.8x to 84.4x improvement across instant/date-only and
  compact/detailed cases. This is synthetic host evidence, not Instruments,
  physical-device, representative-load, p95, memory, energy, or storage proof.
- Scoped Library search no longer rebuilds and refolds its full localized index
  on every nonempty-query body pass. Scene-local presentation state retains the
  query and one synchronous projection keyed by the full `LibraryHomeSnapshot`
  plus full `Locale`; snapshot or locale mismatch rebuilds before any row is
  exposed, so removed routes never remain tappable.
- Searchable haystacks normalize once. Locale-aware lowercase precedes retained
  case, diacritic, and width folding, fixing Turkish `İstanbul`/`istanbul` and
  full-width `ＭＥＤＩＡ`/`media` while preserving Turkish `IĞDIR`/`ığdır`, German
  `Straße`/`strasse`, typed-route identity, traversal order, and first-wins
  deduplication.
- Actual optimized production-model measurement at the 500-row projection bound
  records 1.025 to 1.188 ms median per mixed cache-hit query versus 3.263 ms for
  the former rebuild path. Alternating invalidation plus query measured 3.514 ms
  median; separately allocated value-equal snapshot comparison measured 2.894
  microseconds. These are optimized host diagnostics, not physical-device
  Instruments or p95 evidence.
- Xcode 27's SwiftUI trace template reported simulator Hitches unsupported;
  Time Profiler trace post-processing hung, and `xctrace export --toc` crashed in
  `NSArrayM insertObject:nil`. Task-owned trace processes were terminated and no
  trace is claimed. Task 10's representative device profiling gate stays open.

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
- Current evidence: 215 host Core Data tests, the last complete simulator-plan
  coverage, and strict touched-file Swift format pass.

### Locked architecture decisions

- `DEC-STORE-001`: Core Data selected for the local engine only.
- `DEC-LEGACY-STORE-001`: prerelease store disposable only after typed detection
  and explicit reviewed deletion.
- `DEC-PROTECTION-001`: complete until first user authentication.
- `DEC-LOCAL-THREAT-001`: app sandbox plus exclusive lease; hostile same-container
  process outside scope.

## Work in progress

### Task 6A production schema and private-cloud topology

Tasks 5 and 6 are closed. The receipt-repair and V1 cloud-scope decisions are
also closed: reviewed receipt repair is implemented and private iCloud remains
in V1. Task 6A is blocked on five always-applicable owner decisions: deletion,
backup, restore, erase recovery, and the device-local retention axis. The
retained cloud path additionally requires the device-erase cloud axis, barrier,
registry decisions, and executable topology proof with the approved isolated
identifiers.
Current V2 remains candidate evidence; do not extend it for release-one features.

The decision-independent metadata slice is executable in
`DownTimedApplication`. `resolveMetadataField(_:)` applies the locked per-field
order for active user-authored values, canonical decisions, accepted imports,
preferred provider snapshots, other policy-selected current snapshots, and
one prefiltered local-snapshot fallback covering either an eligible nonexpired
snapshot or a last-known display value. It returns unknown instead of
fabricating a value and retains the exact winning source and opaque provenance,
including whether that fallback is current or last-known. Provider eligibility,
locale/cache policy, and same-tier ranking remain prefiltered inputs. An
independent review caught and removed an invalid intentional-blank assumption:
`UserOverrideCleared` is reset-to-provider, so a cleared override is absent from
the active candidate and the next eligible source wins. Focused tests prove
refresh cannot displace an active user value and reset can reveal provider
metadata. This slice adds no persistence schema, provider choice, CloudKit,
entitlement, or Task 6A completion claim.

The localization audit found schema-bound English presentation state that this
decision-independent slice cannot honestly repair. `CoreDataTrackerWriteRepository`
persists `Added locally`, `Not started`, and `Quick Log`, while
`TrackerProjections` emits `Just Enjoying` and `Started`. Task 6A's production
model and projections must store semantic state and let `DownTimedFeature`
localize it at presentation time. Do not add exact-English mapping, migrate only
some callers, or freeze those display strings into the production schema.

Category/provider decision evidence now lives in
[`2026-07-18-v1-metadata-provider-and-identity-options.md`](../Documentation/Research/2026-07-18-v1-metadata-provider-and-identity-options.md).
It records official-source terms, exact proposed tuples, aliases, split claims,
and decision-ready choices for every V1 category. It selects nothing by itself.

The topology prerequisite audit is also complete. [Apple's `CKSyncEngine`
session](https://developer.apple.com/videos/play/wwdc2023/10188/) requires
CloudKit and Remote notifications capabilities for real integration, and its
[official sample](https://github.com/apple/sample-cloudkit-sync-engine) requires
a valid development container, Developer Program signing, and a real device or
Mac for push behavior. Manual fetch/send can support deterministic tests but
cannot prove scheduling or push. The repository has no CloudKit import,
entitlement, container, sync target, durable outbox, tombstone, or persisted
engine state. A local SDK preflight executed one atomic-by-zone save batch, but
that is API-shape evidence only. Host-keychain verification now finds valid
development signing and a current Xcode-managed wildcard profile, and a generic
iOS automatic-signing build verifies. The isolated bundle
`app.bizarre.downtimed.cloudspike` and container
`iCloud.app.bizarre.downtimed.cloudspike` are approved. A CloudKit-enabled
capability/profile and a physical-device push path remain absent. A mock or
unentitled harness is not accepted topology evidence.

### Documentation and design evidence

Product/domain decisions and Apple platform behavior own visual and interaction
requirements. Verified SwiftUI runtime/tests own implementation and release
truth. Figma workbench and comparator captures remain dated downstream
brainstorming/alignment evidence; incomplete Present-mode traversal neither
blocks nor authorizes conforming native work. Runtime Pile snapshots remain
bounded runtime evidence only and never prove untested flows.

The 2026-07-17 read-only runtime audit was independently checked against cited
source, then its reproducible functional defects were repaired through TDD.
Verified shipped behavior includes exactly three roots, native
`TabView`/`NavigationStack`/`NavigationSplitView`, compact/split adaptation,
ready-only Add Item presentation, working regular-width Home dispatch, real
item/session/log-event detail, and semantic/system styling. Verified gaps,
assigned to their owning tasks, are:

- the user-reachable list route still ends in `ShellRouteView`. Data Management
  and Settings also map there, but no current production UI producer reaches
  them;
- production composition supplies no `PileQuerying`, so Pile truthfully renders
  unavailable outside the isolated UI-test host;
- typed Update Progress and Edit Log destinations have no reachable control or
  implementation. Fake placeholder presentation has been removed;
- Reduce Motion controls route transitions, but broader motion and focus
  restoration require runtime/device evidence.

Open owner choices are deliberately unresolved rather than guessed:

1. **Root sidebar coexistence:** when the system root sidebar is visible, either
   collapse Library's destination source column or retain both with an explicitly
   approved four-column layout. Recommendation: collapse the destination source
   column to avoid duplicate navigation hierarchy and width pressure.
2. **K02A selected field type:** either keep the large lime full-width selection
   as a documented bounded exception or replace it with native selected-row
   treatment. Recommendation: use the native selected/checkmark treatment; it
   matches the locked Apple-native direction and keeps lime as action/emphasis.
3. **Test-fixture artwork provenance:** Copper Sky and the other deterministic
   samples no longer ship in Release. They remain test-host fixtures, so their
   provenance still needs review before any future production reuse, but they
   are no longer a production-release asset blocker.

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

- Task 6A production identity/schema/private-cloud topology freeze;
- production Pile, Todo, Collection, Smart List, groups, capture placement, and
  duplicate review;
- full progress, completion, abandonment, reopening, repeats, TV tracking,
  correction-aware Logbook, notes, ratings, companions, and statistics;
- export, an owner-approved protected portable/restorable backup, restore,
  Trash, permanent deletion, and device erase;
- default-on-after-disclosure private iCloud through explicit `CKSyncEngine`;
- CI publication, signed Release export, TestFlight, App Store metadata,
  physical-device accessibility/protection, and iOS 26 evidence.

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
| `DesignSources/**`; `DownTimed/{Assets,UITestAssets}.xcassets/**` | untracked/modified/deleted | Asset provenance and test-host artwork | Sample artwork is excluded from shipping `Assets.car` and available to the UI-test host; the asset ledger now names the moved nonshipping paths | Review any artwork proposed for production reuse | Release/UI-host `assetutil` inspection, hash verification, and structure tests | Test fixture presence is not production-rights approval |
| `DownTimed.xcodeproj/project.pbxproj`; `Config/ShippingUITest*.xcconfig`; shared schemes; test plans; `DownTimed/DownTimedApp.swift`; `DownTimed/AppComposition.swift` | modified/untracked | App composition and test graph | Production uses Core Data; fixture tests use an isolated nonshipping host; a Release-derived shipping target tests the real production composition with no launch arguments or fixture linkage | Preserve exact graph through Task 6A | structure tests, Release archive, workspace, shipping UI journeys | Simulator bypasses only its inconsistent protected-data preflight; the device archive compiles the live UIKit branch |
| `DownTimed/PrivacyInfo.xcprivacy` | untracked | App Store privacy-manifest resource | Bundled Release manifest declares local file metadata reason `C617.1`; no current collection/tracking | Re-audit final binary before archive | plist lint, structure test, built-bundle inspection | Final runtime additions may require updates |
| `DownTimedPackage/Package.swift` | modified | Package topology | Declares Domain, Application, Feature, SwiftData comparison, Core Data, TestSupport, release validation, localization resources, and tests | Preserve directed dependencies | last complete 682-test package plus 153-test Application and 622-test simulator slices; post-edit Feature 185/185 | Only approved products link to production; complete post-edit package/workspace reruns pending |
| `DownTimedPackage/Sources/DownTimedApplication/**`; tests | modified/untracked | Tracker, capture, pagination, Pile, and provider-neutral metadata-resolution contracts | Current prototype contracts and locked six-tier metadata precedence pass; exact winning provenance and reset-to-provider fallback are retained | Add category provider proof and production repositories only after Gate C | 153 Application tests and last complete workspace runs | Resolver prefilters provider policy and adds no persistence schema |
| `DownTimedPackage/Sources/DownTimedDomain/**`; tests | modified/untracked | Stable IDs and domain invariants | Current domain suite passes | Freeze production identity in Task 6A | package tests | Identity changes require migration |
| `DownTimedPackage/Sources/DownTimedFeature/**`; tests | modified/untracked/deleted | SwiftUI shell, bootstrap/recovery, Library/Pile/tracker state, routes, localization, and schema-independent presentation performance | Three roots, production bootstrap, recovery UI, adaptive Home dispatch, safe post-format long pseudolocalization, RTL mirroring, accessibility-size icon tabs, real tracker details, selected-day-stable Logbook date formatting, scene-retained exact-key Library search with pre-normalized locale-aware matching, and the reviewed 308-key generated-resource catalog pass | Resolve launch languages; implement production Pile and downstream workflows after Gate C; retain representative device profiling as Task 10 work | last complete 682-test package and 639-test iPhone/iPad plans; post-edit Feature 185/185 | List/Data Management/Settings remain incomplete; production Pile is unavailable; optimized host search/formatting evidence is not a physical-device performance pass; complete post-edit package/workspace reruns pending |
| `DownTimedPackage/Sources/DownTimedStore/**`; tests | untracked | Failed SwiftData comparison | Adapter tests pass its bounded behavior | No schema expansion | prior complete 602-test package run and last complete workspace run | Not production engine |
| `DownTimedPackage/Sources/DownTimedCoreDataStore/**` | 25 untracked paths at original handoff; now 28 Swift files plus 4 resource files | Selected Core Data engine and package factory | Production-composed bootstrap plus host/workspace gates pass | Final production schema after Gate C, including semantic presentation state instead of persisted English labels | focused/package/workspace runs | Current V2 remains candidate evidence; `Added locally`, `Not started`, and `Quick Log` are schema-bound localization debt |
| `DownTimedPackage/Tests/DownTimedCoreDataStoreTests/**` | 12 untracked files at original handoff; now 20 Swift files | Engine, factory, migration/recovery/protection/crash/concurrency evidence | Current 215-test host target and last complete workspace gates are green; receipt repair is covered | Add final-schema contracts after decisions | focused/package/workspace runs | macOS-only crash suites require an unlocked host |
| `DownTimedPackage/Sources/DownTimedTestSupport/**`; related tests | modified/untracked | Deterministic fixtures | Dedicated UI-test host owns fixture linkage | Keep absent from production | structure and UI tests | Must remain nonshipping |
| `DownTimedUITests/{DownTimedUITests,BootstrapUITests}.swift` | modified/untracked | End-to-end simulator journeys | Nine tracker journeys plus eight bootstrap/recovery journeys pass on both iPhone and iPad, including long-pseudo XXXL and RTL semantic-order coverage; post-edit capture-to-Enjoying passes 1/1 | Final iOS 26/device/accessibility matrix | last complete workspace and focused post-edit results | Audible VoiceOver automation is disabled by owner request; API audits remain active |
| `DownTimedShippingUITests/ShippingCompositionUITests.swift` | untracked | Fixture-free production-composition UI proof | Real Core Data capture, start, Quick Log, three roots, terminate, relaunch, and persistence pass twice consecutively on iPhone and once on current iPad data | Physical-device and accepted-iOS-26 proof | current shipping UI results | Uses no reset/delete/fixture arguments; persistent isolated bundle state is intentional |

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
- `DownTimedPackage/Sources/DownTimedApplication/MetadataFieldResolution.swift`
- `DownTimedPackage/Tests/DownTimedApplicationTests/MetadataFieldResolutionTests.swift`

An earlier decision-reconciliation phase altered documentation only. The current
functional sanity increment changes production code, tests, the Xcode graph,
assets, and documents. An invalid unverified migration-measurement test created
by a delegated task was removed before reconciliation; it is not part of the
implementation or evidence.

## Relevant architecture and data flow

### Current application path

```text
DownTimedApp
  -> AppBootstrap
  -> AppComposition.makeBootstrap
  -> CoreDataLocalLibraryBootstrap.production
  -> CoreDataTrackerCandidateFactory
  -> AppEnvironment
  -> ContentView / RootScene / AdaptiveRootView
  -> TrackerFeatureStore
  -> TrackerServicing
```

Production Pile data is absent. The isolated UI-test host supplies deterministic
Pile/query services for current UI tests.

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

`CoreDataLocalLibraryBootstrap` maps every approved preparation result into
persistence-neutral application/feature state. The thin app only constructs the
production bootstrap.

### Current error paths

- Invalid onboarding receipts fail closed without canonical-root access or a
  misleading retry. In-app repair requires owner approval.
- Core Data migration/recovery/protected/legacy states are composed into typed
  app phases and truthful UI.
- `.updateProgress` and `.editLogEvent` remain typed but unreachable and render
  no fake sheet. The user-reachable list route remains an incomplete shell;
  Settings and Data Management are typed but currently have no UI producer.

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
| Active plan | Tasks 4B through 6 completed; Task 6A is first unfinished; Task 9 remains split. |
| `Documentation/Architecture.md` | Records selected engine, four recovery phases, factory boundary, and separate schema/cloud gate. |
| `Documentation/Product/00-scope-and-decisions.md` | Resolves engine and legacy-store decisions without freezing schema. |
| `Documentation/Product/README.md` | Updates locked boundary and legacy policy. |
| Other Product/Figma/research documents | Product 03/18/19/20/21/22 and the Product index now keep Figma downstream from product/domain, Apple platform, and verified SwiftUI authority. Product 04/05/08/09 now model CloudKit progress through ordered `CKSyncEngine` events plus opaque state serialization, while non-CloudKit provider cursors remain separate. Dated research evidence remains provenance. |

## Verification ledger

| Timestamp | Command | Working directory | Result | Exit code | Meaning | Follow-up |
| --- | --- | --- | --- | ---: | --- | --- |
| `2026-07-16T23:50:00+04:00` | `xcrun swift-format lint --strict --recursive DownTimedPackage/Sources/DownTimedCoreDataStore DownTimedPackage/Tests/DownTimedCoreDataStoreTests` | `.` | PASS | 0 | Selected-engine source/test subtree is format-clean | Rerun after Task 5 changes |
| `2026-07-17T00:22:36+04:00` | branch/HEAD/upstream/worktree/log/diff/untracked snapshot commands | `.` | PASS with expected unavailable refs | mixed | Branch/HEAD unchanged; no upstream or `origin/HEAD`; dirty tree preserved | Recompute before ending |
| `2026-07-17T00:23:00+04:00` | XcodeBuildMCP `test_sim({progress:false})` | `.` | BLOCKED | tool timeout | Unsplit workspace call exceeded 300 seconds; no pass/fail result returned | Superseded by later complete serialized slices |
| `2026-07-17T00:29:23+04:00` | XcodeBuildMCP `test_sim({progress:false, extraArgs:["-only-testing:DownTimedCoreDataStoreTests"]})` | `.` | PASS | 0 | 149 passed, 0 failed, 0 skipped on iPhone 17 Pro, iOS 27 | Host remains required for macOS-only crash tests |
| `2026-07-17T00:30:00+04:00` | `git diff --check` | `.` | PASS | 0 | No whitespace error in tracked diff at audit point | Rerun after documentation edits |
| `2026-07-17T00:35:00+04:00` | personal-path, template-marker, relative-link, unique-handoff, and stale-claim checks over the reconciled documents | `.` | PASS | 0 or expected no-match 1 | Seven document link sets resolve; exactly one canonical handoff; no personal path, template marker, or stale selection phrase | None |
| `2026-07-17T00:38:36+04:00` | `markdownlint-cli2 '**/*.md'` | `.` | FAIL | 1 | Unconfigured default reports 4,300 findings across 54 files | Establish a separate Markdown policy; do not hide or broad-reformat here |
| `2026-07-17T00:38:56+04:00` | XcodeBuildMCP `swift_package_test({packagePath:"DownTimedPackage", filter:"DownTimedCoreDataStoreTests", parallel:false})` | `.` | PASS | 0 | 163 passed, 0 failed, 0 skipped, including macOS process-exit matrices | Rerun after Task 5 changes |
| `2026-07-17T00:39:39+04:00` | XcodeBuildMCP `swift_package_test({packagePath:"DownTimedPackage", parallel:false})` | `.` | PASS | 0 | 531 passed, 0 failed, 0 skipped | Rerun after Task 5 changes |
| `2026-07-17T00:41:08+04:00` | final branch/HEAD/status/ahead/merge-base/diff/untracked snapshot plus `git diff --check` | `.` | PASS | 0 | Branch/HEAD unchanged; 42 modified, 5 deleted, 523 untracked, 0 staged; 4 ahead/0 behind; no whitespace errors | Preserve tree and compare before resuming |
| `2026-07-17 current session` | `swift test --package-path DownTimedPackage --filter DownTimedCoreDataStoreTests --no-parallel` | `.` | PASS | 0 | 175 passed, 0 failed, 0 skipped, including the deterministic split-read concurrency regression | Rerun after persistence changes |
| `2026-07-17 current session` | XcodeBuildMCP `swift-package test --package-path DownTimedPackage --parallel false` | `.` | PASS | 0 | 543 passed, 0 failed, 0 skipped; no diagnostics | Rerun after package changes |
| `2026-07-17T18:44:03+04:00` | Native XcodeBuildMCP `test_sim({progress:true, extraArgs:["-parallel-testing-enabled","NO"]})` | `.` | PASS | 0 | 535 passed, 0 failed, 0 skipped on iPhone 17 Pro; all six UI journeys passed; no diagnostics; result bundle retained by XcodeBuildMCP | Keep serialized until Xcode 27 runner instability is separately resolved |
| `2026-07-17T18:48:10+04:00` | branch/HEAD/status plus `git diff --check` | `.` | PASS | 0 | Branch/HEAD unchanged; 48 modified, 76 untracked, 0 staged; no whitespace errors before final documentation edits | Rerun after final edits |
| `2026-07-18T02:01:09+04:00` | XcodeBuildMCP Release `build_sim` | `.` | PASS | 0 | Release simulator app built with zero diagnostics; `PrivacyInfo.xcprivacy` is bundled; log `build_sim_2026-07-17T22-01-09-437Z_pid2444_54dc2f72.log` | Signed archive remains a later release gate |
| `2026-07-18T02:02:18+04:00` | XcodeBuildMCP `swift_package_test` | `.` | PASS | 0 | 596 passed, 0 failed, 0 skipped with zero diagnostics; log `swift_package_test_2026-07-17T22-02-18-630Z_pid2444_866fc2ce.log` | Rerun after package changes |
| `2026-07-18T02:09:42+04:00` | XcodeBuildMCP unsliced serialized `test_sim` | `.` | TOOL TIMEOUT | transport timeout | All 7 bootstrap journeys passed before the fixed 300-second MCP limit terminated the call during tracker UI; no failure is inferred | Superseded by the three complete current slices below |
| `2026-07-18T02:15:18+04:00` | XcodeBuildMCP serialized `test_sim`, skip `DownTimedUITests` | `.` | PASS | 0 | 578 non-UI tests passed, 0 failed, 0 skipped; result `test_sim_2026-07-17T22-15-18-670Z_pid2444_653960b5.xcresult` | Superseded by later non-UI workspace slices |
| `2026-07-18T02:15:55+04:00` | XcodeBuildMCP serialized `test_sim`, only `DownTimedUITests/DownTimedUITests` | `.` | PASS | 0 | All 6 tracker UI journeys passed, 0 failed, 0 skipped; result `test_sim_2026-07-17T22-15-55-609Z_pid2444_315f5dd8.xcresult` | Superseded by the current 7-test tracker slice |
| `2026-07-18T02:18:50+04:00` | XcodeBuildMCP serialized `test_sim`, only `DownTimedUITests/BootstrapUITests` | `.` | PASS | 0 | All 7 bootstrap/recovery UI journeys passed, 0 failed, 0 skipped; result `test_sim_2026-07-17T22-18-50-408Z_pid2444_d21ab035.xcresult` | Superseded by the current bootstrap slice |
| `2026-07-18T02:22:09+04:00` | XcodeBuildMCP `swift_package_test`, filter `DownTimedCoreDataStoreTests` | `.` | PASS | 0 | 204 passed, 0 failed, 0 skipped; log `swift_package_test_2026-07-17T22-22-09-859Z_pid2444_caa08d87.log` | Current focused selected-engine evidence |
| `2026-07-18T02:24:32+04:00` | strict Swift format, privacy plist lint, project-document relative-link scan, placeholder scan, and `git diff --check` | `.` | PASS with known release blocker | 0 | Format, manifest syntax, relative links, and diff whitespace pass. `ShellPlaceholderSheet` still backs update-progress/edit-log actions and remains a declared Task 8 blocker. | Do not claim V1 readiness until placeholders are replaced and tested |
| `2026-07-18T02:37:35+04:00` | XcodeBuildMCP Release `build_sim`, followed by production/UI-host `assetutil` inspection | `.` | PASS | 0 | Release builds with zero diagnostics; shipping `Assets.car` contains no sample artwork, while the UI-test host contains all four deterministic fixtures; log `build_sim_2026-07-17T22-37-35-544Z_pid2444_21ac486a.log` | Keep `UITestAssets.xcassets` excluded from the production target |
| `2026-07-18T02:47:13+04:00` | XcodeBuildMCP focused production Core Data reopen/mutation smoke | `.` | PASS | 0 | Real production bootstrap survives capture, two close/reopen boundaries, start, and Quick Log with exact Library/Enjoying/Logbook identities; log `swift_package_test_2026-07-17T22-47-13-863Z_pid2444_11967e11.log` | Extend only after final schema decisions |
| `2026-07-18T02:47:32+04:00` | XcodeBuildMCP `swift_package_test` | `.` | PASS | 0 | 601 passed, 0 failed, 0 skipped; log `swift_package_test_2026-07-17T22-47-32-960Z_pid2444_46a23193.log` | Superseded by later package evidence |
| `2026-07-18T02:48:13+04:00` | XcodeBuildMCP serialized `test_sim`, skip UI bundles | `.` | PASS | 0 | 581 non-UI tests passed, 0 failed, 0 skipped on iPad; result `test_sim_2026-07-17T22-48-13-233Z_pid2444_586ccce4.xcresult` | Superseded by the 589-test resolver-era slice |
| `2026-07-18T02:48:41+04:00` | XcodeBuildMCP serialized tracker UI slice | `.` | PASS | 0 | 7 tracker UI journeys passed, 0 failed, 0 skipped on iPad; result `test_sim_2026-07-17T22-48-41-377Z_pid2444_416cb354.xcresult` | Superseded by the final diagnostic-logging rerun below |
| `2026-07-18T02:51:54+04:00` | XcodeBuildMCP serialized bootstrap UI slice | `.` | PASS | 0 | 7 bootstrap/recovery UI journeys passed, 0 failed, 0 skipped on iPad; result `test_sim_2026-07-17T22-51-54-135Z_pid2444_c1e09cbc.xcresult` | Superseded by the current iPad bootstrap slice |
| `2026-07-18T02:55:09+04:00` | XcodeBuildMCP tracker UI slice on iPhone | `.` | FAIL | test assertions | 4 passed and 3 failed. The failures exposed split-only route assumptions, offscreen Pile access, and an iPhone native-search dismissal oracle that expected iPad controls; log `test_sim_2026-07-17T22-55-09-997Z_pid2444_7d269176.log` | Fixed adaptive route/scroll behavior and verified the native compact control label before rerun |
| `2026-07-18T02:58:34+04:00` | XcodeBuildMCP focused iPhone rerun | `.` | FAIL | test assertions | Adaptive navigation passed; Pile and Library native-search dismissal still failed because iOS 27 exposes `Close`, not `Cancel` or `Hide keyboard`; log `test_sim_2026-07-17T22-58-34-891Z_pid2444_4806056b.log` | Accept both verified compact labels without suppressing assertions |
| `2026-07-18T03:01:30+04:00` | XcodeBuildMCP focused iPhone native-search/Pile rerun | `.` | PASS | 0 | 2 passed, 0 failed, 0 skipped after the verified `Close` handling; result `test_sim_2026-07-17T23-01-30-744Z_pid2444_5bd560a9.xcresult` | Run complete slices |
| `2026-07-18T03:03:07+04:00` | XcodeBuildMCP complete tracker UI slice on iPhone | `.` | PASS | 0 | 7 passed, 0 failed, 0 skipped; result `test_sim_2026-07-17T23-03-07-977Z_pid2444_bdf46817.xcresult` | Current compact tracker evidence |
| `2026-07-18T03:06:14+04:00` | XcodeBuildMCP complete bootstrap UI slice on iPhone | `.` | PASS | 0 | 7 passed, 0 failed, 0 skipped; result `test_sim_2026-07-17T23-06-14-749Z_pid2444_61a228b4.xcresult` | Current compact bootstrap evidence |
| `2026-07-18T03:08:08+04:00` | XcodeBuildMCP complete tracker UI slice on iPad | `.` | FAIL | accessibility audit | 5 passed and 2 failed on intermittent iOS 27 audit findings: Add Item contrast and potentially inaccessible Pile text; result `test_sim_2026-07-17T23-08-08-611Z_pid2444_4eced526.xcresult` | Exported exact failure attachments, added issue-element logging, and reran without suppressing audit types |
| `2026-07-18T03:12:47+04:00` | XcodeBuildMCP focused iPad audit rerun | `.` | BUILD FAIL | compiler diagnostics | Diagnostic-only test instrumentation contained two incorrectly escaped interpolation literals; log `test_sim_2026-07-17T23-12-47-500Z_pid2444_a3e82732.log` | Corrected the two literals; no production source changed |
| `2026-07-18T03:13:00+04:00` | XcodeBuildMCP focused iPad audit rerun | `.` | PASS | 0 | Both previously failing journeys passed unchanged at runtime; result `test_sim_2026-07-17T23-13-00-934Z_pid2444_7b439f8e.xcresult` | Keep diagnostic logging and rerun complete slice |
| `2026-07-18T03:14:16+04:00` | XcodeBuildMCP complete tracker UI slice on iPad | `.` | PASS | 0 | 7 passed, 0 failed, 0 skipped with all audit types still active; result `test_sim_2026-07-17T23-14-16-260Z_pid2444_817e8fdb.xcresult` | Superseded by the current regular-width tracker slice |
| `2026-07-18T03:23:59+04:00` | strict Swift format, privacy-manifest/catalog lint, relative-document-link scan, production marker scan, conflict scan, and `git diff --check` | `.` | PASS | 0 | Swift sources are strict-format clean; manifest and all catalog JSON parse; 152 relative file links across 28 documents resolve; no unresolved files, whitespace errors, TODO/FIXME/stub markers, or `ShellPlaceholder` implementation remain. The older placeholder ledger row is historical and superseded. | Superseded by the final resolver-era static audit |
| `2026-07-18T03:44:58+04:00` | XcodeBuildMCP fixture-free shipping UI journey on iPhone | `.` | FAIL | test assertion | Real production onboarding reached `protectedDataUnavailable` while the unlocked iOS 27 beta Simulator reported protected data available and had already written/read the exact receipt. Relaunch, real Retry, and a matching data-protection entitlement experiment did not change the false UIKit value. | Classified as an iOS 27 beta Simulator inconsistency; keep strict physical-device behavior and adapt only `targetEnvironment(simulator)` |
| `2026-07-18T03:53:28+04:00` | XcodeBuildMCP fixture-free shipping UI journey on iPhone after simulator adapter fix | `.` | PASS | 0 | 1 production-composition journey passed: Core Data install, capture, start, Quick Log, all three roots, terminate, relaunch, and persisted identities; result `test_sim_2026-07-17T23-53-28-691Z_pid2444_0cb3e054.xcresult` | Superseded by the tightened final oracle rerun below |
| `2026-07-18T03:54:41+04:00` | XcodeBuildMCP fixture-free shipping UI journey on iPad | `.` | PASS | 0 | The same production-composition persistence journey passed on iPad; result `test_sim_2026-07-17T23-54-41-054Z_pid2444_6c5536cc.xcresult` | Superseded by the tightened final oracle rerun below |
| `2026-07-18T03:56:50+04:00` | XcodeBuildMCP `swift_package_test({packagePath:"DownTimedPackage", parallel:false})` | `.` | PASS | 0 | 602 passed, 0 failed, 0 skipped; log `swift_package_test_2026-07-17T23-56-50-026Z_pid2444_0d8925c5.log` | Last complete pre-resolver host package evidence |
| `2026-07-18T03:57:39+04:00` | XcodeBuildMCP serialized `test_sim`, skip `DownTimedUITests` | `.` | PASS | 0 | 581 non-UI tests passed, 0 failed, 0 skipped on iPad; result `test_sim_2026-07-17T23-57-39-411Z_pid2444_9ca25f8f.xcresult` | Superseded by the 589-test resolver-era slice |
| `2026-07-18T03:57:54+04:00` | unsigned generic-device Release archive and bundle inspection | `.` | PASS | 0 | Exact `xcodebuild archive` command is recorded in `/tmp/DownTimed-PostShippingUI-20260718T035754/archive.log`; archive succeeded with 0 Xcode-classified warnings/errors, local store validation passed, and the production-only graph/resources are in `/tmp/DownTimed-PostShippingUI-20260718T035754/DownTimed.xcarchive`; result bundle `/tmp/DownTimed-PostShippingUI-20260718T035754/DownTimed-Archive.xcresult` | Still unsigned, Xcode 27 beta, and not App Store upload proof |
| `2026-07-18T03:58:17+04:00` | XcodeBuildMCP complete tracker UI slice on iPad | `.` | PASS | 0 | 7 passed, 0 failed, 0 skipped; result `test_sim_2026-07-17T23-58-17-712Z_pid2444_2992267f.xcresult` | Superseded by the current regular-width tracker slice |
| `2026-07-18T04:09:35+04:00` | XcodeBuildMCP complete bootstrap UI slice on iPad | `.` | PASS | 0 | 7 passed, 0 failed, 0 skipped; result `test_sim_2026-07-18T00-09-35-013Z_pid2444_07622a9e.xcresult` | Superseded by the current regular-width bootstrap slice |
| `2026-07-18T04:23:41+04:00` | tightened shipping UI journey on iPhone | `.` | RUNNER FAIL | XCTest accessibility timeout | The app completed capture/start/Quick Log/Enjoying/Logbook, then XCTest timed out obtaining its first post-relaunch snapshot. The xcresult contains an empty `No samples` spindump and no app assertion state. | Immediate unchanged rerun passed; retain this runner failure as provenance |
| `2026-07-18T04:30:07+04:00` | tightened shipping UI journey on iPhone | `.` | PASS | 0 | 1 passed, 0 failed, 0 skipped with committed-session wait and semantic-root oracle; result `test_sim_2026-07-18T00-30-07-688Z_pid2444_9a1302c5.xcresult` | Superseded only by final frame-aware oracle rerun below |
| `2026-07-18T04:31:15+04:00` | tightened shipping UI journey on iPad | `.` | TEST ORACLE FAIL | assertion | Raw root-button count was 6 because each of three SwiftUI segmented controls exposes nested outer/inner AX buttons at the same frame. The UI tree proved three identifiers at three visible frames. | Replaced raw count with identifier-plus-unique-frame semantics |
| `2026-07-18T04:32:09+04:00` | frame-aware shipping UI compile | `.` | BUILD FAIL | compiler diagnostic | Diagnostic-only test code used the replaced `NSStringFromCGRect` API. | Changed to `NSCoder.string(for:)`; no production source changed |
| `2026-07-18T04:32:22+04:00` | final fixture-free shipping UI journey on iPad | `.` | PASS | 0 | 1 passed, 0 failed, 0 skipped with committed-session wait and three-identifier/three-frame oracle; result `test_sim_2026-07-18T00-32-22-882Z_pid2444_b4e72ce0.xcresult` | Current fixture-free iPad production-composition evidence |
| `2026-07-18T04:33:36+04:00` | final fixture-free shipping UI journey on iPhone | `.` | PASS | 0 | 1 passed, 0 failed, 0 skipped with the same strict oracle; result `test_sim_2026-07-18T00-33-36-471Z_pid2444_0c7f3a34.xcresult` | Current fixture-free iPhone production-composition evidence |
| `2026-07-18T05:01:41+04:00` | strict Swift format, structural parse, production-marker scan, conflict scan, relative-document-link validation, and `git diff --check` | `.` | PASS | 0 | 144 Swift files format clean; 3 plist-like files, 11 JSON/test-plan files, and 7 XML files parse; 0 production TODO/FIXME/XXX/HACK/fatal-error/stub/placeholder markers; 0 conflict markers across 310 files; 193 relative links across 39 documents resolve | Historical gate superseded by the 146-file resolver-era audit |
| `2026-07-18T05:02:30+04:00` | sandboxed `xcrun simctl list runtimes` | `.` | ENVIRONMENT FAIL | simulator service unavailable | Sandbox denied CoreSimulator/log service access; no runtime conclusion accepted | Rerun the read-only query outside the sandbox |
| `2026-07-18T05:02:41+04:00` | escalated Xcode-bundle `usr/bin/xcrun simctl list runtimes` | `.` | COMMAND FAIL | 127 | The assumed bundle-local `xcrun` path does not exist | Use the verified system `/usr/bin/xcrun` path |
| `2026-07-18T05:02:56+04:00` | escalated `/usr/bin/xcrun simctl list runtimes` | `.` | PASS | 0 | Only two iOS 27.0 runtime builds are installed; no iOS 26 runtime exists | iOS 26 minimum-runtime proof remains blocked |
| `2026-07-18T05:11:50+04:00` | XcodeBuildMCP focused metadata-resolution RED | `.` | EXPECTED RED | compiler diagnostics | Test compile failed only because the metadata candidate, source, selection, and resolver types did not exist; log `swift_package_test_2026-07-18T01-11-50-959Z_pid2444_68610cef.log` | Implement only the locked provider-neutral boundary |
| `2026-07-18T05:12:29+04:00` | XcodeBuildMCP focused metadata-resolution GREEN | `.` | SUPERSEDED GREEN | 0 | 8 tests passed, but independent source review found that the test treated `UserOverrideCleared` as an intentional blank, contradicting reset-to-provider pseudocode | Correct the contract test-first; retain this row as provenance |
| `2026-07-18T05:14:36+04:00` | XcodeBuildMCP complete host package | `.` | ENVIRONMENT BLOCKED | 1 test | 609 passed and the sole failure was `CoreDataFileProtectionTests.completeUntilFirstAuthenticationProtectionNormalizesWrongClass`; macOS returned `EPERM` while creating the deliberate Class A fixture on a locked host; log `swift_package_test_2026-07-18T01-14-36-168Z_pid2444_e4845027.log` | Unlock the physical Mac and rerun unchanged; do not weaken or skip the test |
| `2026-07-18T05:15:36+04:00` | XcodeBuildMCP focused Class A fixture reproduction plus `ioreg` lock check | `.` | ENVIRONMENT BLOCKED | 1 test | Exact test reproduced the same `EPERM`; `IOConsoleLocked=Yes` and `CGSSessionScreenIsLocked=Yes` confirmed the cause | Await owner unlock without requesting credentials |
| `2026-07-18T05:16:36+04:00` | XcodeBuildMCP corrected metadata API RED | `.` | EXPECTED RED | compiler diagnostics | Tests required value-only candidates/selections and failed against the obsolete `presence:` API exactly as intended; log `swift_package_test_2026-07-18T01-16-36-204Z_pid2444_1cdebc19.log` | Remove the unsupported intentional-blank state |
| `2026-07-18T05:16:59+04:00` | XcodeBuildMCP corrected focused metadata GREEN | `.` | SUPERSEDED GREEN | 0 | 8 passed, 0 failed, 0 skipped; reset is represented by no active override candidate and provider fallback wins; log `swift_package_test_2026-07-18T01-16-59-398Z_pid2444_4bcb2219.log` | Superseded only by the precise neutral name for Product 04 tier 6 |
| `2026-07-18T05:17:29+04:00` | XcodeBuildMCP `DownTimedApplicationTests` plus independent re-review | `.` | PASS | 0 | 148 passed, 0 failed, 0 skipped; reviewer found no remaining reset-to-provider issue; log `swift_package_test_2026-07-18T01-17-29-667Z_pid2444_68438e76.log` | Superseded by the final tier-6 naming run below |
| `2026-07-18T05:17:55+04:00` | XcodeBuildMCP serialized `test_sim`, skip `DownTimedUITests` | `.` | PASS | 0 | 589 non-UI tests passed, 0 failed, 0 skipped on iPad; result `test_sim_2026-07-18T01-17-55-532Z_pid2444_6ceddaa8.xcresult` | Superseded by the final tier-6 naming run below |
| `2026-07-18T05:18:49+04:00` | XcodeBuildMCP complete tracker UI slice on iPad | `.` | PASS | 0 | 7 passed, 0 failed, 0 skipped; result `test_sim_2026-07-18T01-18-49-014Z_pid2444_7c1d6e4a.xcresult` | Current regular-width tracker evidence |
| `2026-07-18T05:22:25+04:00` | XcodeBuildMCP complete bootstrap UI slice on iPad | `.` | PASS | 0 | 7 passed, 0 failed, 0 skipped; result `test_sim_2026-07-18T01-22-25-043Z_pid2444_0b288f53.xcresult` | Current regular-width bootstrap evidence |
| `2026-07-18T05:33:05+04:00` | strict Swift format, plist/project/JSON/XML parsing, production-marker scan, conflict scan, relative-document-link validation, and `git diff --check` | `.` | PASS | 0 | 146 Swift files format clean; privacy manifest/project plus 11 JSON/test-plan and 7 XML files parse; 0 production TODO/FIXME/XXX/HACK/fatal-error/stub/placeholder markers; 0 conflict markers across 312 present files; 193 relative links across 39 documents resolve | Superseded by the final tier-6 precision audit |
| `2026-07-18T05:34:29+04:00` | XcodeBuildMCP tier-6 metadata naming RED | `.` | EXPECTED RED | compiler diagnostics | Tests required neutral `localSnapshotFallback` input/source and failed only because the old last-known-only API remained; log `swift_package_test_2026-07-18T01-34-29-611Z_pid2444_37b10f7d.log` | Rename the tier without adding same-tier policy |
| `2026-07-18T05:34:50+04:00` | XcodeBuildMCP final focused metadata GREEN | `.` | PASS | 0 | 8 passed, 0 failed, 0 skipped; both eligible-current and last-known fallback provenance states remain exact; log `swift_package_test_2026-07-18T01-34-50-715Z_pid2444_88dff46b.log` | Current focused metadata evidence |
| `2026-07-18T05:34:58+04:00` | XcodeBuildMCP final `DownTimedApplicationTests` | `.` | PASS | 0 | 148 passed, 0 failed, 0 skipped; log `swift_package_test_2026-07-18T01-34-58-213Z_pid2444_da15bc65.log` | Current affected host evidence |
| `2026-07-18T05:35:05+04:00` | XcodeBuildMCP serialized `test_sim`, skip `DownTimedUITests` | `.` | PASS | 0 | 589 non-UI tests passed, 0 failed, 0 skipped on iPad; result `test_sim_2026-07-18T01-35-05-966Z_pid2444_a0e564bc.xcresult` | Current complete non-UI workspace slice |
| `2026-07-18T05:38:20+04:00` | `markdownlint-cli2 '**/*.md'` | `.` | FAIL | 1 | Unconfigured default reports 4,374 findings across 54 files | Preserve as a known repository-policy blocker; do not broad-reformat feature documents |
| `2026-07-18T05:38:27+04:00` | strict Swift format, plist/project/JSON/XML parsing, production-marker scan, conflict scan, relative-document-link validation, stale-current-claim audit, and `git diff --check` | `.` | PASS | 0 | 146 Swift files format clean; privacy manifest/project plus 11 JSON/test-plan and 7 XML files parse; 0 production TODO/FIXME/XXX/HACK/fatal-error/stub/placeholder markers; 0 conflict markers across 312 present files; 193 relative links across 39 documents resolve; verification ledger ordering/current labels reconcile | Superseded by the topology-prerequisite reconciliation below |
| `2026-07-18T05:44:00+04:00` | Apple `CKSyncEngine` documentation, WWDC23 session, official sample, installed SDK interface, and repository source audit | `.` | PASS | 0 | Real integration requires CloudKit plus Remote notifications capabilities, a valid container and signing; simulators cannot prove push; latest opaque state must persist; account changes clear engine pending work; atomic-by-zone is request/zone bounded; repository has no implementation or capability | Decision later retained private iCloud; this row remains prerequisite-audit provenance |
| `2026-07-18T05:44:45+04:00` | `security find-identity -v -p codesigning` | `.` | PASS, SANDBOX-LIMITED | 0 | Default sandbox keychain isolation reported 0 valid code-signing identities | Superseded by the environment-scoped host-keychain verification row below |
| `2026-07-18T05:45:16+04:00` | sandboxed `xcrun devicectl list devices` | `.` | ENVIRONMENT FAIL | sandbox denial | CoreSimulator and logging services were inaccessible, so no device conclusion was accepted | Rerun the read-only query outside the sandbox |
| `2026-07-18T05:45:25+04:00` | escalated `/usr/bin/xcrun devicectl list devices` | `.` | PASS | 0 | Only simulator records were returned; no connected physical device exists | A signed real-device topology path still requires owner action |
| `2026-07-18T05:48:35+04:00` | local `CKSyncEngine` API preflight with default module caches | `.` | ENVIRONMENT FAIL | module-cache permission | Swift could not write the sandboxed default module cache | Rerun with explicit writable `/tmp` module caches |
| `2026-07-18T05:48:50+04:00` | local `CKSyncEngine` API preflight with `/tmp` Swift and Clang module caches | `.` | PASS | 0 | `CKSyncEngine API preflight: 1 save, 0 deletes, atomicByZone=true` | API-shape evidence only; it proves no server, account, push, restart, or two-device behavior |
| `2026-07-18T06:46:30+04:00` | `markdownlint-cli2 '**/*.md'` | `.` | FAIL | 1 | Unconfigured default reports 4,381 findings across 54 files | Preserve as a known repository-policy blocker; do not broad-reformat feature documents |
| `2026-07-18T06:50:06+04:00` | strict Swift format, plist/project/JSON/XML parsing, production-marker scan, conflict scan, relative-document-link validation, ledger-order audit, and `git diff --check` | `.` | PASS | 0 | 146 Swift files format clean; privacy manifest/project plus 11 JSON/test-plan and 7 XML files parse; 0 production TODO/FIXME/XXX/HACK/fatal-error/stub/placeholder markers; 0 conflict markers; 193 relative links across 39 documents resolve; 79 ISO-timestamped ledger rows are chronological and 2 earlier current-session rows remain date-positioned provenance | Final static gate after CloudKit topology-prerequisite reconciliation and independent review |
| `2026-07-18T08:29:55+04:00` | XcodeBuildMCP complete host package | `.` | ENVIRONMENT BLOCKED | 1 test | Current target totals are Domain 38, Application 152, SwiftData comparison 68, Feature 157, project structure 7, and Core Data 208. Overall 629 passed; the sole failure is the deliberate Class A protection fixture receiving `EPERM` while the physical Mac is locked. Log `swift_package_test_2026-07-18T04-29-55-936Z_pid2444_82ec1629.log` | Unlock the physical Mac and rerun all 630 unchanged; do not weaken or skip the fixture |
| `2026-07-18T12:43:52+04:00` | XcodeBuildMCP complete iPhone UI target | `.` | TEST ORACLE FAIL | 1 test | Fourteen journeys passed. The canonical Pile audit reported one anonymous `elementDetection` issue after Review and note text were partly occluded by the floating tab bar; result `test_sim_2026-07-18T08-43-52-841Z_pid39121_41c6c552.xcresult` | Inspect the exact screenshot/tree before changing semantics |
| `2026-07-18T12:55:59+04:00` | XcodeBuildMCP focused Pile accessibility reproduction with hierarchy capture | `.` | EXPECTED RED | 1 test | Geometry proved Review and note text were behind the tab bar while their complete accessibility nodes existed; result `test_sim_2026-07-18T08-55-59-315Z_pid39121_23efe7c6.xcresult` | Scroll the exact Review control fully above the tab bar before the audit; do not whitelist the failure |
| `2026-07-18T13:01:44+04:00` | XcodeBuildMCP focused Pile accessibility GREEN | `.` | PASS | 0 | One swipe made the Review control fully visible; all audit types passed with no anonymous issue; result `test_sim_2026-07-18T09-01-44-031Z_pid39121_898e9158.xcresult` | Run complete device-family matrices |
| `2026-07-18T13:03:27+04:00` | XcodeBuildMCP complete serialized iPhone UI target | `.` | PASS | 0 | 15 passed, 0 failed, 0 skipped, 0 expected failures, 0 runtime warnings; result `test_sim_2026-07-18T09-03-27-974Z_pid39121_0e2f1143.xcresult` | Current compact UI evidence |
| `2026-07-18T13:10:09+04:00` | XcodeBuildMCP complete serialized iPad UI target | `.` | PASS | 0 | 15 passed, 0 failed, 0 skipped, 0 expected failures, 0 runtime warnings; result `test_sim_2026-07-18T09-10-09-735Z_pid39121_d1dee353.xcresult` | Current regular-width UI evidence |
| `2026-07-18T13:18:20+04:00` | XcodeBuildMCP fixture-free shipping UI journey on preserved iPhone data | `.` | PASS after corrected scheme routing | 0 | A preliminary CI-scheme attempt executed 0 tests because that scheme has no `ShippingUITest` configuration. The correct `DownTimed-Shipping-UI` run passed 1 test with unique title `Shipping Proof 384553F1`, 3 scrolls, and full pre/post-relaunch persistence; result `test_sim_2026-07-18T09-18-20-172Z_pid39121_bb4fc7ac.xcresult` | Repeat consecutively without erasing data |
| `2026-07-18T13:20:53+04:00` | second consecutive fixture-free shipping UI journey on preserved iPhone data | `.` | PASS | 0 | New title `Shipping Proof ED455244` passed the full production persistence journey with 3 scrolls; prior data remained intact; result `test_sim_2026-07-18T09-20-53-419Z_pid39121_94ec0b38.xcresult` | Retain as accumulated-state regression proof |
| `2026-07-18T13:22:56+04:00` | fixture-free shipping UI journey on preserved iPad data | `.` | PASS | 0 | Unique title `Shipping Proof 8D8469C8` passed the full production persistence journey with 0 scrolls; result `test_sim_2026-07-18T09-22-56-031Z_pid39121_4e012a75.xcresult` | Current universal production-composition evidence |
| `2026-07-18T13:25:05+04:00` | XcodeBuildMCP serialized `DownTimed-CI` non-UI iPad slice | `.` | PASS | 0 | 608 passed, 0 failed, 0 skipped, 0 expected failures, 0 runtime warnings; result `test_sim_2026-07-18T09-25-05-634Z_pid39121_7f5b2e3f.xcresult` | Superseded device-family evidence retained as provenance |
| `2026-07-18T13:31:41+04:00` | `markdownlint-cli2 '**/*.md'` | `.` | FAIL | 1 | Unconfigured repository default reports 4,391 findings across all 55 Markdown files | Preserve as an explicit policy/configuration blocker; the new metadata research document passes its focused lint with 0 findings |
| `2026-07-18T13:32:19+04:00` | final strict format, plist/project/JSON/test-plan parsing, production-marker scan, conflict scan, relative-document-link validation, ledger-order audit, release-validator dry run, and `git diff --check` | `.` | PASS | 0 | 151 Swift files format clean; project/privacy/test-plan/catalog structures parse; no production TODO/FIXME/XXX/HACK/unimplemented/stub trap or conflict marker exists; 197 relative links across 40 current project documents resolve; the verification ledger is chronological; the exact three-stage validator plan resolves | Final static gate after functional, App Store, and all-document reconciliation |
| `2026-07-18T13:40:19+04:00` | XcodeBuildMCP complete unchanged host package after unlock | `.` | PASS | 0 | 630 passed, 0 failed, 0 skipped with 0 warnings and 0 errors: Domain 38, Application 152, SwiftData comparison 68, Feature 157, project structure 7, and Core Data 208; log `swift_package_test_2026-07-18T09-40-19-573Z_pid90133_bae48c26.log` | Closes the locked-host Class A fixture blocker without weakening or skipping the test |
| `2026-07-18T15:07:27+04:00` | XcodeBuildMCP complete host package after localization hardening | `.` | PASS | 0 | 661 passed, 0 failed, 0 skipped; Feature 166 and project structure 14 include locale-presentation, 304-key parity, catalog compilation, dynamic-template conflict, and runtime-sentinel coverage; log `swift_package_test_2026-07-18T11-07-27-183Z_pid87054_7fa03915.log` | Superseded package evidence retained as provenance |
| `2026-07-18T15:08:29+04:00` | XcodeBuildMCP iPhone build/install/launch plus localization static gates | `.` | PASS | 0 | App built and launched as `app.bizarre.downtimed`; screenshot confirmed the localized prerelease-library recovery surface. Strict format across 159 Swift files, `git diff --check`, catalog JSON, and `xcstringstool` compilation passed. SwiftUI extraction found no raw shipping literal and emitted only the expected wrapper-key warning; build log `build_run_sim_2026-07-18T11-08-29-863Z_pid87054_f03911f5.log` | Current executable/static localization evidence |
| `2026-07-18T15:09:10+04:00` | XcodeBuildMCP complete `DownTimed-CI` iPhone plan after localization | `.` | PASS | 0 | 617 non-UI plus 15 UI tests passed, 632 total, 0 failed and 0 skipped; result `test_sim_2026-07-18T11-08-56-919Z_pid87054_b12cbb39.xcresult` | Superseded compact device-family evidence retained as provenance |
| `2026-07-18T15:14:59+04:00` | XcodeBuildMCP complete `DownTimed-CI` iPad plan after localization | `.` | PASS | 0 | 617 non-UI plus 15 UI tests passed, 632 total, 0 failed and 0 skipped; result `test_sim_2026-07-18T11-14-52-574Z_pid87054_89d667f1.xcresult` | Superseded regular-width evidence retained as provenance; VoiceOver remained off |
| `2026-07-18T15:23:40+04:00` | combined privacy-manifest and test-plan `plutil` lint | `.` | OPERATOR ERROR | 2 inputs | `PrivacyInfo.xcprivacy` passed; `plutil` rejected both `.xctestplan` files at their opening JSON object because they are JSON, not property lists | No file change; validate the test plans with their actual JSON parser |
| `2026-07-18T15:23:54+04:00` | final localization/document static gate with format-aware parsers | `.` | PASS | 0 | `jq` validates the 304-key catalog, traceability manifest, and both test plans; `plutil` validates the privacy manifest; strict format across 159 Swift files, `xcstringstool` compile, source/catalog contract tests, stale-state scan, and `git diff --check` pass | Superseded static provenance; do not reuse `plutil` for `.xctestplan` JSON |
| `2026-07-18T15:42:38+04:00` | focused long-pseudolocalization formatting test | `.` | EXPECTED RED | missing implementation | The new contract failed because `longPseudolocalized(_:)` did not exist; log `swift_package_test_2026-07-18T11-42-38-706Z_pid87054_a82facf1.log` | Implement only post-format DEBUG expansion |
| `2026-07-18T15:43:01+04:00` | focused long-pseudolocalization formatting test after minimum implementation | `.` | PASS | 0 | 1/1 passed; formatted values expand without `%#@...@` or positional format tokens; log `swift_package_test_2026-07-18T11-43-01-649Z_pid87054_d08bb6e5.log` | Exercise live adaptive layouts next |
| `2026-07-18T15:43:22+04:00` | focused iPad long-pseudolocalization XXXL journey | `.` | EXPECTED RED | pager overlap | Native regular-width root tabs overlapped the system `Next Page` pager at accessibility XXXL; result `test_sim_2026-07-18T11-43-22-108Z_pid87054_c781b572.xcresult` | Preserve native tabs and full accessibility names while removing visible label pressure |
| `2026-07-18T15:48:08+04:00` | focused iPad long-pseudolocalization XXXL journey after adaptive-tab fix | `.` | PASS | 0 | 1/1 passed with post-format long strings, no raw format tokens, no `Next Page`, no essential-action clipping, and Library-to-Pile reachability; result `test_sim_2026-07-18T11-48-08-222Z_pid87054_165fb168.xcresult` | Retain icon-only visual tabs only at accessibility sizes, with full accessibility names |
| `2026-07-18T15:48:55+04:00` | focused iPad RTL semantic-order journey | `.` | PASS | 0 | 1/1 passed; Add action, root tabs, carousel, progress/chevron behavior, and Library-to-Pile path mirrored correctly; result `test_sim_2026-07-18T11-48-55-782Z_pid87054_508b02bc.xcresult` | No speculative directional override required |
| `2026-07-18T15:49:31+04:00` | focused iPhone RTL semantic-order journey | `.` | PASS | 0 | 1/1 passed with the same semantic-order and navigation assertions; result `test_sim_2026-07-18T11-49-31-782Z_pid87054_7d5a8b56.xcresult` | Compact RTL authority |
| `2026-07-18T15:51:44+04:00` | focused iPhone long-pseudolocalization XXXL journey | `.` | PASS | 0 | 1/1 passed with no raw format tokens or essential-action clipping and a reachable Pile; result `test_sim_2026-07-18T11-51-44-936Z_pid87054_9546e811.xcresult` | Compact long-string authority |
| `2026-07-18T15:52:47+04:00` | XcodeBuildMCP complete host package after long-pseudo and RTL hardening | `.` | PASS | 0 | 662/662 passed, 0 failed, 0 skipped; Feature is 167 tests; log `swift_package_test_2026-07-18T11-52-47-367Z_pid87054_0cf548bb.log` | Superseded package authority retained as provenance |
| `2026-07-18T15:53:18+04:00` | XcodeBuildMCP complete `DownTimed-CI` iPhone plan after long-pseudo and RTL hardening | `.` | PASS after MCP transport timeout | 0 | MCP returned at 300 seconds, but the unchanged underlying `xcodebuild` completed with `TEST EXECUTE SUCCEEDED`; `.xcresult` reports 618 non-UI plus 17 UI, 635/635 total, 0 failed or skipped; result `test_sim_2026-07-18T11-53-18-007Z_pid87054_cb4b20e2.xcresult` | Superseded compact device-family authority retained as provenance |
| `2026-07-18T16:01:32+04:00` | XcodeBuildMCP complete `DownTimed-CI` iPad plan after long-pseudo and RTL hardening | `.` | PASS after MCP transport timeout | 0 | MCP returned at 300 seconds, but the unchanged underlying `xcodebuild` completed with `TEST EXECUTE SUCCEEDED`; `.xcresult` reports 618 non-UI plus 17 UI, 635/635 total, 0 failed or skipped; result `test_sim_2026-07-18T12-01-32-483Z_pid87054_e6e0f953.xcresult` | Superseded regular-width device-family authority retained as provenance |
| `2026-07-18T16:09:12+04:00` | restore normal simulator state and verify VoiceOver | `.` | PASS | 0 | Production `app.bizarre.downtimed` relaunched in light appearance on iPhone and iPad; `VoiceOverTouchEnabled` reads `0` on both simulator UDIDs | Audible VoiceOver remains disabled by owner request |
| `2026-07-18T16:15:06+04:00` | XcodeBuildMCP production app Release simulator build | `.` | PASS | 0 | `DownTimed` scheme compiled successfully in Release for iPhone 17 Pro after the adaptive-tab change; log `build_sim_2026-07-18T12-15-06-628Z_pid87054_05c0bb2e.log` | Superseded Release compile retained as provenance |
| `2026-07-18T16:15:55+04:00` | final non-security static release gates after canonical-document update | `.` | PASS with known Markdown-policy failure separate | 0 functional gates | 13 JSON/catalog/test-plan inputs, the privacy manifest/project, 159 Swift files, 7 XML inputs, string-catalog compilation, production-marker/conflict scans, 198 relative links, ledger order, the four-stage release-validator dry run, and `git diff --check` pass | Default repository-wide Markdown lint remains the separately recorded unconfigured-policy blocker |
| `2026-07-18T16:16:50+04:00` | release-validator dry-run command with stale option names | `.` | OPERATOR ERROR | exit 64 | The script rejected unsupported `--simulator-id` and missing required explicit inputs before executing any stage | Re-read the checked-in usage contract and rerun with all required arguments |
| `2026-07-18T16:17:47+04:00` | release-validator dry run with checked-in explicit inputs | `.` | PASS | 0 | Development-mode traceability, host package, serialized `DownTimed-CI`, and fixture-free shipping UI stages resolve against the iPhone 17 Pro destination | Current four-stage command-plan authority |
| `2026-07-18T16:23:31+04:00` | Release fixture-host performance preflight and Xcode 27 trace attempts | `.` | PARTIAL, TOOLCHAIN BLOCKED | no release metric | Release fixture host built with optimization and matching dSYM; `SwiftUI` trace reported simulator Hitches unsupported, Time Profiler post-processing hung, and trace TOC export crashed in `NSArrayM insertObject:nil`; build log `build_sim_2026-07-18T12-23-31-145Z_pid87054_f7ba59fd.log` | No Instruments/device performance pass is claimed; exact task-owned trace processes were terminated |
| `2026-07-18T16:35:51+04:00` | focused structured Logbook occurrence-formatting contract before implementation | `.` | EXPECTED RED | missing implementation | Compile failed only because `formatStyle`, `preferredTimeZone`, and structured `date` did not exist; log `swift_package_test_2026-07-18T12-35-51-288Z_pid87054_1abe6f5d.log` | Implement without a global formatter cache or schema change |
| `2026-07-18T16:36:54+04:00` | focused structured occurrence formatting after initial implementation | `.` | PASS, LATER INSUFFICIENT | 0 pure-format failures | 2/2 pure presentation tests passed; log `swift_package_test_2026-07-18T12-36-54-739Z_pid87054_218d9c99.log` | Subsequent rendered evidence disproved direct `Text(date, format:)`; retain as TDD provenance, not final UI authority |
| `2026-07-18T16:49:38+04:00` | rendered date-only stability regression against direct formatted `Text` | `.` | EXPECTED RED | environment override | Full-pixel comparison differed between Gregorian/UTC and Buddhist/Pacific-Kiritimati environments; log `swift_package_test_2026-07-18T12-49-38-410Z_pid87054_eb31a49b.log` | SwiftUI re-applied environment calendar/time zone and could change the stored civil day |
| `2026-07-18T16:50:03+04:00` | rendered date-only stability after eager explicit-style formatting | `.` | PASS | 0 | 1/1 full-pixel regression passed after switching to `Text(date.formatted(style))`; log `swift_package_test_2026-07-18T12-50-03-140Z_pid87054_8e928f7a.log` | Current local-date rendering authority; instants still rebuild from environment values |
| `2026-07-18T16:50:17+04:00` | XcodeBuildMCP complete host package after Logbook formatting correction | `.` | PASS | 0 | 664/664 passed, 0 failed, 0 skipped; Feature is 169 tests; log `swift_package_test_2026-07-18T12-50-17-666Z_pid87054_5fcecc85.log` | Superseded package authority retained as provenance |
| `2026-07-18T16:50:59+04:00` | XcodeBuildMCP complete corrected `DownTimed-CI` iPhone plan | `.` | PASS after MCP transport timeout | 0 | MCP returned at 300 seconds, but its unchanged `xcodebuild` completed; `.xcresult` reports 620 non-UI plus 17 UI, 637/637 total, 0 failed, skipped, expected failures, or runtime warnings; result `test_sim_2026-07-18T12-50-59-661Z_pid87054_a6e9e948.xcresult` | Superseded compact device-family authority retained as provenance |
| `2026-07-18T16:57:53+04:00` | XcodeBuildMCP complete corrected `DownTimed-CI` iPad plan | `.` | PASS after MCP transport timeout | 0 | MCP returned at 300 seconds, but its unchanged `xcodebuild` completed; `.xcresult` reports 620 non-UI plus 17 UI, 637/637 total, 0 failed, skipped, expected failures, or runtime warnings; result `test_sim_2026-07-18T12-57-53-828Z_pid87054_97b60be1.xcresult` | Superseded regular-width device-family authority retained as provenance |
| `2026-07-18T17:05:24+04:00` | XcodeBuildMCP production app Release simulator build after Logbook correction | `.` | PASS | 0 | `DownTimed` compiled successfully in Release for iPhone 17 Pro; log `build_sim_2026-07-18T13-05-24-807Z_pid87054_f05a18d2.log` | Current shipping-configuration compile authority |
| `2026-07-18T17:09:58+04:00` | restore normal simulator runtime after performance and regression work | `.` | PASS | 0 | Current production Release app installed and launched in light appearance on iPhone and iPad; iPhone screenshot shows the truthful prerelease-library recovery surface; `VoiceOverTouchEnabled` remains `0` on both UDIDs | Audible VoiceOver remains disabled by owner request; no app data was erased |
| `2026-07-18T17:10:31+04:00` | final static-gate aggregate using unavailable Ruby convenience API | `.` | OPERATOR ERROR after earlier subchecks passed | Ruby compatibility | Strict Swift format, `git diff --check`, no occurrence-row `DateFormatter`, and 198/198 relative links passed before system Ruby rejected `Array#filter_map` | No repo effect; rerun only the ledger parser with Ruby-compatible `map.compact` |
| `2026-07-18T17:10:57+04:00` | final non-security static gate after performance/docs reconciliation | `.` | PASS | 0 | 159 Swift files format clean; `git diff --check` passes; occurrence-row source has no `DateFormatter()`; all 198 relative links resolve; verification ledger has 0 timestamp inversions; worktree remains 68 modified tracked, 8 tracked deletions, 28 untracked, and 0 staged | Superseded static authority; default unconfigured Markdown lint remains the separately recorded policy failure |
| `2026-07-18T17:11:52+04:00` | focused rendered date-only regression after documenting the SwiftUI environment invariant | `.` | PASS | 0 | 1/1 passed; log `swift_package_test_2026-07-18T13-11-52-007Z_pid87054_2f850ad4.log` | Comment-only source clarification does not alter the preceding 664-package or 637-workspace results |
| `2026-07-18T17:12:37+04:00` | final non-security static gate after all code, handoff, and plan edits | `.` | PASS | 0 | 159 Swift files format clean; `git diff --check`, no occurrence-row `DateFormatter()`, 198/198 relative links, and verification-ledger order all pass | Current static authority; known unconfigured Markdown-policy failure remains separate |
| `2026-07-18T17:20:34+04:00` | focused Library search cache contract before implementation | `.` | EXPECTED RED | missing implementation | Compile failed only because `LibraryHomeSearchIndexCache` did not exist; log `swift_package_test_2026-07-18T13-20-34-688Z_pid87054_fa9fec47.log` | Add synchronous full-snapshot-and-locale invalidation without stale rows |
| `2026-07-18T17:24:42+04:00` | focused Turkish Library search normalization contract | `.` | EXPECTED RED | 2 expectations | `İstanbul` queried as `istanbul` and full-width `ＭＥＤＩＡ` queried as `media` both missed under the prior one-pass fold; `IĞDIR` remained correct; log `swift_package_test_2026-07-18T13-24-42-011Z_pid87054_df207505.log` | Apply locale-aware lowercase before retained case, diacritic, and width folding |
| `2026-07-18T17:25:28+04:00` | focused Library search cache and normalization contracts after implementation | `.` | PASS | 0 | 2/2 passed, including Turkish dotted/dotless I, full-width text, and German `ß`; log `swift_package_test_2026-07-18T13-25-28-469Z_pid87054_dc434d4e.log` | Typed routes, first-wins order, and immediate invalidation remain unchanged |
| `2026-07-18T17:26:31+04:00` | XcodeBuildMCP complete host package after Library search correction | `.` | PASS | 0 | 666/666 passed, 0 failed, 0 skipped; Feature is 171 tests; log `swift_package_test_2026-07-18T13-26-31-894Z_pid87054_ed927b28.log` | Superseded package authority retained as provenance |
| `2026-07-18T17:26:54+04:00` | XcodeBuildMCP complete `DownTimed-CI` iPhone plan after Library search correction | `.` | PASS after MCP transport timeout | 0 | MCP returned at 300 seconds, but its unchanged `xcodebuild` completed; `.xcresult` reports 622 non-UI plus 17 UI, 639/639 logical tests, 0 failed, skipped, expected failures, or runtime warnings; result `test_sim_2026-07-18T13-26-54-292Z_pid87054_597d7cbb.xcresult` | Current compact device-family authority |
| `2026-07-18T17:33:50+04:00` | XcodeBuildMCP complete `DownTimed-CI` iPad plan after Library search correction | `.` | PASS after MCP transport timeout | 0 | MCP returned at 300 seconds, but its unchanged `xcodebuild` completed; `.xcresult` reports 622 non-UI plus 17 UI, 639/639 logical tests, 0 failed, skipped, expected failures, or runtime warnings; result `test_sim_2026-07-18T13-33-50-255Z_pid87054_8bb42723.xcresult` | Current regular-width device-family authority |
| `2026-07-18T17:41:08+04:00` | XcodeBuildMCP production app Release simulator build after Library search correction | `.` | PASS | 0 | `DownTimed-CI` production app compiled successfully in Release for iPhone 17 Pro; log `build_sim_2026-07-18T13-41-08-478Z_pid87054_c3b8d6d2.log` | Current Release compile authority |
| `2026-07-18T17:43:10+04:00` | fixture-free shipping UI through MCP default configuration | `.` | OPERATOR ERROR | forced configuration | MCP forced `Debug`, while the isolated target intentionally defines only `ShippingUITest`, producing a missing generated-Info.plist signing diagnostic; log `test_sim_2026-07-18T13-43-10-881Z_pid87054_b8e6df08.log` | No repository change; rerun with the scheme's exact configuration and canonical no-signing simulator flags |
| `2026-07-18T17:43:46+04:00` | fixture-free shipping UI on current production composition | `.` | PASS | 0 | 1/1 passed with `ShippingUITest`, no signing, no fixture/reset arguments, and preserved-data relaunch; result `test_sim_2026-07-18T13-43-46-434Z_pid87054_5f7c417a.xcresult` | Current production-composition authority |
| `2026-07-18T17:47:00+04:00` | restore Xcode defaults and verify audible accessibility state | `.` | PASS after sandbox-only retry | 0 | Defaults again select `DownTimed-CI`, no forced configuration, and iPhone 17 Pro; read-only elevated `simctl` checks report `VoiceOverTouchEnabled=0` on iPhone and iPad | Initial sandboxed `simctl` could not reach CoreSimulatorService; no app data or preference was changed |
| `2026-07-18T17:50:04+04:00` | final non-security static and release gate after Library search/document reconciliation | `.` | PASS | 0 | 159 Swift files, 13 JSON/catalog/test-plan inputs, project/privacy plist, workspace/scheme XML, string-catalog compilation, production-marker/conflict scans, 198 relative links, 138 chronological verification rows, four-stage release-validator dry run, and `git diff --check` pass; worktree remains 68 modified tracked, 8 tracked deletions, 28 untracked, and 0 staged | Superseded static authority; default unconfigured Markdown-policy failure remains separate |
| `2026-07-18T20:11:46+04:00` | focused reviewed onboarding-receipt repair contracts | `.` | PASS | 0 | 6/6 passed, covering exact-byte/digest replay binding, exclusive-lease comparison, re-disclosure, atomic replacement, and invalid-not-missing behavior; log `swift_package_test_2026-07-18T16-11-46-495Z_pid87054_637e771d.log` | Closes implementation of `DEC-ONBOARDING-RECEIPT-REPAIR-001` |
| `2026-07-18T20:12:55+04:00` | focused iPhone receipt-repair UI journey | `.` | PASS | 0 | 1/1 passed; log `test_sim_2026-07-18T16-12-55-847Z_pid87054_26ed9b8a.log` | Executable in-app re-disclosure/repair evidence |
| `2026-07-18T20:14:43+04:00` | complete Core Data target after receipt repair | `.` | PASS | 0 | 215/215 passed; log `swift_package_test_2026-07-18T16-14-43-223Z_pid87054_19c2c72f.log` | Current Core Data target authority |
| `2026-07-18T20:16:46+04:00` | complete host package after receipt repair and generated localization migration | `.` | PASS | 0 | 682/682 passed: SwiftData comparison 68, release validation 15, project structure 13, Feature 180, Domain 38, Core Data 215, Application 153; 308 catalog keys equal 308 generated symbols and 308 unique production-used symbols across 337 call sites, with no raw string-key API; log `swift_package_test_2026-07-18T16-16-46-390Z_pid37061_ce5aeded.log` | Last complete package baseline; later narrow UI edits require a fresh complete rerun |
| `2026-07-18T20:32:56+04:00` | focused generated-localization parity after narrow UI edits | `.` | PASS | 0 | 3/3 passed; log `swift_package_test_2026-07-18T16-32-56-709Z_pid37061_4cf5446e.log` | Generated-symbol contract remains green |
| `2026-07-18T20:33:08+04:00` | focused localization runtime after narrow UI edits | `.` | PASS | 0 | 8/8 passed; log `swift_package_test_2026-07-18T16-33-08-671Z_pid37061_9e4f6444.log` | Runtime localization contract remains green |
| `2026-07-18T20:38:38+04:00` | host-keychain signing/profile verification and generic iOS automatic-signing build | `.` | PASS, ENVIRONMENT-SCOPED | 0 | Escalated host `security find-identity` reports 2 valid identities: Apple Development SHA-256 `B4AF9C2D78F0FFBD9ECD9F73D8428E1A22199787` and Developer ID SHA-256 `E9C0729F55C61F64C64BCC8F20BC5FEAF199E312`. Xcode-managed wildcard profile UUID `e73497e7-59cf-415d-ac95-0c8700f3f114`, team `68624955A7`, expires `2027-07-17T21:34:07Z`, and contains no CloudKit entitlement. Generic iOS automatic-signing build and strict code-signature verification pass. | Default sandbox `security` isolation falsely reports 0; host-keychain context is authoritative. This does not prove provisioned access to the approved CloudKit container, a distribution export, or the intended App Store identity. |
| `2026-07-18T20:38:56+04:00` | focused manual-capture-to-Enjoying UI journey after toolbar/session-row edits | `.` | PASS | 0 | 1/1 passed; log `test_sim_2026-07-18T16-38-56-400Z_pid37061_c6f401e4.log` | Focused post-edit UI evidence; full workspace rerun pending |
| `2026-07-18T20:40:17+04:00` | complete Feature target after toolbar/session-row edits | `.` | PASS | 0 | 185/185 passed; log `swift_package_test_2026-07-18T16-40-17-392Z_pid37061_7c7d4f62.log` | Current Feature authority; full package/workspace reruns pending |
| `2026-07-18T20:55:34+04:00` | Product/plan/handoff CloudKit and Figma authority contract audit | `.` | PASS | 0 | Installed Xcode 27 SDK and official Apple guidance support opaque `CKSyncEngine.State.Serialization`, ordered event handling, framework-owned transient retry, account-change reset, and app-owned durable outbox semantics. Product 04/05/08/09 retain separate non-CloudKit provider cursors and no app-owned CloudKit checkpoint. Product/domain, Apple HIG/SDK, and verified SwiftUI runtime/tests now outrank downstream Figma evidence. `git diff --check` passes; 147 pre-row ISO ledger entries were chronological; worktree has 91 modified/added tracked paths, 8 tracked deletions, 31 untracked paths, and 9 staged entries. | Documentation-only audit; no code, project setting, capability, entitlement, production identifier, or CloudKit resource changed |
| `2026-07-18T21:33:37+04:00` | post-edit iPad Library search and Pile UI batch | `.` | FAIL | 2 journeys | Library native search at accessibility XXXL exposed 0 visible search fields, and the adaptive Pile journey failed its app-state assertion; sidebar contrast passed. Captured geometry was already LTR. Log `test_sim_2026-07-18T17-33-37-319Z_pid87054_de8046d3.log` | Investigate these search/state failures separately; they are not evidence of RTL persistence |
| `2026-07-18T21:35:40+04:00` | focused iPad RTL journey after explicit launch-state isolation | `.` | PASS | 0 | 1/1 passed with forced RTL limited to the dedicated journey; log `test_sim_2026-07-18T17-35-40-943Z_pid87054_71965039.log` | RTL-language behavior remains covered without a shipping override |
| `2026-07-18T21:36:47+04:00` | focused normal iPad journey immediately after RTL | `.` | PASS | 0 | 1/1 passed explicit LTR Add-action and root-tab geometry on the same simulator; log `test_sim_2026-07-18T17-36-47-866Z_pid87054_dfc4f662.log` | Proves ordinary test launches restore LTR after the forced RTL journey |
| `2026-07-18T21:37:58+04:00` | default-profile production iPhone build, install, and launch | `.` | PASS | 0 | `app.bizarre.downtimed` launched with no test arguments; screenshot shows normal-scale, left-aligned base-English prerelease recovery UI. Build log `build_run_sim_2026-07-18T17-37-44-552Z_pid87054_f13fd05e.log` | Visible Simulator is restored to locale-driven production behavior |
| `2026-07-18T21:38:01+04:00` | XcodeBuildMCP semantic UI snapshot of relaunched production app | `.` | ENVIRONMENT BLOCKED | SimulatorKit framework | The screenshot path succeeded, but hierarchy capture could not load `/Applications/Xcode-beta.app/Contents/Developer/Library/PrivateFrameworks/SimulatorKit.framework` because that private framework is absent | Screenshot plus focused geometry tests remain current evidence; do not modify app semantics for this tool-host defect |

Historical superseded pass-count and timeout rows remain provenance only. The
last complete 682-of-682 unlocked-host package, 153-test Application target,
215-test Core Data target, and complete 639-test iPhone/iPad workspace coverage
remain the broad baseline. Current post-edit Feature coverage is 185/185, with
focused generated-localization, capture-to-Enjoying, RTL isolation, and normal
LTR passes. The current iPad search batch still has two failures. Complete post-
edit package/workspace reruns remain pending.

## Known failures and blockers

### Closed Task 5 and Task 6 blockers

- Production composition uses `CoreDataLocalLibraryBootstrap.production`.
- Legacy review, safe cancellation, keep-closed, confirmed deletion, protected
  retry, migration recovery, and generation activation have SwiftUI journeys.
- The production graph links only Feature and Core Data. TestSupport is isolated
  to `DownTimedUITestHost` with `SKIP_INSTALL=YES`.

### Verified functional V1 gaps

The final source and all-55-document audit found nine current release blockers.
These are incomplete product surfaces, not hidden marker comments or test-only
concerns:

1. The five-entity V2 Core Data model remains a candidate, not the production
   identity, placement, list, category, progress, data-management, or deletion
   schema.
2. Production publishes no `PileQuerying`, returns no lists, and implements Pile
   behavior only in TestSupport. Groups, list lifecycle, layouts, ordering,
   archive/Trash separation, commands, and receipts remain absent.
3. Production capture writes one simple `LibraryItem` and does not execute the
   approved duplicate, external-identity, destination-placement, metadata, or
   atomic post-capture workflow.
4. Tracker and Logbook stop at Just Enjoying, Quick Log, Pause, Resume, and
   Cancel Empty. Completion, abandonment, repeats, progress modes, TV events,
   ratings, notes, people, corrections, restore, and statistics remain absent.
5. Category identity remains incomplete for sequence units, platform releases,
   tracks, podcast episodes, apps, board games, web items, and custom kinds.
6. Import, export, portable backup, restore, Trash, permanent deletion, and
   device erase have no production service or reachable data-management UI.
7. Global Add/search and Settings are incomplete. `ShellRouteView` remains a
   visible incomplete surface for reachable list routes.
8. `DEC-CLOUD-V1-SCOPE-001` retains private iCloud and the isolated identifiers
   are approved, but executable topology proof remains absent; current code
   truthfully ships no private-cloud runtime or entitlement.
9. Tasks 7 through 9 have no executable `TEST-*` traceability manifest or final
   populated visual/release matrix. Foundation tests cannot substitute for
   unimplemented workflows.

No production `TODO`, `FIXME`, or textual stub marker was found. Do not convert
an unavailable or shell surface into a release claim; implement its full
contract after the owner gates, or formally remove it from V1 scope.

### Gate C product and topology decisions

- Symptom: identity/provider category edge cases and local deletion,
  backup/restore, and final-schema contracts are not proved or frozen.
  Private-cloud outbox, device fencing, and exact `CKSyncEngine` topology are
  additional blockers because private iCloud remains in V1.
- Ownership: owner policy plus Task 6A architecture/testing.
- Evidence needed: explicit decisions and executable local/cloud contracts.
- Next safe diagnostic: run the authorized ordered topology proof with bundle
  `app.bizarre.downtimed.cloudspike` and container
  `iCloud.app.bizarre.downtimed.cloudspike`. No production schema or capability
  is authorized yet.

### Invalid onboarding receipt recovery policy

- Reviewed exact-byte/digest-bound in-app repair is implemented and verified.
  It re-discloses the selected ownership/private-iCloud choice, compares the
  exact observed receipt bytes and digest under the exclusive receipt-directory
  lease, and atomically replaces only the matching invalid receipt.
- Candidate preparation and the canonical root remain untouched until the new
  receipt is durably valid. Treating invalid or unsupported data as missing
  remains prohibited.

### CloudKit topology execution authority

- The owner retained private iCloud in V1 and authorized an isolated, nonshipping
  CloudKit development-host proof with bundle
  `app.bizarre.downtimed.cloudspike` and development container
  `iCloud.app.bizarre.downtimed.cloudspike`.
- Allow CloudKit plus Remote notifications on that host only, use the verified
  signed Mac path and later a
  real device for push, and create/delete only the approved isolated test zones.
- Production app capabilities, production container,
  and schema remain untouched until the isolated spike proves disclosure/opt-out
  fencing, durable outbox and state restart, response-loss adoption, account
  quarantine, and two-device convergence.

### Task 8 progress and Logbook contracts

- Update Progress is not safely implementable from current contracts. The
  production model has no tracking-configuration or progress-event entity, the
  service has no progress command, and exact unit identity, numeric encoding,
  effective occurrence, mutation semantics, total ownership, digest bytes, and
  legacy-row policy are undecided.
- Edit Log is not safely implementable from current contracts. Correction,
  removal, and exact restore require immutable lineage, revisions, receipts,
  account/generation fencing, and final Task 6A tombstone/recovery semantics.
  Correction reason UI and LocalDate versus legacy Instant editing also need
  explicit resolution.
- No fake implementation or default-return stub exists. Typed destination IDs
  are retained for the approved Task 8 route contract, with no reachable action
  or sheet until real end-to-end flows pass.

### Xcode 27 test-runner serialization

- Symptom: a default all-target run intermittently crashed inside Swift Testing's
  `Runner._applyScopingTraits`; the affected 67-test target passed in isolation.
- Reproduction status: nondeterministic. The complete plan is deterministic and
  green with `-parallel-testing-enabled NO`.
- Ownership: test tooling until a product assertion or source crash is observed.
- Evidence needed: retain serialized CI now; investigate runner updates or a
  minimal framework reproducer separately rather than weakening tests.

### Physical/minimum/release evidence

- The physical Mac is unlocked. The last complete host-package baseline passes
  682/682, including the deliberate Class A file-protection fixture that received
  `EPERM` only while the console was locked and the receipt-repair contracts. The
  later narrow UI edits pass Feature 185/185; complete package/workspace reruns
  remain pending. No test was skipped or weakened.
- Only iOS 27 simulators exist; iOS 26 remains unverified.
- Only Xcode 27 beta 3, build `27A5218g`, is installed. Apple's current
  [App Store Connect release notes](https://developer.apple.com/help/app-store-connect/release-notes/)
  accept that beta for internal/external TestFlight testing only, while Xcode
  26.6 is accepted for App Store submission and TestFlight. An accepted non-beta
  toolchain remains a release gate.
- Physical-device before-first-unlock/relock Class C behavior remains unverified.
- `devicectl` currently reports no connected physical device.
- The Release privacy manifest is implemented, bundled, and declares current
  local file-metadata access. An unsigned generic-device archive passes local
  store validation with 0 Xcode-classified warnings or errors and contains only
  production products. It compiles the live UIKit protected-data query for
  `arm64-apple-ios26.0`. Host-keychain verification finds two valid signing
  identities and an Xcode-managed wildcard development profile for team
  `68624955A7`; a generic iOS automatic-signing build and strict code-signature
  verification pass. The profile has no CloudKit entitlement. Exact production
  certificate/profile/container matching, signed distribution export,
  TestFlight, and App Store upload evidence remain absent.
- Apple requires a privacy-policy URL in App Store Connect and an easily
  accessible in-app privacy link. No privacy/support URLs exist in the current
  app because Settings is still a shell; owner-provided URLs and legal text are
  required before that surface can be implemented.
- Current configuration is internally coherent but still owner-unconfirmed:
  bundle `app.bizarre.downtimed`, team `68624955A7`, version `1.0`, build `1`,
  iOS/iPadOS 26.0, universal iPhone/iPad, three iPhone orientations, and all
  four iPad orientations. App icons, launch-screen metadata, lime accent,
  production asset isolation, and the current privacy manifest validate.
- A reviewed 308-key base-English catalog exists and compiles through 308
  generated resource symbols used across 337 production call sites; exact parity,
  locale-presentation, base-English long-pseudolocalization, and RTL tests pass
  on iPhone and iPad. Choose English-only V1 or provide the exact reviewed
  locale list and translations, then run that approved language set and the
  final completed-workflow screenshot matrix before metadata is frozen. The
  Task 6A schema must also replace persisted/projected English display values
  with semantic state localized by `DownTimedFeature`.
- `scripts/validate-release.sh` is intentionally test-only and disables code
  signing. Signed archive, entitlement inspection, Organizer validation,
  upload, TestFlight install, and post-install smoke evidence remain separate
  final gates.
- The final binary still requires export-compliance, App Privacy, age-rating,
  category, price, distribution, territories, DSA trader, review-contact,
  copyright, content-rights, EULA, and release-method decisions. Screenshots
  must wait for final UI and must include iPhone and 13-inch iPad sets.
- These remaining gates belong to Task 10 after production workflows are
  complete.

### Documentation lint policy

- The repository has no Markdown configuration. `markdownlint-cli2 '**/*.md'`
  currently reports 4,422 findings across 55 files, dominated by inherited
  line-length,
  table-style, duplicate-heading, and list-spacing findings.
- This is a real failing check, not a reason to broad-reformat unrelated product
  documents during feature work.
- Establish a separate repository Markdown policy before treating default
  `markdownlint-cli2` as a release gate.

## Environment and prerequisites

- Xcode 27.0 beta 3, build `27A5218g`; current Apple submission evidence requires
  an accepted non-beta release before archive/upload proof.
- Apple Swift 6.4; package tools version 6.2; Swift language mode 6.
- Minimum target: iOS/iPadOS 26.0.
- XcodeBuildMCP session defaults: `DownTimed.xcworkspace`, `DownTimed-CI`,
  iPhone 17 Pro, production bundle `app.bizarre.downtimed`, iOS 27.0.
- Available simulators: 11, all iOS 27.0; iPad Pro 13-inch is available.
- `xcrun swift-format` and `markdownlint-cli2` are installed.
- Escalated host-keychain checks find Apple Development SHA-256
  `B4AF9C2D78F0FFBD9ECD9F73D8428E1A22199787` and Developer ID SHA-256
  `E9C0729F55C61F64C64BCC8F20BC5FEAF199E312`. Xcode-managed wildcard profile
  `e73497e7-59cf-415d-ac95-0c8700f3f114` belongs to team `68624955A7`, expires
  `2027-07-17T21:34:07Z`, and has no CloudKit entitlement. Default sandbox
  keychain isolation reports a false 0-identity result. No credential, private
  key, certificate body, or secret value is recorded here.

## Exact next actions

Receipt repair is closed with focused UI/domain evidence and 215/215 Core Data
tests. Continue in this order:

1. **Task 6A topology proof.** Use approved bundle
   `app.bizarre.downtimed.cloudspike`, container
   `iCloud.app.bizarre.downtimed.cloudspike`, nonshipping capabilities, and
   isolated zones to prove the selected `CKSyncEngine` topology and device-only
   opt-out state. Production capabilities, container, and schema remain
   untouched. Require fresh owner confirmation immediately before exact test-zone
   deletion.
2. **Task 6A identity.** Prove the remaining category-specific identity cases.
3. **Task 6A metadata.** Prove category-specific metadata behavior. The generic
   metadata precedence resolver is complete but chooses no provider.
4. **Task 6A policy.** Resolve the five always-applicable deletion, backup,
   restore, erase-recovery, and device-local-retention decisions. Resolve the
   retained-cloud device-erase axis, anti-resurrection barrier, and device
   registry. Owner preferences may be collected earlier, but schema work follows
   Product 00's gate order.
5. **Task 6A schema.** Add failing model/migration/round-trip contracts, then
   check in the production model only after every prerequisite passes. Replace
   persisted/projected English display values with semantic state and localize
   them only at the Feature presentation boundary; do not exact-string-map the
   current English values.
6. **Release toolchain.** Install Xcode 26.6 or another then-current App Store
   accepted non-beta release plus an iOS 26 runtime before minimum-runtime,
   archive, or upload claims.
7. **Release ownership.** Provide the Developer Team/App Store record state,
   privacy-policy and support URLs, legal holder/contact, distribution/price/
   territory/DSA choices, category, age-rating answers, privacy answers, export
   classification, and review contact before metadata or signed upload work.
8. After every bounded step, run strict format, Core Data host target, full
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
- Do not reintroduce TestSupport linkage into the production target.

## Deferred or out of scope

- Player, Planner, Trips, Reader, Foundation Models/Ask DownTimed, advanced
  Ingredients, component ratings, Mac, and expanded provider integrations.
- Public/social/community/account behavior and live synchronized list sharing.
- Per-list Face ID, permanently excluded.
- Widgets and Share extensions beyond release one.
- Cosmetic/supporter purchases until functional release-one behavior is complete.

## Open questions

1. **`DEC-DELETE-001`.** Choose exact Trash duration plus permanent-purge
   recovery rule.
2. **`DEC-BACKUP-001`.** Choose one of three protection modes. If
   password-encrypted backup is selected, separately choose password-only
   recovery or separately saved recovery material with exact format/lifetime.
3. **`DEC-RESTORE-ACCOUNT-001`.** Choose reject/export-only, or reviewed
   seed-as-new-account import.
4. **`DEC-ERASE-RECOVERY-001`.** Choose verified surviving recovery point, or
   separately typed no-recovery consent.
5. **`DEC-DEVICE-ERASE-QUARANTINE-001`.** Choose local quarantine policy and the
   retained-cloud explicit-restore versus automatic-redownload behavior.
6. **`DEC-ERASE-BARRIER-001`.** Prove a content-free barrier/equivalent and
   coordinator use of registry authority. If unproved, private iCloud cannot ship
   in V1.
7. **`DEC-DEVICE-REGISTRY-001`.** Choose retirement mechanism, exact inactivity
   and reversal horizons if any, and authenticated no-active-registration
   recovery authority.
8. **Localization and orientations.** The reviewed base-English catalog is
    implemented, and schema-independent long-pseudolocalization/RTL matrices
    pass on iPhone and iPad; choose English-only launch or an exact reviewed
    language set. Task 6A still owns semantic replacement of persisted and
    projected English display values.
    Current settings allow portrait plus both landscape orientations on iPhone,
    and add portrait upside down on iPad. Confirm that exact policy or provide
    the intended matrix before final device coverage.
9. **Release identity and inputs.** `Config/Shared.xcconfig` currently names
    Developer Team `68624955A7` and bundle `app.bizarre.downtimed`. Confirm that
    exact team/bundle pairing against the intended App Store Connect record, or
    provide the replacement. Privacy responses, App Store metadata, and
    TestFlight access also require owner input.
10. **Update Progress contract.** Choose stable/custom unit identity, numeric
    representation/precision/step, effective occurrence representation,
    signed-delta versus base-bound assertion/correction semantics, total
    ownership, canonical nonempty digest bytes, and treatment of unverifiable
    legacy Simple Counter rows.
11. **Edit Log contract.** Choose how a required correction reason is captured,
    preserve-or-convert rules for LocalDate versus legacy Instant occurrences,
    and exact Trash/recovery lifetime. Recommended invariant: corrections and
    removals rebuild Logbook/Stats only; canonical item/session progress changes
    only through a progress command. Device provenance must not be displayed
    until it is stored by an approved contract; notes and people remain separate
    records.
12. **Category metadata/provider profile.** Approve the exact per-category
    identity/provider/artwork/linking choices in
    [`2026-07-18-v1-metadata-provider-and-identity-options.md`](../Documentation/Research/2026-07-18-v1-metadata-provider-and-identity-options.md),
    or select manual-only V1 adapters. Also confirm free/paid and commercial
    posture because several provider terms differ for commercial use.
13. **Accepted release toolchain.** Authorize installing Xcode 26.6 plus an
    iOS 26 runtime and temporarily validating against that accepted non-beta
    toolchain, or choose to wait for an App-Store-accepted Xcode 27 release.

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
