# Scope, Boundaries, and Decision Register

## Product definition

DownTimed is a private, single-person downtime organizer for iPhone and iPad.
It helps one person capture things they may want to enjoy, organize them,
track active experiences, remember history, plan future downtime, optionally
listen to podcasts, and move their own data between services without surrendering
canonical ownership.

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
  Core --> Out["Portable export and backup"]

  Shared["Households / shared spaces"]:::excluded
  Web["Web product"]:::excluded
  Mac["Mac target"]:::excluded

  classDef excluded fill:#eee,stroke:#888,stroke-dasharray: 5 5,color:#555
```

## Locked decisions

| Decision | Locked result | Consequence |
|---|---|---|
| `DEC-PLATFORM-001` | iOS and iPadOS only. | No Mac-specific shell, menu system, or persistence requirement enters this project. |
| `DEC-PLATFORM-002` | SwiftUI-first and Apple-native. | Use `NavigationStack`, `NavigationSplitView`, system search, menus, sheets, keyboard commands, drag/drop, widgets, App Intents, Spotlight, and accessibility APIs. |
| `DEC-PLATFORM-003` | Minimum deployment target is iOS 26.0 and iPadOS 26.0. | Use the installed Xcode 27 SDK with availability-safe newer APIs and verify the oldest supported runtime before release. |
| `DEC-IDENTITY-001` | One person per private app instance. | No user/household/role permission graph is required inside the domain. |
| `DEC-CLOUD-001` | Private iCloud only. | No shared database, `CKShare`, family workspace, or cross-person conflict semantics. |
| `DEC-CANON-001` | DownTimed owns canonical local data. | Provider refreshes and Trakt never overwrite user-authored history or overrides silently. |
| `DEC-WEB-001` | Legacy web is retired as a product. | Repair only if deliberately retained as a loopback migration tool. |
| `DEC-BRAND-001` | Functional parity, original presentation. | No Sofa assets, couch identity, custom icons, distinctive copy, or pixel cloning. |
| `DEC-ACCESS-001` | Accessibility is a release gate. | Accessibility failures block release just like data corruption. |
| `DEC-APPEAR-001` | Respect system light/dark appearance. | Theme selection uses paired light/dark themes and never forces one global mode. |
| `DEC-APPEAR-002` | Library, Enjoying, and Logbook form one native system with lime as the only interface tint. | System typography, semantic surfaces, native tab/navigation chrome, and device appearance remain authoritative; lime does not become a content background, card system, or decorative skin. |
| `DEC-HISTORY-001` | History is event-based. | Repeats create new events/sessions rather than overwriting a single completion date. |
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
| `EXC-006` | Social feed, public reviews, followers | `excluded` | Not part of the private organizer thesis. |
| `EXC-007` | Streaming-account or credential sharing | `excluded` | Security, legal, and product mismatch. |
| `EXC-008` | Sofa trade dress and wording | `excluded` | App Review and product-identity risk. |
| `EXC-009` | Automatic AI mutation without confirmation | `excluded` | On-device AI may suggest or prepare changes, never silently execute destructive or external actions. |
| `EXC-010` | Provider metadata as canonical truth | `excluded` | Metadata is cached, replaceable input; user events and overrides remain canonical. |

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

## Architecture decisions requiring prototypes

### `DEC-SYNC-001` — Managed SwiftData sync versus explicit CloudKit sync

Status: `prototype-first`.

Apple's managed SwiftData/CloudKit path is attractive for a private app, but
its schema constraints are product constraints:

- CloudKit cannot enforce SwiftData unique attributes.
- CloudKit requires relationships to be optional because relationship changes
  are not processed atomically.
- `deny` delete rules are unavailable under managed sync.
- remote propagation timing is indeterminate.

An explicit `CKSyncEngine` design offers an outbox, record-level merge control,
account-change handling, tombstones, and inspectable conflict policy, but it
creates substantial engineering and operational responsibility.

Required spike:

1. Implement the same tiny schema under both approaches:
   `ContentRecord`, `LibraryItem`, `ListEntry`, `ProgressEvent`, and tombstone.
2. Test two-device offline duplicate creation, relationship edits, delete/edit
   races, account sign-out, account replacement, and schema migration.
3. Measure implementation complexity, failure observability, repairability,
   and backup interoperability.
4. Prove or reject one same-zone atomic layout for control-epoch CAS plus payload
   mutation, immutable operation-receipt lookup after response loss, and a
   retained control barrier after payload erasure. Do not infer cross-zone order
   from modification dates, push arrival, or client wall clocks.
5. Prototype account-scoped registration activation/rotation/retirement, exact
   ACK snapshots, remote bootstrap after a missed push, coordinator-lease fencing,
   server-time expiry/takeover, and a lost nonexportable lease-key recovery path.
   Record which guarantees come from CloudKit itself and which would require an
   additional trusted service; if the required admission fence cannot be built in
   the private-database topology, the affected purge/erase promise is unavailable.
6. Freeze the persistence topology before the full schema.

References: [Apple SwiftData sync constraints](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) and [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5).

### `DEC-META-001` — Metadata provider matrix

Status: `prototype-first`.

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

Status: `prototype-first`.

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
  previews every collision, strips the source cloud binding/outbox, creates a
  new target generation, and requires explicit confirmation.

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

Choose exactly one disclosed policy:

- true device erase removes the prior local store with no app-retained recovery
  quarantine after verified cleanup; or
- an explicitly selected, bounded encrypted local recovery quarantine remains
  for a declared duration, in which case the UI must not describe the action as
  complete device erasure until that quarantine is purged.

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

Also choose the post-cleanup cloud behavior. The recommended true-erase path
leaves a fresh empty cloud-unbound store and offers a separate explicit restore
from the unchanged private cloud. If the product instead reconnects and
rehydrates automatically, the command must be renamed and described as “clear
local data and redownload from iCloud,” not “erase this device.” The preview,
terminal receipt, and tests must reflect the selected meaning.

### `DEC-ERASE-BARRIER-001` — Offline-device anti-resurrection barrier

Status: unresolved technical/privacy policy; blocks private-iCloud erase.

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

Choose the exact takeover authority and recovery story before implementation:

- whether a currently active registration is sufficient only for generations
  whose exact old-work freeze and proof key are locally available;
- what separately authenticated, nonreplayable person/system-account recovery
  authority—if any—may retire a truly unreachable registration or take over when
  no active registration remains;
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
cannot be implemented and tested, private-iCloud erase must not ship.

### `DEC-DEVICE-REGISTRY-001` — Active-device acknowledgement and retirement

Status: unresolved technical/privacy policy; blocks acknowledgement-gated
terminal history, permanent purge, and private-iCloud erase.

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

### `DEC-BUSINESS-001` — Feature entitlement model

Status: unresolved.

DownTimed must not accidentally inherit Sofa's free/paid boundaries. If
monetization exists, entitlements must never:

- make a person's existing data unreadable;
- disable export or restore;
- strand locally downloaded audio without a cleanup path;
- hide accessibility behavior;
- cause synced devices to interpret the same record differently.

## Feature-policy decisions

These choices do not prevent destination modeling, but they block the affected
release contract and final copy.

### `DEC-PLAYER-LOG-001` — Podcast played-to-Logbook default

Status: unresolved.

Choose whether natural/explicit podcast completion adds a Logbook occurrence
by default, never does so automatically, or asks during onboarding. In every
approach, the setting is visible globally and overridable per show; archive,
skip, download deletion, and seek-to-end never imply a Logbook event.

### `DEC-SEARCH-001` — Tokens, browsing, and trending

Status: live Sofa verification complete; DownTimed provider/privacy policy is
unresolved.

Global local-first search is required. Decide whether launch also includes
typed search tokens, category browsing, or externally sourced trending rows.
Trending must disclose provider/network use, work when disabled, and never be
required for local search. The current recommendation is to omit trending from
the first slice unless it serves a verified job with acceptable provider terms.

The 2026-07-13 live iPhone-mirroring audit verified that current Sofa has no
Search tab: Search opens as a transient global surface, an empty query shows
Trending Movies, Trending TV Shows, and Top Books, and query results can open a
catalog detail before choosing The Pile, Logbook, an existing list, or a new
list. That observed reference behavior resolves the Sofa research question; it
does not decide whether DownTimed should make network-backed trending part of
release one. Sofa's “from any surface” and `Command-K` claims remain official
source evidence where that exact entry path was not exercised live.

### `DEC-RATING-001` — Default rating model

Status: unresolved.

Choose an optional first-party rating field with a configurable display scale,
or make ratings entirely user-defined custom fields. Either choice retains raw
value/scale/provenance in `RatingEvent`, distinguishes zero from unrated, and
does not create a public review model.

### `DEC-BACKUP-SCHEDULE-001` — Backup automation policy

Status: unresolved.

Choose supported destinations, manual versus best-effort scheduled creation,
cadence, retention, low-storage behavior, background limitations, and how the
app proves the most recent file is verified. A scheduled attempt must not be
presented as guaranteed execution by iOS, and cleanup must never delete the
last verified recovery point silently.

### `DEC-LOCALIZATION-001` — Launch languages

Status: unresolved.

Choose English-only launch or a reviewed set of localized languages. Regardless
of launch scope, all copy is externalized, dates/numbers/units are locale-aware,
identity keys are language-neutral, bidirectional content is safe, and the RTL
test matrix remains executable before adding an RTL locale.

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
| `FLOW-DT-CAPTURE-001` | Capture from search, share sheet, URL, manual input, Shortcut, or import into a reviewable destination. |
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

- No account graph inside the app.
- Private CloudKit database only.
- Tokens in Keychain, never SwiftData or export.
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

The following must be resolved in this order:

1. `DEC-SYNC-001` persistence/sync topology spike.
2. `DEC-IDENTITY-002` identity hierarchy and deduplication contract.
3. `DEC-META-001` provider/caching matrix.
4. `DEC-DELETE-001` tombstone, trash, and retention policy.
5. `DEC-BACKUP-001` portable backup protection and recovery policy.
6. `DEC-RESTORE-ACCOUNT-001`, `DEC-ERASE-RECOVERY-001`,
   `DEC-DEVICE-ERASE-QUARANTINE-001`, `DEC-ERASE-BARRIER-001`, and
   `DEC-DEVICE-REGISTRY-001` restore/erase account boundary, surviving recovery,
   terminal cleanup, write-fence, and active-device acknowledgement policy.
Schema work before gates 1–4 risks irreversible migration and sync debt.

### Before release milestone and marketing freeze

`DEC-SCOPE-001` is resolved: release one is the tracker-first vertical slice.
The remaining milestone gate is `DEC-BUSINESS-001`, if monetization is included.

This milestone gate does not block the destination schema merely because its
commercial packaging is unresolved. Any later decision
that would change canonical record meaning must return through the architecture
gate rather than entering as entitlement or marketing state.
