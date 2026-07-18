# Scope, Boundaries, and Decision Register

## Product definition

DownTimed is a private, single-person downtime organizer for iPhone and iPad.
It helps one person capture things they may want to enjoy, organize them,
track active experiences, remember history, plan future downtime, optionally
listen to podcasts, move their own data between services without surrendering
canonical ownership, and keep contextual references to the people involved in
their downtime. It has no DownTimed account, social graph, community product,
or app-owned service backend.

The destination is functional coverage comparable to Sofa 5.2.1, translated
into an original Bizarre Industries identity and Apple-native interaction
model. The legacy web and static prototypes are research inputs only.

## Audience and jobs

Primary audience: a person with a mixed-media backlog who wants a trustworthy,
private, low-friction record across their own Apple devices.

| Job ID | User job | Success signal |
|---|---|---|
| `JOB-001` | Capture a recommendation before it is forgotten. | Saved in at most one intentional destination, with source/provenance retained. |
| `JOB-002` | Decide what to watch, read, play, or listen to next. | Search, filters, Pile triage, and resurfacing explain why items appear. |
| `JOB-003` | Resume exactly where I stopped. | Progress is correct after offline use and across devices. |
| `JOB-004` | Record what I finished without destroying prior history. | Completion and repeats create dated events with editable dates. |
| `JOB-005` | Organize without being forced into one taxonomy. | Lists, groups, categories, custom fields, and Smart Lists remain orthogonal. |
| `JOB-006` | Rescue data from a closing or external service. | Import is staged, count-reconciled, reversible, and repeat-safe. |
| `JOB-007` | Trust that my library belongs to me. | Complete backup/export/restore exists and private sync is understandable. |
| `JOB-008` | Plan downtime and releases in one timeline. | Events, tasks, notes, reminders, and derived releases coexist without duplicate ownership. |
| `JOB-009` | Listen to podcasts without losing queue or history. | Playback, downloads, queue, and logging survive interruptions and offline use. |
| `JOB-010` | Use every primary feature with my preferred accessibility settings. | No flow requires vision, color perception, precise touch, or animation tolerance. |

## Scope diagram

```mermaid
flowchart LR
  In["Capture inputs<br/>search, share, URL, manual, import"] --> Core["Private canonical library"]
  Core --> Organize["Pile, lists, groups, Smart Lists"]
  Core --> Track["Tracking and Enjoying"]
  Core --> Player["Podcast Player"]
  Core --> Plan["Planner"]
  Track --> History["Logbook and Stats"]
  Player --> History
  Plan --> History
  Core <--> Cloud["Person's private iCloud"]
  Core <--> Trakt["Optional Trakt adapter"]
  Core --> Out["Portable export, independent list packages, and backup"]

  Excluded["Explicitly excluded from this architecture"]:::excluded
  Excluded -.-> Shared["Households / shared spaces"]:::excluded
  Excluded -.-> Web["Web product"]:::excluded
  Excluded -.-> Mac["Mac target"]:::excluded

  classDef excluded fill:#eee,stroke:#888,stroke-dasharray: 5 5,color:#555
```

## Locked decisions

| Decision | Locked result | Consequence |
|---|---|---|
| `DEC-PLATFORM-001` | iOS and iPadOS only. | No Mac-specific shell, menu system, or persistence requirement enters this project. |
| `DEC-PLATFORM-002` | SwiftUI-first and Apple-native. | Use `NavigationStack`, `NavigationSplitView`, system search, menus, sheets, keyboard commands, drag/drop, App Intents, Spotlight, and accessibility APIs. Extension targets, widgets, App Groups, and their entitlements remain conditional on `DEC-SYSTEM-EXTENSIONS-001`. |
| `DEC-PLATFORM-003` | Minimum deployment target is iOS 26.0 and iPadOS 26.0. | Use the installed Xcode 27 SDK with availability-safe newer APIs and verify the oldest supported runtime before release. |
| `DEC-PLATFORM-004` | iOS and iPadOS 27 are the primary design and implementation targets while iOS and iPadOS 26 remain the complete supported baseline. | Prefer native iOS 27 behavior and APIs when they improve the approved product, guard newer APIs with availability, and retain every release-one workflow on iOS 26. Standard SwiftUI controls adopt the current system appearance; DownTimed does not imitate iOS 27 with custom compatibility effects. |
| `DEC-IPAD-DESIGN-001` | DownTimed owns an original, width-driven iPad experience; comparator iPad presentation is neither required nor inferred. | Use the same three destinations and domain commands as iPhone, adapt them with native split views, sheets/popovers, inspectors, keyboard, pointer, drag/drop, Stage Manager, and multiwindow behavior. Product/domain decisions, Apple's HIG and installed SDK behavior, and verified SwiftUI runtime/tests are authoritative. Figma remains downstream brainstorming/alignment evidence and never gates implementation or release. Catalyst or iPad-sized Mac captures never count as iPadOS evidence. |
| `DEC-IDENTITY-001` | One person per private app instance. | No user/household/role permission graph is required inside the domain. |
| `DEC-PRIVATE-ONLY-001` | DownTimed is permanently private-only: no DownTimed account, social graph, community product, app-owned service backend, or publication surface. | Private iCloud, replaceable provider adapters, and recipient-owned file transfer remain allowed because none becomes cross-person authority or a DownTimed social service. |
| `DEC-OPERATIONS-001` | The released app must require no developer-operated server and no separately paid runtime service. | Local Core Data remains canonical and every core workflow works offline. A third-party framework is allowed only when it is materially better and does not introduce hosted infrastructure, an operations burden, or a mandatory service account. Private iCloud may remain optional because Apple operates it and private data uses the person's iCloud account; App Store distribution still requires Apple Developer Program membership. |
| `DEC-COMPANION-001` | Personal companions are private contextual references, distinct from provider content credits. A local name works without Contacts; an optional Contacts association is permission-gated and device-local. | No companion becomes an account, shared participant, provider credit, sync identity, or source of cross-person state. Revoking Contacts access preserves the local reference and removes only device-local resolution. |
| `DEC-CLOUD-001` | Explicit `CKSyncEngine` replication through private iCloud only. Enabled is the disclosed default selection; effective binding and replication begin only after acknowledgement and no opt-out. | The local store remains canonical; no pre-disclosure cloud work, shared database, `CKShare`, family workspace, or cross-person conflict semantics. |
| `DEC-STORE-001` | Core Data is the selected local transactional engine. | Engine selection is complete; the production factory and production schema/private-cloud topology remain separate gates. SwiftData is retained only as failed comparison evidence, and direct SQLite is a conditional fallback if a later Core Data-specific invariant fails. |
| `DEC-FIRST-INSTALL-001` | Required privacy/local-data onboarding completes before any canonical-store preflight, open, or creation. | A dedicated protected device-local receipt is committed first; category selection, migration import, and first capture are optional post-install setup. |
| `DEC-LEGACY-STORE-001` | The prerelease `DownTimedLocal.store` family is disposable test data only after explicit review. | Its presence returns a typed legacy-review state. DownTimed may not open, migrate, delete, or create a replacement store until the person explicitly confirms deletion. |
| `DEC-PROTECTION-001` | Local persistent data uses complete-until-first-user-authentication protection. | Before the first unlock after a boot, the app exposes a typed protected-data-unavailable state. After that unlock, local database and background work may continue across relock. The database family, control files, staging, quarantine, and operation state use one explicit policy. |
| `DEC-LOCAL-THREAT-001` | The release-one local filesystem threat boundary trusts the iOS app sandbox and DownTimed's exclusive directory lease; a hostile process already running with the same app-container authority is out of scope. | Authenticated generations still detect replacement and corruption. Reopen this decision before adding App Groups, extensions, externally writable containers, or another process with container access. |
| `DEC-COMMUNITY-001` | **Superseded on 2026-07-15 by `DEC-PRIVATE-ONLY-001`; the identifier is retired and must not be reused.** | The former proposal is preserved only as a concise historical notice in [17](17-community-architecture-and-flows.md). All `DT-COMMUNITY-*`, `FLOW-DT-COMMUNITY-*`, `PS-COMMUNITY-*`, `TEST-COMMUNITY-*`, and `RG-COMMUNITY` contracts are retired and non-normative. |
| `DEC-CANON-001` | DownTimed owns canonical local data. | Provider refreshes and Trakt never overwrite user-authored history or overrides silently. |
| `DEC-WEB-001` | Legacy web is retired as a product. | Repair only if deliberately retained as a loopback migration tool. |
| `DEC-BRAND-001` | Functional parity, original presentation. | No Sofa assets, couch identity, custom icons, distinctive copy, or pixel cloning. |
| `DEC-ACCESS-001` | Accessibility is a release gate. | Accessibility failures block release just like data corruption. |
| `DEC-APPEAR-001` | Respect system light/dark appearance. | Theme selection uses paired light/dark themes and never forces one global mode. |
| `DEC-APPEAR-002` | Library, Enjoying, and Logbook form one native system with lime as the only interface tint. | System typography, semantic surfaces, native tab/navigation chrome, and device appearance remain authoritative; lime does not become a content background, card system, or decorative skin. |
| `DEC-HISTORY-001` | History is event-based. | Repeats create new events/sessions rather than overwriting a single completion date. |
| `DEC-LOG-DATE-001` | A person-selected Quick Log day is a validated proleptic-Gregorian `LocalDate`, captured with the selecting timezone; it is never stored as a fabricated midnight/noon `Date`. Existing timestamped history remains an exact Instant. | `Log Now` captures today's local calendar date once; backdating accepts today or an earlier day, exact retry freezes date and timezone, mixed legacy-Instant/date-only history remains explicit, and SwiftData V3 migrates without guessing old timezone provenance. |
| `DEC-IMPORT-001` | TV Time migration is a data-rescue priority. | Preserve raw source, provenance, IDs, timestamps, rewatches, ratings, and unmatched rows. |
| `DEC-TRAKT-001` | Trakt is optional two-way sync. | It requires its own adapter policy, conflict journal, consent, and disconnect behavior. |

## Explicitly rejected or deferred concepts

| ID | Concept | Status | Reason |
|---|---|---|---|
| `EXC-001` | Household administrators and child profiles | `excluded` | Explicitly superseded; conflicts with single-person ownership. |
| `EXC-002` | Shared spaces and multi-person fused items | `excluded` | Introduces privacy and identity complexity with no current user goal. |
| `EXC-003` | CloudKit shared database / `CKShare` | `excluded` | Private device-to-device sync only. |
| `EXC-004` | Web/PWA product parity | `excluded` | Native app is the product. |
| `EXC-005` | Mac target in this project | `excluded` | Future separate app, if built. |
| `EXC-006` | DownTimed accounts, community/social features, publication, or an app-owned service backend | `excluded` | `DEC-PRIVATE-ONLY-001` makes private local ownership a product boundary, not merely a storage implementation detail. |
| `EXC-007` | Streaming-account or credential sharing | `excluded` | Security, legal, and product mismatch. |
| `EXC-008` | Sofa trade dress and wording | `excluded` | App Review and product-identity risk. |
| `EXC-009` | Automatic AI mutation without confirmation | `excluded` | On-device AI may suggest or prepare changes, never silently execute destructive or external actions. |
| `EXC-010` | Provider metadata as canonical truth | `excluded` | Metadata is cached, replaceable input; user events and overrides remain canonical. |
| `EXC-011` | Appwrite, Supabase, or another mandatory backend-as-a-service | `excluded` | Managed free tiers can pause or change limits, require an external project and operations, and do not provide DownTimed's native offline canonical store. Self-hosting directly violates `DEC-OPERATIONS-001`. |

## Release-scope decision

### `DEC-SCOPE-001` — Player and Planner timing

Status: `decided` on 2026-07-13 — Approach A, tracker-first.

The destination model includes both Player and Planner at full functional
depth. Three release strategies were evaluated:

| Approach | Benefits | Costs and risks |
|---|---|---|
| **A. Tracker-first vertical slice, parity as roadmap** | Fastest route to a trustworthy library, TV Time rescue, iCloud proof, and export. Sync and schema risks are attacked before background audio and travel planning. | First release is intentionally not full Sofa parity; expectations must be explicit. |
| **B. Complete Player and Planner in release one** | Meets literal day-one parity. One public launch narrative. | Multiplies risk: background audio, CarPlay, downloads, maps, weather, reminders, budgets, attachments, and CloudKit all land before the base model is proven. |
| **C. Player-first or Planner-first split** | Lets the user choose the most differentiated advanced module. | Still expands release one and can distort the canonical library around one module. |

Locked release-one boundary: ship the trustworthy tracker loop first—local
library, The Pile and lists, active tracking/Enjoying, event-based Logbook,
staged import, readable export, lossless backup/restore contracts, and the
contained identity/sync prototypes required to make that loop safe. Player and
Planner stay fully specified and traceable as roadmap modules, but neither is
part of the first implementation milestone. Moving either module into release
one requires reopening this decision with an explicit cost and risk review.

### `DEC-CLOUD-V1-SCOPE-001` — Private iCloud in V1

Status: `decided` on 2026-07-18. Private iCloud remains in V1 and the owner
authorizes the isolated development-container proof required by Gate C.

The approved nonshipping proof identifiers are bundle
`app.bizarre.downtimed.cloudspike` and development container
`iCloud.app.bizarre.downtimed.cloudspike`. They authorize only the isolated
proof host. They are not production app/container identifiers and do not
authorize any production capability, entitlement, schema, or deployment.

This decision does not reopen `DEC-CLOUD-001`. Explicit `CKSyncEngine` remains
the only approved private-cloud topology. The retained V1 path requires the
isolated, nonshipping development-container proof before any production
capability, entitlement, container, schema, or release promise.

This authorization does not preselect a production schema, production CloudKit
container, record layout, entitlement, erase policy, anti-resurrection barrier,
or device registry policy. Those remain ordered proof and owner-decision gates. If the
proof cannot enforce the locked local-first, account-isolation, convergence,
and deletion contracts, private iCloud remains blocked rather than silently
substituting managed sync or a hosted backend.

## Architecture decisions requiring prototypes

### `DEC-STORE-001` — Local transactional store prototype comparison

Status: `decided` on 2026-07-17 — Core Data is the selected local transactional
engine. This decision authorizes the engine only. It does not freeze the
production schema or authorize private-cloud topology. The production-factory
gate subsequently passed and now authorizes the thin app's Core Data bootstrap
composition without changing those Gate C limits.

`DownTimedStore` will first prototype SwiftData as the local transactional
adapter, configured with an explicit store URL, no App Group container, and
`cloudKitDatabase: .none`. The `.none` setting is mandatory even after a future
CloudKit entitlement exists: it disables SwiftData's managed CloudKit sync and
keeps `DEC-SYNC-001`'s explicit `CKSyncEngine` adapter as the only private-cloud
delivery path.

One package-owned `@ModelActor` owns the store context. Autosave is disabled;
validated commands use explicit transactions that atomically persist canonical
records, semantic events, projections, eligible outbox intent, and immutable
receipts. SwiftData `@Model` types remain internal to `DownTimedStore` and never
enter SwiftUI, domain/application APIs, routes, exports, or sync mapping. Stable
DownTimed UUIDs remain explicit fields; framework-local persistent identifiers
are not domain or cross-device identity. SwiftData History may wake projections
or diagnostics, but it never replaces the semantic event ledger or outbox.

The SwiftData implementation remains a comparison adapter, not permission to
freeze the final schema. Review found two framework-selection failures:

1. `ModelContainer` migrates the sole live store before DownTimed can run its
   cross-row integrity audit, and SwiftData exposes no verified close plus
   source-preserving staged-adoption sequence. A post-migration audit failure
   can therefore leave the live file advanced without a proven recovery
   generation.
2. The current adapter must materialize every canonical table during launch
   audit and every LogEvent before applying the Logbook limit. That fails the
   representative-load bounded-query gate even though functional projections
   are correct.

`DownTimedCoreDataStore` became the isolated second prototype. Its proven
slice migrates to a new generation URL, audits that inactive generation, then
atomically changes only a small external binding manifest while retaining the
prior source generation. It refuses to overwrite an unknown destination or any
unknown SQLite sidecar, requires an exclusive directory lease across migration,
preserves both verified generations if the manifest commit cannot be proved,
and persists a versioned `preparing`/`verified` migration-attempt journal. A
pending attempt blocks ordinary store opens and migration retries until an exact
attempt is explicitly re-audited and adopted or discarded; discarding first
re-audits the still-bound source. A verified attempt records the Core Data store
UUID plus an unordered set of suffix/size/SHA-256 evidence for every present
SQLite family member. Ephemeral device/inode identity is checked only while
binding an open descriptor to its current path, so a quiescent copied recovery
directory remains valid while a replaced live member is rejected.
A preparing attempt can finalize an already-advanced manifest only after both
generations are re-audited; an unbound preparing attempt with an occupied,
unfingerprinted destination remains blocked rather than guessing ownership.
Generation resolution reports recovery state without silently rebinding to
stale data. Recovery journals include durable `preparing`, `verified`,
`adopting`, and `discarding` phases so an exit inside destination audit or
discard can be retried without guessing ownership. The active-open path
revalidates the manifest under a shared lease that the returned stack retains.
Raw manifest/journal mutation and arbitrary store opens remain internal
candidate mechanics. The slice also proves
explicit context reset/store removal, stack-owned snapshot closure, read-only
verification and active-open audit without a journal-mode mutation, and SQLite
query-generation snapshots that do not straddle a concurrent commit. The
production Core Data factory and application bootstrap now exist and are
composed; the SwiftData adapter remains comparison evidence only. Capture schema
expansion remains blocked on the separate production-schema gate.

#### Gate A: local engine selection — complete

Core Data is selected because current executable evidence includes:

- checked-in generation-bound V1/V2 model and mapping resources with audits;
- bounded Tracker and Logbook destination queries plus stable-ID detail reads;
- shared tracker command/receipt semantics and exact reopen/replay;
- query-generation snapshots and isolated stack/snapshot lifecycle concurrency;
- source-preserving generation migration, explicit adopt/discard recovery,
  descriptor-bound promotion, and copied recovery-directory identity;
- `F_FULLFSYNC`/`fsync` plus directory-durability tests for control-file
  publication and removal;
- real process-exit matrices across full migration/promotion, recovery
  adoption/discard, tracker mutation, semantic failure, and exact receipt replay;
- complete-until-first-user-authentication configuration for the SQLite family,
  control files, staging, and lease artifacts; and
- a query-generation-pinned, bounded diagnostic snapshot whose exact model,
  counts, raw command/outcome bytes, and SHA-256 digest are deterministic.

Current selected-engine host-target evidence is 204 passing Core Data tests.
The complete host package passes 602 tests, and the current iOS simulator
non-UI workspace slice passes 581 tests; macOS-only process-exit cases are
intentionally absent from simulator evidence. Physical-device keybag behavior
and final-schema performance remain later release gates, not reasons to leave
the engine choice ambiguous.

#### Gate B: production generation-bound factory — complete

Core Data is production-composed through a package-owned factory that chooses
one canonical protected root, retains the exclusive lease across preflight and
first installation, retains a shared lease for an opened active stack, publishes
first install durably, and exposes typed states for migration, recovery,
protected data, and legacy review. It accepts no arbitrary production URL and
never treats an unreadable, unknown, or legacy store as an empty first install.
The Release application graph excludes TestSupport.

#### Gate C: production schema and private-cloud topology — blocked

The checked-in V2 model is engine evidence, not the release-one production
schema. Category-specific identity edge cases, metadata-provider selection,
deletion, backup/restore, portable export, final-schema rebuild,
outbox/tombstones, account/device fencing, and the explicit `CKSyncEngine`
topology must be decided and proved before schema freeze. Representative
migration, rebuild, export, cleanup, and restore measurements apply to that
final schema.

A verified older generation is evidence for recovery, not permission to discard
newer unreadable data. An interrupted verified-but-unbound destination must be
adopted or discarded through its exact attempt journal; ordinary retry must not
guess.

The Capture application contract now freezes deterministic child identities and
has a versioned, validating durable command encoding. Its duplicate-preparation
value is deliberately not treated as authorization: the selected repository
must persist the prepared review, reload it by review ID, and atomically compare
the draft digest plus current candidate revisions before any content, item,
placement, session, or LogEvent write. No Capture UI may bypass that check with
a caller-constructed empty candidate list.

The lifetime repository contract is divided by gate:

1. Gate A proves the local engine's all-or-none commit, exact replay, stable
   identity, one-active-session ownership, checked forward migration,
   source-preserving recovery, bounded reads, and configured protection.
2. Gate B proves canonical-root discovery, first install, retained leases,
   typed bootstrap/recovery/protected states, and legacy-family review without
   arbitrary URL or empty fallback.
3. Gate C proves final-schema rebuild/export/restore, outbox and tombstone
   atomicity, explicit-sync crash/replay, account/store/generation quarantine,
   representative-load bounds, and every remote receipt transition.

Rollback ambiguity, migration recovery failure, inconsistent snapshots, or an
invariant that cannot be enforced is a framework-selection failure. Core Data
with query generations is now the required second prototype because migration
recovery and bounded snapshot controls failed in the SwiftData candidate.
Direct SQLite remains a conditional fallback only if a later Core Data-specific
invariant cannot be proved. It is not a parallel production path because its C
interop, mapping, migration, observation, and repair layers would all become
application-owned risk.

Primary references:
[ModelConfiguration](https://developer.apple.com/documentation/swiftdata/modelconfiguration),
[managed CloudKit `.none`](https://developer.apple.com/documentation/swiftdata/modelconfiguration/cloudkitdatabase-swift.struct/none),
[ModelActor](https://developer.apple.com/documentation/swiftdata/modelactor),
[ModelContext transactions and autosave](https://developer.apple.com/documentation/swiftdata/modelcontext),
[SwiftData schema migration](https://developer.apple.com/videos/play/wwdc2025/291/),
[Core Data separate-destination migration](https://developer.apple.com/documentation/coredata/nsmigrationmanager/migratestore%28from%3Atype%3Aoptions%3Amapping%3Ato%3Atype%3Aoptions%3A%29),
[persistent-store coordination](https://developer.apple.com/documentation/coredata/nspersistentstorecoordinator),
and [query-generation pinning](https://developer.apple.com/documentation/coredata/nsmanagedobjectcontext/setquerygenerationfrom%28_%3A%29).

### `DEC-LEGACY-STORE-001` — Prerelease local-store handling

Status: `decided` on 2026-07-17 — disposable only after explicit review.

The legacy prerelease SQLite family is exactly `DownTimedLocal.store` and its
possible `-wal`, `-shm`, and `-journal` members. It contains disposable test
data, not production user data, but its presence is never interpreted as a fresh
install. The production factory must report a typed `legacyReviewRequired`
state without opening, migrating, renaming, deleting, or creating a replacement
store. The protected `.downtimed-store.lock` is the sole artifact the factory may
create during race-safe preflight; it is a coordination file, not a candidate
store artifact. Every detected legacy-family member remains byte-identical.

Deletion requires a dedicated review that names the detected family and makes
clear that the prerelease data will not be migrated. Cancellation leaves every
legacy member untouched; the lease file may remain. Only an explicit confirmed
deletion may remove the exact reviewed family; first-install creation occurs
afterward as a separate durable operation. If both legacy and candidate
artifacts exist, legacy review wins and no automatic reconciliation is attempted.

### `DEC-FIRST-INSTALL-001` — Post-disclosure first installation

Status: `decided` on 2026-07-17 — required privacy/local-data onboarding first.

On first launch or reset onboarding, DownTimed reads only a dedicated bootstrap
receipt location. A missing receipt presents the required ownership and
private-iCloud disclosure without creating, leasing, listing, preflighting,
opening, or mutating the canonical store root. Keeping the disclosed default or
explicitly opting out must commit a versioned, atomically replaced,
complete-until-first-user-authentication protected device-local receipt before
the production store factory may run.

The receipt lives outside the canonical store root so it cannot be mistaken for
a store artifact. It contains the onboarding contract version and reviewed
private-iCloud choice, but no credentials, secrets, provider tokens, library
content, category choices, import payload, or first-capture draft. A protected or
unreadable receipt is a typed unavailable/failure state, never evidence that
onboarding is incomplete. A crash after receipt publication but before first
installation resumes installation on relaunch without replaying the resolved
choice.

After the receipt is durable, the package factory may report first install,
legacy review, protected-data retry, migration/recovery, ready, or redacted
failure. Category selection, migration import, and first capture are optional
post-install setup and cannot delay access to a verified usable local library.
Cloud account lookup, binding, hydration, and replication remain blocked until
both the receipt and a verified local store are ready.

### `DEC-ONBOARDING-RECEIPT-REPAIR-001` — Invalid onboarding-receipt recovery

Status: `decided` on 2026-07-18. Use reviewed in-app repair during the current
prerelease cycle.

Invalid, corrupt, and unsupported receipts are never equivalent to a missing
receipt. No branch may prepare, inspect, open, or mutate the canonical store
root until a valid onboarding receipt is durably present. Repair must present
the required disclosure again, bind the repair command to the exact observed
receipt bytes and digest, re-read and compare that identity immediately before
atomic replacement, abort on any mismatch, and persist only the newly
acknowledged choice.

A protected or temporarily unavailable receipt remains a separate retryable
availability state. Repair never silently replaces it, infers an owner choice,
or touches the canonical store before the replacement receipt is durably
verified.

### `DEC-PROTECTION-001` — Local data-protection behavior

Status: `decided` on 2026-07-16 — complete until first user authentication.

DownTimed explicitly applies
`NSFileProtectionCompleteUntilFirstUserAuthentication` to the selected Core Data
store and the equivalent Foundation protection class to every app-owned
persistence artifact: SQLite database, WAL/SHM or rollback journal, binding
manifest, migration-attempt journal, durable operation staging, migration
staging, and authenticated recovery quarantine. The choice is explicit rather
than inherited from a platform default so tests and future migrations can audit
it.

Before the first device unlock after a boot, opening or mutating protected data
must return a typed protected-data-unavailable result. That state is not
corruption, migration failure, or permission loss, and it never creates an empty
replacement. After the first unlock, the database may remain available across
device relock so opportunistic background refresh, backup, and future private
iCloud delivery can continue. No release claim may imply that relocking makes
the already-unlocked store inaccessible.

Package and simulator tests must verify configured options, file attributes,
typed error mapping, and no-fallback behavior. Final before-first-unlock and
relock behavior remains a physical-device release gate because simulator or
macOS filesystem attributes do not prove iOS keybag enforcement.

### `DEC-LOCAL-THREAT-001` — Local namespace threat boundary

Status: `decided` on 2026-07-16 — trust the app sandbox boundary.

Release one defends against crashes, interrupted writes, stale cooperating app
processes, replaced files, corrupted or unreadable generations, and ordinary
filesystem failures. Its exclusive directory lease coordinates DownTimed
processes. A malicious process that already has the same app-container authority
and deliberately races pathname mutation after validation is outside the threat
model; the residual validated-path-to-deletion race is documented rather than
misrepresented as impossible.

This scope is valid only while persistence remains inside the app-owned
container with no App Group, extension, externally writable store location, or
separate helper process. Introducing any of those capabilities reopens this
decision and blocks destructive namespace operations until the expanded trust
boundary is proved.

### `DEC-SYNC-001` — Explicit local store plus `CKSyncEngine`

Status: `decided` on 2026-07-13.

The user-approved topology is one transactional local canonical store plus an
explicit `CKSyncEngine` adapter for the person's private CloudKit database.
Managed SwiftData/CloudKit synchronization is no longer a competing production
candidate. This preserves local-first acknowledgement, an inspectable durable
outbox, record-level merge policy, account-change quarantine, tombstones,
repair evidence, and backup interoperability.

The disclosure presents private iCloud as enabled by default and explains what
is replicated. Effective binding and replication begin only after the person
acknowledges that disclosure without opting out. Unavailable, restricted,
signed-out, or offline iCloud never blocks the local library. A person can opt
out on the current device under `DEC-SYNC-OPTOUT-001`; the choice does not alter
the independently stored preference on any other device.

The selected adapter must still prove, before schema freeze:

1. two-device offline duplicate creation, relationship edits, delete/edit and
   delete/restore races, account sign-out/replacement, and schema migration;
2. same-zone or equivalent atomic fencing for control epochs and payload
   mutation, immutable receipt adoption after response loss, and retained
   anti-resurrection barriers after payload erasure;
3. account-scoped device registration, exact acknowledgement snapshots,
   bootstrap after missed pushes, lease fencing, server-time takeover, and safe
   recovery when a nonexportable key is lost;
4. representative load, deterministic projection rebuild, complete backup and
   restore, stable-ID verification, observability, and repair tooling.

Failure to prove a required ordering, convergence, or anti-resurrection
guarantee never silently removes that guarantee. If an enforceable
anti-resurrection barrier or equivalent cannot be proved, private iCloud cannot
ship in V1. V1 remains blocked. Removing private iCloud would require a new
explicit scope decision and full reconciliation; it is not an implicit fallback.

Reference: [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine).

### `DEC-SYNC-OPTOUT-001` — Private-iCloud opt-out scope

Status: `decided` on 2026-07-15 — device-only.

Opting out pauses private-iCloud replication only on the current device. Every
other device keeps its own disclosed setting. The preference is device state,
is never replicated through the channel it controls, and cannot delete cloud
data or change another device's preference.

Pending disclosure and explicit opt-out both
block account lookup for replication, binding, hydration, pulls, receipt lookup,
and sends. Local commands continue to commit. Pre-existing cloud work is paused
without deletion or network access; local changes made while opted out are not
silently backfilled. Explicit re-enable must preview and reconcile paused,
response-unknown, remote, and local-only state before delivery resumes.

Deleting data already held in private iCloud is a separate destructive action
with its own scope, confirmation, fencing, and recovery contract. It is never an
implicit consequence of this device-only preference.

### `DEC-META-001` — Metadata provider matrix

Status: `partially decided` on 2026-07-18. The provider-neutral provenance,
field-precedence, and replaceability contract is locked. Category-specific
provider choice, caching/licensing limits, regional behavior, and fixtures remain
prototype-first before inclusion.

No provider may be chosen only because the legacy web prototype used it.
Evaluate per category:

| Category | Identity candidates | Required proof before selection |
|---|---|---|
| Movie / TV | TMDB and alternatives | API/commercial terms, regional metadata, episode/special ordering, image caching, change notifications. |
| Books / audiobooks | ISBN/Open Library/Google Books/Apple catalog candidates | Edition versus work identity, ISBN gaps, regional titles, cover rights, page/audiobook metadata. |
| Games | IGDB/RAWG candidates | Commercial terms, platforms/releases, regional dates, image rules. |
| Music / podcasts | Apple catalog plus RSS | Stable feed identity, redirects, private feeds, episode GUID quality, chapter parsing. |
| Apps | App Store catalog | Storefront/region, removed apps, deep links, cache rules. |
| Custom content | User-authored | No provider dependency; URL canonicalization and editable metadata. |

The provider adapter must expose source, namespace, fetched-at, terms/caching
policy, and raw provenance.

### `DEC-IDENTITY-002` — Work versus edition/release identity

Status: `partially decided` on 2026-07-18. The hierarchy below, local stable IDs,
explicit external-identity tuple, traceable fuzzy-candidate rule, and intentional
keep-separate behavior are locked. Representative category edge cases remain a
required spike before schema freeze.

The model must distinguish:

- abstract work: a novel, film, series, game concept;
- edition/release: ISBN edition, platform release, region cut;
- sequence unit: season, episode, chapter, track;
- user-owned library item;
- repeatable tracking session;
- immutable history event.

Deduplication is impossible to repair later if these are collapsed into a
single `itemId`.

### `DEC-DELETE-001` — Trash and retention

Status: decision required before implementation.

Recommended default:

- soft-delete to Trash for 30 days;
- visible restore and permanent-delete actions;
- tombstone retained long enough to reach every synced device;
- choose whether permanent item/data purge requires a currently verified
  available recovery point or permits an explicit no-recovery acknowledgement;
- history-preserving removal from a list is distinct from deleting the item;
- deleting a category or custom field previews dependent values and exports a
  recovery snapshot before commit;
- account-wide deletion is separate, explicit, and irreversible only after
  backup guidance and typed confirmation.

The owner must choose both the Trash duration and the permanent item/data-purge
recovery rule. Thirty days is a recommendation, not a selected value. Permanent
purge either requires a currently verified recovery point outside the deletion
scope or requires a separately typed exact no-recovery acknowledgement.
`DEC-DELETE-001` owns record-level Trash and permanent item/data purge;
device-, private-iCloud-, and account-scope erase recovery belongs to
`DEC-ERASE-RECOVERY-001`.

### `DEC-BACKUP-001` — Portable backup protection and key recovery

Status: unresolved; blocks backup-format freeze.

Local temporary backups use the platform data-protection class selected by the
security review. That does not decide how a portable file remains protected
after the person saves or shares it. Evaluate and document:

| Approach | Benefit | Cost or failure mode |
|---|---|---|
| Password-encrypted archive with a versioned KDF and cipher suite | Portable outside one Apple account and meaningfully protected at rest. | Forgotten passwords are unrecoverable; import/export compatibility and cryptographic maintenance are product obligations. |
| Apple-account/device-bound encryption | Strong platform key handling and low-friction restore on owned devices. | Weak portability and recovery when the account/device is unavailable; may not satisfy the ownership/export goal. |
| Unencrypted interoperable archive with explicit warning | Maximum long-term portability and inspectability. | Sensitive titles, notes, history, locations, and attachments depend entirely on destination security. |

The table contains three protection-mode choices. If password-encrypted backup
is selected, the owner must separately choose password-only recovery or
separately saved recovery material with a defined format and lifetime. That
recovery-material choice is not a fourth protection mode.

The chosen format must declare its protection mode, algorithms/parameters where
applicable, compatibility range, wrong-key behavior, recovery limits, temporary
file handling, and whether a separate human-readable export has different
protection. DownTimed must never claim a file remains encrypted after a system
share destination transforms or extracts it.

### `DEC-RESTORE-ACCOUNT-001` — Cross-account backup handling

Status: unresolved; blocks cross-account restore implementation.

An authenticated backup manifest identifies its source private-account
namespace with a stable privacy-preserving hash. Ordinary `merge` and `replace`
must reject a mismatch. Choose whether the product:

- rejects all cross-account restore and offers only safe inspection/export; or
- permits a separately named `reviewed seed as new-account import` flow that
  previews every collision, strips the source cloud binding, outbox/delivery
  intent, device-registration/control state, and source generation authority,
  creates a new target generation, and requires explicit confirmation.

There is no automatic cross-account merge, and the second choice is not an
ordinary restore alias.

### `DEC-ERASE-RECOVERY-001` — Recovery point before irreversible erase

Status: unresolved; blocks final erase confirmation copy and gate.

Choose one exact policy:

- require the person to select and protect at least one currently verified
  recovery point outside the deletion scope through terminal completion; or
- permit a separately typed `proceed without a protected recovery point` choice.
  That permissive choice must distinguish `no recovery point survives` from
  `surviving recovery points exist but I am deliberately not protecting one`;
  neither may be inferred from dismissal or a generic erase confirmation.

A backup stored in an app-owned iCloud container/zone included in the erase
manifest does not survive and cannot satisfy the protected-recovery gate. The
preview must show exact surviving and non-surviving points and the selected
typed choice either way. If a protected point disappears after partial deletion,
replacement may protect only a verified point covering the complete original
pre-erase snapshot. Under the permissive policy, proceeding after partial
deletion requires a stronger separately typed acknowledgement naming exact
already-deleted and remaining counts; under the strict policy, absence of a
complete replacement blocks further destruction.

### `DEC-DEVICE-ERASE-QUARANTINE-001` — Local recovery after “erase this device”

Status: unresolved; blocks the terminal device-erase state.

One local-retention choice is always required:

1. true erase with no app-retained quarantine; or
2. bounded encrypted recovery quarantine with different completion wording.

Because private iCloud remains in V1, a second independent choice is required:
post-cleanup behavior is either a fresh empty cloud-unbound store with a separate
explicit restore action, or automatic reconnect and redownload named “clear
local data and redownload from iCloud,” never device erasure.

If bounded recovery is selected, the artifact/key must be created, reopened, and
count-verified before reset; ordinary device cleanup finishes first. The person can
then wait, publish a protected restore-compatible recovery archive, restore into a
new local-only generation, or explicitly purge. Restore is a distinct terminal
`recoveredToLocalOnlyByExplicitChoice`, never device-erased, and its retained
artifact/key survives until later explicit purge or truthful missing/corrupt
reconciliation. That later cleanup binds immutable recovery provenance rather than
a mutable content digest, so it cannot delete edits made after recovery. A missing
or corrupt artifact/target is disclosed as not recovered and can satisfy cleanup
only with exact owner-scoped damage/absence evidence; it is never relabeled as a
successful recovery or person-authorized purge.

### `DEC-ERASE-BARRIER-001` — Offline-device anti-resurrection barrier

Status: unresolved technical/privacy policy; blocks V1 private iCloud.

Safe deletion across an offline old device requires a minimal noncontent cloud
control barrier or equivalent enforceable server generation fence after payload
zones are deleted. It may retain only a random generation, deletion time, and
retention horizon—no titles, history, identifiers, or person profile. If policy
requires deleting even this barrier immediately and no equivalent enforcement
exists, the product cannot promise that an old offline device will not recreate
the erased cloud payload; implementation must be blocked rather than hide that
limitation.

The architecture decision must additionally choose and prove the erase
coordinator contract. The modeled safe contract atomically publishes the first
barrier with a random coordinator owner, monotonic fencing token, server-derived
expiry, and a nonidentifying public verifier for an operation-scoped
nonexportable private key. Every inventory read, batch, checkpoint, renewal,
completion, and cancel is bound to that owner/token/revision and signed by that
key; a stale owner cannot continue after a higher fenced takeover. This is a
required property, not an assumption that CloudKit supplies it automatically.

One narrow exception is needed to avoid circular takeover authorization: before
a new owner exists, a currently authenticated system account may obtain a
read-only, server-fenced takeover preview of the barrier, accepted receipts, and
remaining inventory. That observation authorizes no mutation and is never used
directly to delete. After takeover CAS installs the new owner/token/verifier, the
new key must repeat the authoritative inventory/receipt read under its signed
lease; any difference requires a fresh signed reconfirmation before a deletion
batch. The spike must prove both capabilities and their ordering.

`DEC-DEVICE-REGISTRY-001` exclusively owns registration retirement eligibility,
any inactivity policy, and authenticated recovery authority when no active
registration remains. `DEC-ERASE-BARRIER-001` consumes that approved authority
and owns only its binding to erase-coordinator lease, takeover, expiry,
inventory reread, reconfirmation, and response-loss behavior. It may not invent,
expand, or independently redefine registry retirement authority.

Choose the exact coordinator use of that authority and recovery story before
implementation:

- whether a currently active registration is sufficient only for generations
  whose exact old-work freeze and proof key are locally available;
- how the separately authenticated, nonreplayable person/system-account
  recovery authority selected by `DEC-DEVICE-REGISTRY-001` is bound to takeover
  when no active registration remains;
- how that authority participates in the same account-epoch CAS without an
  app-owned reusable cloud credential;
- whether takeover is allowed only after authenticated server-time expiry or an
  explicit signed owner handoff;
- how a response-lost takeover whose nonexportable lease key is later missing is
  surfaced, allowed to expire, and replaced only by a fresh reviewed takeover;
- and the disclosed lease/receipt/control-barrier retention horizons.

Cancellation is a separate terminal outcome, not successful erase: it is
allowed only while the server proves zero deletion batches were accepted, keeps
the cloud payload quarantined in the retired generation, and returns every
device to writable local-only. After any accepted deletion, recovery/takeover
may only finish the frozen erase or remain visibly blocked. If these guarantees
cannot be implemented and tested, private iCloud cannot ship in V1.
Private-iCloud erase cannot remain as a separately weakened promise.

### `DEC-DEVICE-REGISTRY-001` — Active-device acknowledgement and retirement

Status: unresolved technical/privacy policy; blocks V1 private iCloud,
acknowledgement-gated terminal history, and permanent purge.

Choose the privacy-minimal private-cloud control-plane policy for registered
devices: how a random device registration generation becomes active, how a
lost/offline device is explicitly retired, whether any disclosed server-time
inactivity horizon may retire it, and how a person can inspect/reverse a pending
retirement before its fence becomes effective. Also choose the authenticated
device-proof mechanism, offline `pendingLocal` registration promotion/rotation,
and the narrow lifecycle of a nonexportable control-proof key during combined
erase. The sync spike must identify the exact authenticated, monotonic CloudKit
ordering/fence primitive used for target publication, record origin, ACK
observation, and retirement across every involved zone; client wall clock,
record modification date, or an assumed global order is insufficient. If the
selected topology cannot supply or construct that fence, acknowledgement-gated
finalization remains blocked. The server/cloud registration record may contain only
a random device ID/generation, server lifecycle pending/active/retired state,
nonsecret unidentifying public verification material, server fence/times, and
control acknowledgements—never device name, titles, history, account profile,
private key, opaque key handle, local verifier-plan metadata, or reusable content/
cloud credential. `pendingLocal`, `retirementPending`, and
`activeRegistrationKeyLost` are protected local-overlay states only and must never
be serialized to the network; the server remains active until an authenticated
retirement transition is accepted. A retired generation's later writes must be rejected or isolated;
silently dropping it from the required acknowledgement vector, inferring ACK
from absence, or accepting an unauthenticated ACK/retirement is not allowed.

If inactivity-based retirement is selected, this decision must name the exact
server-time inactivity horizon and exact pending-retirement inspection/reversal
window. “No inactivity-based retirement” is a distinct valid choice. Code,
schema, or tests may not infer a missing duration.

The chosen policy must also decide the following protocol details explicitly.
Registration identity is account-scoped and survives replaceable local-store and
cloud-content generations; offline commands bind to one durable `pendingLocal`
ID/generation without Keychain or network work. Promotion or rotation installs
an immutable verifier for that exact generation and must CAS the current account
control epoch, so a registration racing an erase barrier is either included in
the target snapshot or rejected after it. Every target persists its exact
publication fence, registry-policy version, and ID/generation/verifier set;
retry never recaptures it under a newer policy. Device-only erase must retire an
active registration—or remain cleanup-pending—before it can be called verified.
Private-iCloud erase must publish a privacy-minimal authenticated completion
that lets every remotely frozen device discard the retired binding/key and
resume as writable local-only without embedding a device list in that record.

Activation, rotation, retirement, ACK, coordinator takeover, cancellation, and
completion each need a deterministic immutable operation receipt retained long
enough for response-loss adoption. Receipt lookup happens before current-key or
current-registration validation: a later rotation/retirement cannot make a
previously accepted operation unreconcilable. Every remotely returning device
must run an authenticated device-global control bootstrap before ordinary
content pull/push, atomically freeze the exact old binding, quarantine its old
work, and create its scoped ACK/retirement/not-required disposition plus terminal
poll even if no current registration exists.

A `retired` or `retirementPending` generation is never silently reused by
restore, reinstallation, or cloud rejoin. Those paths remain local/cloud-work
blocked until a separately reviewed re-registration creates a new generation
against an open account epoch. The decision must state which local artifacts
survive only for ACK/retirement or coordinator continuation, and require their
verified deletion at terminal completion, cancellation, or takeover loss.

### `DEC-BUSINESS-001` — Functional access and purchase policy

Status: `decided` on 2026-07-15.

All functional DownTimed features remain free. A future purchase may be
cosmetic or a voluntary supporter purchase only; it may not change domain
capability, data meaning, interoperability, or behavior between devices.

No purchase may gate or degrade:

- lists, Smart Lists, custom fields, capture, tracking, Logbook, Stats, search,
  automation, or any other functional workflow;
- reading, editing, repairing, cleaning up, importing, exporting, backing up, or
  restoring a person's data;
- private-iCloud sync, provider interoperability, or cross-device semantic
  consistency;
- accessibility, privacy, security, or recovery behavior.

### `DEC-FIELD-TYPES-001` — Initial custom-field value types

Status: `decided` on 2026-07-15.

The initial exhaustive custom-field value types are text, number, date, link,
checkbox, single select, and multi select. Definitions, values, option identity,
validation, import/export, and migration remain typed and versioned.

Currency and formula custom fields are deferred. They may not enter the schema,
UI, import contract, or Smart List grammar until separately approved designs
cover currency provenance/conversion and formula dependencies/evaluation/errors.

### `DEC-RATING-TARGETS-001` — Rating ownership targets

Status: `decided` on 2026-07-15.

Ratings may target `LibraryItem`, `TrackingSession`, or `LogEvent`. Direct
checkpoint, episode, chapter, track, level, or other component ratings are
deferred. `DEC-RATING-001` fixes the optional five-star, half-step first-party
display model; it cannot expand the target union implicitly.

### `DEC-LIST-PACKAGE-001` — Independent sent-list package

Status: `decided` on 2026-07-15.

DownTimed supports a versioned portable list package that the recipient imports
as an independently owned copy. The package preserves portable list structure,
ordering, and item identity evidence needed for staged duplicate review. Import
creates recipient-owned identities, reuses an existing local match only through
the import review contract, and never creates synchronization or a relationship
between sender and recipient. Later edits on either side cannot affect the
other copy.

Creation and import use main-app file and system sharing surfaces. An inbound
Share Extension, App Group, or related entitlement remains unapproved under
`DEC-SYSTEM-EXTENSIONS-001`.

### `DEC-READER-001` — Pocket-style Reader boundary

Status: `decided` on 2026-07-15 — deferred.

Release one may capture, organize, track, annotate, and reopen web links, but it
does not extract or store an offline article body, implement reader rendering,
highlights, reading-position resume, or text-to-speech. A future Reader requires
a separate rights, extraction, revision, storage, anchor, speech, accessibility,
and export architecture decision before schema or UI work begins.

### `DEC-INTELLIGENCE-001` — Ask DownTimed and model boundary

Status: `decided` on 2026-07-15 — deferred.

Ask DownTimed and any Foundation Models integration are outside release one.
No model dependency, prompt authority, model-derived persisted field, or Ask
surface enters the production schema or navigation. Existing deterministic
search, Smart List, and explainable resurfacing contracts remain model-free.
Reopening requires device/language availability, privacy, deterministic
fallback, evaluation, confirmation, and migration decisions.

## Feature-policy decisions

These choices do not prevent destination modeling, but they block the affected
release contract and final copy.

### `DEC-PLAYER-LOG-001` — Podcast played-to-Logbook default

Status: `deferred` with Player under `DEC-SCOPE-001`; not a release-one gate.

Before Player enters a future milestone, choose whether natural/explicit podcast
completion adds a Logbook occurrence by default, never does so automatically,
or asks during onboarding. In every approach, the setting is visible globally
and overridable per show; archive, skip, download deletion, and seek-to-end never
imply a Logbook event. No release-one schema or workflow waits on this choice.

### `DEC-SEARCH-001` — Tokens, browsing, and trending

Status: `decided` on 2026-07-15.

Release one provides local-first search with typed filters and category
browsing. Results group local items, lists and groups, tags, notes, and Logbook
context ahead of clearly disclosed provider discovery. Every result explains
why it matched. A generic network-backed Trending lane is excluded from release
one until a specific provider, its terms and privacy behavior, a disabled state,
and a verified user job are separately approved. Local search never depends on
provider availability.

The iPhone audit verified transient global search, catalog detail, and explicit
destination selection, but its empty-query capture showed no visible trending
rows. The installed Mac Catalyst 5.2.1 build showed Trending Movies and
Trending TV Shows. Top Books was not live-observed. Trending availability,
loading behavior, and cross-platform parity therefore remain unresolved. This
does not decide whether DownTimed should make network-backed trending part of
release one. Sofa's “from any surface” and `Command-K` claims remain official
source evidence where that exact entry path was not exercised live.

### `DEC-RATING-001` — Default rating model

Status: `decided` on 2026-07-15.

Release one provides an optional first-party five-star rating with half-star
increments. Rating is always skippable and never blocks completion or logging.
`RatingEvent` preserves the raw value, scale, target, source, provenance, and
correction lineage, distinguishes unrated from zero, and remains private.
`DEC-RATING-TARGETS-001` limits release-one owners to `LibraryItem`,
`TrackingSession`, and `LogEvent`; component and checkpoint ratings remain
deferred.

### `DEC-BACKUP-SCHEDULE-001` — Backup automation policy

Status: `decided` on 2026-07-15, with portable-backup encryption and key
recovery still gated by `DEC-BACKUP-001`.

The default destination is the app-owned `DownTimed Backups` location in iCloud
Drive. When canonical data changed, the app attempts at most one verified backup
per day while active; background execution is opportunistic and is never
presented as guaranteed by iOS. Retention keeps 7 verified daily, 4 verified
weekly, and 12 verified monthly recovery points. Cleanup never removes the last
verified compatible recovery point automatically. Insufficient storage pauses
creation without deleting existing verified points. Settings expose history,
Create Now, verification, exclusions, automation limits, and recovery results.

### `DEC-LOCALIZATION-001` — Launch languages

Status: unresolved for the launch-language set. The base-English localization
foundation is implemented and verified.

Choose English-only launch or a reviewed set of localized languages. Regardless
of launch scope, all copy is externalized, dates/numbers/units are locale-aware,
identity keys are language-neutral, bidirectional content is safe, and the RTL
test matrix remains executable before adding an RTL locale.

Current implementation evidence: `DownTimedFeature` owns a reviewed 308-key
English string catalog, including 13 plural rule sets, with 308 generated
resource symbols used by 337 production call sites. Exact source/catalog key,
default, comment, and dynamic-template parity is fail-closed in package tests;
the catalog compiles through `xcstringstool`. Explicit-locale tests cover date
order, native digits, bidirectional isolation, localized list conjunctions,
search keywords, and locale-aware casing. The last complete package baseline
passes 682/682. After later narrow UI edits, all 185 Feature tests pass; complete
package and workspace reruns remain pending. This evidence selects no launch
language beyond establishing the required base-English source.

### `DEC-SYSTEM-EXTENSIONS-001` — Widget and Share-extension boundary

Status: `deferred` beyond release one; no extension target, App Group, or related
entitlement is approved for the current milestone.

Release one contains no widget, control, or Share extension. A later approval
must name the exact targets, App Group identifier,
minimal shared fields, protection class, account/store namespace, command
authority, cleanup lifecycle, privacy-manifest impact, and entitlement review.
Until then the app target remains entitlement-free for these capabilities;
system entry uses the main app, App Intents, Spotlight, deep links, and native
in-app sharing only.

## Content-type scope

### Built-in categories

Destination coverage:

- movie;
- TV show, season, and episode;
- book and audiobook;
- video game and platform release;
- music album and track where catalog support allows;
- podcast, season where present, and episode;
- app;
- board game;
- web link/article/video;
- custom category and custom item.

Under `DEC-READER-001`, web content remains link-backed tracking in release one;
the category does not imply offline-body extraction or a Reader.

Built-in category availability may be toggled, but disabling a category hides
entry points; it does not delete existing items.

### Custom categories

A custom category has:

- stable identifier;
- user-visible name and symbol;
- optional default artwork shape;
- default tracking mode;
- custom field assignments;
- Smart List/grouping availability;
- optional Planner/Enjoying visibility;
- deletion policy with dependency preview.

## Product language model

Names below are working DownTimed vocabulary, not copied UI strings.

| Concept | Working term | Semantic meaning |
|---|---|---|
| Inbox | Pile | Untriaged placement, not a consumption status. |
| Active consumption | Enjoying | Derived surface of active tracking sessions. |
| Planned consumption | Backlog | A placement/query concept, not necessarily one global status. |
| Historical occurrence | Log event | An immutable semantic event with an effective date. |
| Repeat | New session | Rewatch/reread/replay/relisten without destroying prior history. |
| Give up | Abandoned / did not finish | End a session at current progress; optional Logbook event. |
| Hide from active surfaces | Archive | Recoverable visibility choice. |
| Remove | Trash | Soft deletion with restore window. |

Final copy must be tested for clarity and legal distinctiveness.

## Orthogonal state model

The legacy `backlog → current → done` enum is insufficient. DownTimed uses
separate state owners:

```mermaid
flowchart TB
  Item["LibraryItem<br/>exists / archived / trashed"]
  Placement["Placement<br/>PileEntry or one/more ListEntries"]
  Session["TrackingSession<br/>planned / active / paused / ended"]
  Progress["Progress events<br/>counter / checkpoints / journal / quick log"]
  Playback["Podcast PlaybackState<br/>queue / position / played / skipped"]
  Planner["PlannerEntry<br/>scheduled / completed / cancelled"]
  History["LogEvent projection"]

  Item --> Placement
  Item --> Session
  Session --> Progress
  Item --> Playback
  Item --> Planner
  Progress --> History
  Playback --> History
  Planner --> History
```

This prevents a list move from changing consumption state, a Logbook edit from
destroying list placement, and a podcast download from implying completion.

## Critical user journeys

| Flow | Required outcome |
|---|---|
| `FLOW-DT-ONBOARD-001` | Launch locally even without iCloud; explain sync state without blocking access to local data. |
| `FLOW-DT-CAPTURE-001` | Capture from search, main-app URL/file handling, manual input, Shortcut, or import into a reviewable destination. A future inbound Share Extension remains gated by `DEC-SYSTEM-EXTENSIONS-001`. |
| `FLOW-DT-TRIAGE-001` | Move or copy from Pile to lists without mutating item history. |
| `FLOW-DT-TRACK-001` | Start any of five tracking modes, change mode safely, pause, resume, abandon, or complete. |
| `FLOW-DT-TV-001` | Track episodes/seasons, hide spoilers, backdate, watch-through-here, and resurface new content. |
| `FLOW-DT-COMPLETE-001` | Resolve partial completion explicitly and append a Logbook event exactly once. |
| `FLOW-DT-REPEAT-001` | Create a new session/event while preserving the original occurrence. |
| `FLOW-DT-PLAYER-001` | Discover/follow/queue/download/play/interrupt/resume/archive/log a podcast episode. |
| `FLOW-DT-PLAN-001` | Create and manage events, tasks, notes, trips, releases, reminders, and attachments. |
| `FLOW-DT-IMPORT-TV-001` | Preserve a raw TV Time export, stage/match/review/commit/resume/undo, and reconcile counts. |
| `FLOW-DT-TRAKT-001` | Authorize, preview initial merge, sync deltas, inspect conflicts, disconnect safely. |
| `FLOW-DT-CLOUD-001` | Make offline edits, sync later, surface errors, merge or resolve conflicts, and handle account changes. |
| `FLOW-DT-BACKUP-001` | Create, verify, export, and restore a complete backup without silent loss. |
| `FLOW-DT-DELETE-001` | Remove placement, archive, trash, restore, or permanently delete as distinct choices. |

## Quality attributes

### Privacy

- No DownTimed account, social graph, community, publication surface, or
  app-owned backend exists. Private iCloud and replaceable provider adapters do
  not create cross-person authority.
- Personal companions are private contextual references, not content credits,
  accounts, shared participants, or synchronized social identities. Optional
  Contacts resolution is permission-gated and device-local.
- Private CloudKit database only.
- Tokens in Keychain, never a canonical persistence adapter or export.
- Local and exported attachments receive data-protection appropriate to their
  sensitivity.
- Analytics are opt-in if added; no content titles or notes leave the device
  without explicit disclosure.

### Offline and resilience

- Local transactions remain available without network or iCloud.
- Background work is resumable and idempotent.
- The UI distinguishes queued, syncing, synced, needs attention, and failed.
- Catalog outages never prevent access to saved local data.
- Sync or import failures preserve source files and work ledgers.

### Performance

Initial budgets to validate with representative devices:

- warm navigation response under 100 ms for cached local data;
- common local mutation acknowledgement under 150 ms;
- no unbounded list fetch or render;
- searchable 10,000-item library without blocking the main actor;
- 2,000-row import resumable across termination;
- queue and Logbook queries paginated;
- artwork decode/caching never blocks scrolling.

These are target budgets, not current measurements.

### Accessibility

- 44 by 44 point default touch targets.
- Text reflows through the largest accessibility sizes.
- Status and progress use text/shape in addition to color.
- Reduce Motion removes nonessential transforms and celebration motion.
- Reduce Transparency keeps functional chrome legible.
- Focus is trapped and restored for modal work.
- Every reorder, drag, swipe, and context-menu action has a non-gesture
  alternative.

## Decision gates before schema and milestone freeze

### Before architecture/schema freeze

The following must be resolved or proven in this order:

1. Gates A and B are complete: `DEC-STORE-001` selects Core Data, and the
   production factory plus `DEC-LEGACY-STORE-001` bootstrap contract pass without
   freezing the schema.
2. The decided `DEC-ONBOARDING-RECEIPT-REPAIR-001` path is implemented and
   verified before release handling can mutate an invalid receipt.
3. `DEC-CLOUD-V1-SCOPE-001` retains private iCloud in V1. Validate the selected
   `DEC-SYNC-001` local-store plus `CKSyncEngine` topology and the decided
   device-only `DEC-SYNC-OPTOUT-001` settings state before any production
   capability, entitlement, container, schema, or release promise.
4. Prove `DEC-IDENTITY-002` category edge cases against its locked identity
   hierarchy and deduplication contract.
5. Prove category-specific behavior against `DEC-META-001`'s locked generic
   provenance/precedence contract; individual providers remain replaceable and
   need not all be selected to freeze local identity.
6. `DEC-DELETE-001` tombstone, trash, and retention policy.
7. `DEC-BACKUP-001` portable backup protection and recovery policy.
8. `DEC-RESTORE-ACCOUNT-001`, `DEC-ERASE-RECOVERY-001`,
   `DEC-DEVICE-ERASE-QUARANTINE-001`, `DEC-ERASE-BARRIER-001`, and
   `DEC-DEVICE-REGISTRY-001` restore/erase account boundary, surviving recovery,
   terminal cleanup, write-fence, and active-device acknowledgement policy.
Production schema freeze before every applicable unresolved gate in this list
risks irreversible migration and sync debt. Cloud topology, the device-erase
post-cleanup cloud axis, the barrier, and device-registry requirements apply
because `DEC-CLOUD-V1-SCOPE-001` retains private iCloud. None may be omitted
informally. Pure domain and in-memory
vertical-slice work does not wait on cloud prototype evidence.

### Before release milestone and marketing freeze

`DEC-SCOPE-001` is resolved: release one is the tracker-first vertical slice.
`DEC-BUSINESS-001` is resolved: functional capability remains free, and future
cosmetic/supporter purchases cannot change the release contract.
`DEC-SYSTEM-EXTENSIONS-001` becomes a release gate only for a milestone that
includes a widget, control, Share extension, App Group, or related entitlement.

This milestone gate does not block the destination schema merely because its
commercial packaging is unresolved. Any later decision
that would change canonical record meaning must return through the architecture
gate rather than entering as entitlement or marketing state.
