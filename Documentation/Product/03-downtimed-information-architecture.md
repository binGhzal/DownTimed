# DownTimed Information Architecture

Status: normative native product specification
Applies to: iPhone and iPad
Implementation status: the native tracker shell and failed file-backed
SwiftData comparison remain, while Core Data is selected and
production-composed. Fourteen fixture journeys pass on each device family, and
the fixture-free shipping journey passes on iPhone and iPad. Production
Pile/lists, private-iCloud replication, and release evidence remain incomplete.
See the canonical
[agent handoff](../../docs/agent-handoff.md).

## Reading contract

This document defines the native DownTimed surfaces, adaptive navigation,
presentation states, and end-to-end journeys. It implements the locked boundary
in [00 Scope and decisions](00-scope-and-decisions.md): one person, one private
library, iPhone and iPad only. The legacy web routes, household graph, shared
spaces, multi-person items, and Mac shell are evidence only and are not part of
this information architecture.

Requirement IDs in this file are stable inputs to
[06 Parity and gap matrix](06-parity-gap-matrix.md). Domain ownership and sync
semantics are defined in [04 Domain and sync](04-downtimed-domain-and-sync.md),
executable use-case contracts belong in
[05 Pseudocode](05-downtimed-pseudocode.md), platform and assistive-technology
adaptations belong in [07 Accessibility and platform matrix](07-accessibility-and-platform-matrix.md),
the original adaptive iPad composition and prototype coverage belong in
[18 iPad experience blueprint](18-ipad-experience-blueprint.md),
the expanded success/failure/cancel/offline/interruption/recovery contracts and
diagrams belong in [09 DownTimed flow atlas](09-downtimed-flow-atlas.md), and
release evidence belongs in [08 Test and release strategy](08-test-and-release-strategy.md).
[17 Community architecture](17-community-architecture-and-flows.md) is retained
only as a superseded historical decision record. `DEC-PRIVATE-ONLY-001`
prohibits that account/service boundary.

The compact `FLOW-DT-*` table in this file defines the canonical journey IDs.
File `09` is the detailed behavioral and visual authority for those IDs; a
surface may not introduce a second write path that bypasses its contract.

## Product boundary

- Every requirement in this file describes the private native product. There is
  no DownTimed account, social graph, Community service, or app-owned backend.
- iPhone uses a tab bar, `NavigationStack`, native search, menus, and sheets.
- iPad keeps the same three fixed tabs through the native adaptive tab/sidebar
  system. Each destination uses only the `NavigationSplitView`, inspector,
  keyboard, pointer, drag/drop, and multi-selection depth its content needs.
- iPad presentation is original DownTimed design under `DEC-IPAD-DESIGN-001`.
  Sofa/Listy Catalyst or iPad-sized Mac captures cannot define its layout or
  count as iPad acceptance evidence.
- Every iPad window owns only noncanonical scene presentation state (navigation
  path, selection, search/filter, inspector visibility, scroll anchors, and
  uncommitted drafts). All scenes resolve stable IDs against the same canonical
  repository and no scene state enters CloudKit, backup, outbox, or domain
  history.
- No screen selects a household, account role, shared space, or synchronized
  participant. A private `PersonReference` picker may attach contextual roles
  such as Recommended By or Watched With; it never creates an account, shares
  activity, or merges with provider-derived cast/creator credits.
- No private-library screen assumes a web session, product login, app-owned
  server availability, or Mac-only window geometry.
- Player and Planner are modeled at full destination depth but are outside the
  user-approved tracker-first release-one milestone; their IA is not provisional.
- `DEC-SYNC-001` selects a transactional local canonical store plus explicit
  `CKSyncEngine` private-iCloud replication. Enabled is the disclosed default
  selection, while binding and replication remain blocked until acknowledgement
  and no opt-out. This never changes the local-commit success boundary.

## Stable requirement inventory

All requirements are `required` and `not-started` unless the row explicitly
says `prototype-first` or `decision`.

### Shell and navigation

| ID | Requirement | Status |
|---|---|---|
| `DT-SHELL-001` | Provide exactly three adaptive release-one destinations: Library, Enjoying, and Logbook. Player and Planner remain post-release modules, not hidden or empty tabs. | required |
| `DT-SHELL-002` | Make global search and Add reachable from every primary area without adding another permanent destination. | required |
| `DT-SHELL-003` | Launch into usable local data, run onboarding when needed, disclose protected-data-unavailable, migration, and iCloud readiness, and explain that private iCloud defaults on unless opted out. Never treat an unopened protected store as empty, corrupt, signed out, or ready; offline access remains usable after protected data becomes available. | required |
| `DT-SHELL-004` | Present item, episode, planner-entry, conflict, and import detail with native push, sheet, inspector, or popover behavior appropriate to size class; each window keeps scene-scoped noncanonical navigation, selection, search, scroll, and draft state and re-resolves stable IDs after sync, delete, restore, or account/store replacement. | required |
| `DT-SHELL-005` | Expose queued, syncing, synced, needs-attention, paused, and failed states in plain language. | required |
| `DT-SHELL-006` | Centralize Settings, Trash, Data Management, integrations, and diagnostics without turning them into a primary content tab. | required |

### Library and organization

| ID | Requirement | Status |
|---|---|---|
| `DT-LIB-001` | Provide one undeletable Pile as the inbox for untriaged captures; Pile is a placement, not a consumption status. | required |
| `DT-LIB-002` | Capture from catalog search, local search, main-app URL/ISBN/RSS entry, Files/Open In, manual input, App Intent, Shortcut, and import. An inbound Share Extension remains conditional under `DEC-SYSTEM-EXTENSIONS-001`. | required |
| `DT-LIB-003` | Detect exact and probable duplicates before commit and offer open existing, merge, keep separate, or cancel as semantically valid. | prototype-first |
| `DT-LIB-004` | Create custom items and categories with editable metadata, artwork, destination, fields, release date, and tracking defaults. | required |
| `DT-LIB-005` | Support Todo, Collection, and Smart Lists. Completion on Todo/Collection membership is owned by its canonical manual `ListEntry`, never the `LibraryItem`; Smart List membership is derived and read-only for entry completion, though an explicit action may target another declared canonical owner. | required |
| `DT-LIB-006` | Create, rename, reorder, move, duplicate, archive, trash, and restore list groups and lists. | required |
| `DT-LIB-007` | Build Smart Lists from inspectable rules; derived membership never creates duplicate physical ListEntries. | required |
| `DT-LIB-008` | Support reusable tags, built-in category preferences, custom-category assignments, and V1 custom fields of exactly text, number, date, link, checkbox, single select, or multi select as orthogonal organization. Formula and currency custom fields are deferred by `DEC-FIELD-TYPES-001`; Planner money remains a separate typed concern. | required |
| `DT-LIB-009` | Support list layouts, artwork shapes, grouping, sorting, manual order, pinned lists/items, selection, bulk actions, and non-gesture alternatives. | required |
| `DT-LIB-010` | Keep remove-placement, archive, trash, restore, and permanent delete distinct in language and behavior. | required |

### Tracking and Enjoying

| ID | Requirement | Status |
|---|---|---|
| `DT-TRACK-001` | Start, pause, resume, complete, abandon, cancel, reopen, and repeat a tracking session without rewriting earlier sessions. Pause and Resume are distinct base-checked commands; paused remains the exclusive current session, and neither transition creates Logbook history. Cancelling an empty Just Enjoying session is a separate base-checked command that preserves the cancelled occurrence and LibraryItem, releases the current-session claim, and creates no Logbook history. | required |
| `DT-TRACK-002` | Implement Just Enjoying with start/end state and no fabricated quantitative progress. | required |
| `DT-TRACK-003` | Implement Quick Log as an occurrence that may be recorded without first entering an active session. One-tap Log Now captures today's validated `LocalDate`; Choose Date accepts today or a past civil day with its selecting timezone, never a fabricated midnight/noon Instant. | required |
| `DT-TRACK-004` | Implement Simple Counter with typed unit, nonnegative value, optional total, corrections, and time-remaining derivation where valid. | required |
| `DT-TRACK-005` | Implement Keep a Journal as ordered, timestamped entries attached to a session. | required |
| `DT-TRACK-006` | Implement Check Things Off with ordered or unordered checkpoints and explicit completion events. | required |
| `DT-TRACK-007` | On partial completion, require finish-at-current, fill-and-finish, or cancel; never silently force 100 percent. | required |
| `DT-TRACK-008` | Build Enjoying and resurfacing views such as All, Finish Tonight, On a Roll, Dusty, paused, and category lanes with an explanation for derived placement. | required |

### TV tracking

| ID | Requirement | Status |
|---|---|---|
| `DT-TV-001` | Model show, season, episode, specials, release order, and provider identifiers at distinct identity scopes. | prototype-first |
| `DT-TV-002` | Support episode completion, watched-through-here, range undo, skipped episodes, and repeat plays as explicit events. | required |
| `DT-TV-003` | Hide unaired or unwatched spoiler metadata according to a user-controlled policy without altering stored metadata. | required |
| `DT-TV-004` | Derive next episode, caught-up state, aired progress, and time remaining from release and completion events. | required |
| `DT-TV-005` | Provide season-level actions, backdating, correction, and safe behavior for specials and provider reordering. | required |

### Ratings

| ID | Requirement | Status |
|---|---|---|
| `DT-RATING-001` | Preserve raw provider scale and value while projecting a loss-aware normalized value for comparison. | required |
| `DT-RATING-002` | Set, revise, clear, backdate, import, and sync ratings through auditable RatingEvents targeting only a LibraryItem, TrackingSession, or LogEvent. Checkpoint and episode ratings are deferred by `DEC-RATING-TARGETS-001`. | required |
| `DT-RATING-003` | Allow display-scale and rating-field customization without changing canonical history or making ratings mandatory. | required |

### Private notes and reviews

| ID | Requirement | Status |
|---|---|---|
| `DT-NOTE-001` | Create, attach, revise, correct, and remove private item/session/episode notes or reviews with optional attachments. A `PrivateNote` is never sent to a provider, included in a V1 list package, or published socially. | required |

### Private people and companions

| ID | Requirement | Status |
|---|---|---|
| `DT-PEOPLE-001` | Create, edit, and archive private person references that are distinct from provider-derived cast, creator, author, artist, and other content credits. A local name is sufficient. | required |
| `DT-PEOPLE-002` | Attach typed contextual roles such as Recommended By, Watched With, Played With, Read With, Listened With, Borrowed From, or Gift From to items, sessions, and events. Optional Contacts linkage is permission-gated and device-local; it never enters private iCloud, export, backup, or list packages. | required |

### Podcast Player

| ID | Requirement | Status |
|---|---|---|
| `DT-PLAYER-001` | Discover podcasts through catalog search or RSS, preview a show, follow or unfollow, preserve listening history on unfollow, and relink a private feed's device-local credential binding to its existing opaque subscription identity without creating a duplicate show. | required |
| `DT-PLAYER-002` | Manage Up Next and playlists with explicit ordering, bulk actions, and new-episode insertion policy. | required |
| `DT-PLAYER-003` | Play, pause, seek, change speed, handle interruptions, expose lock-screen controls, and restore the exact resume position. | required |
| `DT-PLAYER-004` | Support configurable seek intervals, Smart Resume, Voice Boost, Trim Silence, and per-show playback overrides. | required |
| `DT-PLAYER-005` | Queue, download, retry, evict, and delete device-local audio with storage budgets and downloaded-only playback. | required |
| `DT-PLAYER-006` | Support series mode, automatic next episode, per-show episode limits, swipe alternatives, and automatic deletion policy. | required |
| `DT-PLAYER-007` | Present show notes, links, chapters, feed-provided transcripts when available, episode notes, sleep timer, intro/outro skips, mini-player, and CarPlay behavior. | required |
| `DT-PLAYER-008` | Distinguish played, archived, and skipped; apply an explicit global/per-show played-to-Logbook policy; and import/export subscriptions through OPML. | decision: `DEC-PLAYER-LOG-001` for default policy |

### Planner

| ID | Requirement | Status |
|---|---|---|
| `DT-PLAN-001` | Create and browse tasks, notes, events, trips, itinerary items, releases, airings, reminders, and deadlines. | required |
| `DT-PLAN-002` | Provide Upcoming, Today, Past, Someday, type, and category views without duplicating canonical entries. | required |
| `DT-PLAN-003` | Schedule, deliver, act on, dismiss, reschedule, and cancel reminders with permission-aware recovery. | required |
| `DT-PLAN-004` | Build trips from ordered itinerary items, locations, date ranges, attachments, and independent LibraryItem links. | required |
| `DT-PLAN-005` | Add maps and bounded-date weather enrichment as replaceable provider data, including units and unavailable states. | required |
| `DT-PLAN-006` | Record and compare multiple named/versioned trip budget scenarios, limits, currencies, projected/actual expenses, allocation policies, and deterministic per-currency within/near/exceeded/indeterminate warning states with disclosed thresholds and unknown counts, without making financial aggregation a media-item field. | required |
| `DT-PLAN-007` | Ingest release and airing entries idempotently and optionally project completed tasks, notes, and past events to Logbook. | required |

### Logbook and Stats

| ID | Requirement | Status |
|---|---|---|
| `DT-LOG-001` | Build Logbook as a projection of semantic events; it never owns LibraryItem lifecycle or list placement. | required |
| `DT-LOG-002` | Browse Recent, All, Stats, year, month, category, and event-type views with pagination. | required |
| `DT-LOG-003` | Backdate, correct, annotate, remove, and restore an occurrence through linked compensating events or tombstones; restoration inverts the exact active removal generation without creating a second occurrence. A surviving event retains an explicit privacy-minimized tombstoned-subject snapshot if its subject is purged. | required |
| `DT-LOG-004` | Group TV logs by season, podcast episodes by show, and checkpoints by item while preserving each occurrence. | required |
| `DT-LOG-005` | Derive monthly activity, counts, streaks/habits, time, and rating statistics from events with explicit calculation rules. | required |

### Import, export, backup, and deletion

| ID | Requirement | Status |
|---|---|---|
| `DT-DATA-001` | Treat TV Time import as a rescue flow that preserves the original export, IDs, timestamps, rewatches, ratings, and unmatched rows. | required |
| `DT-DATA-002` | Support versioned adapters for Goodreads, Hardcover, StoryGraph, Letterboxd, Trakt files, IMDb, generic CSV/text, backup, and OPML where formats are available. | required |
| `DT-DATA-003` | Stage, parse, match, review, count-reconcile, commit, pause, resume, cancel from every prepublication state, and roll back imports with idempotency keys. Cancellation fences every parser/matcher/preparer/publisher before another checkpoint or publication; rollback emits owner-typed compensating events or tombstones plus matching private-cloud/provider delivery intents rather than silently rewriting projections. | required |
| `DT-DATA-004` | Export complete, documented, non-paywalled CSV/JSON archives with stable IDs/provenance, disclosed exclusions, account/store-bound idempotency, verified atomic publication, and a recoverable destination receipt. | required |
| `DT-DATA-005` | Create and verify a versioned backup; classify every RecoveryPoint as `losslessRestorable`, `interoperableLossyImport`, or `diagnosticOnly`; configure the `DEC-BACKUP-SCHEDULE-001` destination/cadence/retention; and restore through source-account/schema/scope validation, preview, rollback point, immutable-staging fork, merge/replace or policy-reviewed seed, exact-once target publication, atomic binding switch, and post-restore verification. A strict erase gate accepts only a currently available, decryptable, schema-compatible, count-reconciled full `losslessRestorable` point that survives the selected erase scope. | decision: `DEC-RESTORE-ACCOUNT-001`; schedule fixed by `DEC-BACKUP-SCHEDULE-001` |
| `DT-DATA-006` | Exclude every device-operational event/entity, OAuth/private-feed secret or reference, transient cache, timer/system receipt, download job, and device-local podcast audio from portable exports/backups while disclosing omissions. | required |
| `DT-DATA-007` | Protect attachments and policy-safe import evidence, retain source-safe checksums/parser/adapter versions/redaction manifests, and include artifact bytes only under an explicit backup policy that cannot reintroduce reusable credentials. | required |
| `DT-DATA-008` | Provide soft Trash, higher-generation restore, compact-barrier permanent delete, and account-wide delete-data flows with dependent-owner preview, strict lossless recovery-point survival where policy requires it, typed confirmation, generation fencing, and honest requested/cleanup-pending/verified states. Purging a subject referenced by retained LogEvents seals an explicit privacy-minimized tombstoned-subject snapshot for those events before removing the live subject payload. | decisions: `DEC-DELETE-001`, `DEC-ERASE-RECOVERY-001`, `DEC-DEVICE-ERASE-QUARANTINE-001`, `DEC-ERASE-BARRIER-001` |
| `DT-DATA-009` | Send and import a versioned list-package file as an independent recipient-owned copy with list metadata/order, provider identifiers, safe manual metadata, and duplicate review. Copies never synchronize. V1 excludes private notes, ratings, history, progress, companions, Contacts links, and attachments. Outbound system sharing of the prepared file requires no Share Extension or App Group. | decision: `DEC-LIST-PACKAGE-001` |

### Private iCloud and Trakt sync

| ID | Requirement | Status |
|---|---|---|
| `DT-SYNC-001` | Treat the local repository as canonical and external providers as adapters with provenance. | required |
| `DT-SYNC-002` | Sync only through the person's private iCloud database; never create shared-database or `CKShare` flows. | required |
| `DT-SYNC-003` | Commit locally first and enqueue idempotent outbox work; UI success and normal session completion never wait for network acceptance or acknowledgements from every registered device. A server/aggregate epoch CAS rejects stale offline terminal publication into an inspectable conflict instead of using fleet-wide ACK as a completion barrier. | required |
| `DT-SYNC-004` | Merge append-only events and disjoint field edits automatically while journaling meaningful same-field conflicts. | required |
| `DT-SYNC-005` | Propagate recoverable soft Trash, purge barriers, compact tombstones, and higher-generation restore without resurrection or silent destructive cascades; an offline old device cannot make a retired generation current. | required |
| `DT-SYNC-006` | Handle iCloud unavailable, sign-out, account replacement, private-cloud erase, partial hydration, retry, and repair with account/store-generation-bound work, quarantining prior outbox data and preserving explicitly retained local-only data. | required |
| `DT-SYNC-007` | Connect Trakt through OAuth, sync only the nonsecret ExternalAccount connection intent, store credentials as per-device Keychain bindings, relink an existing synced account intent instead of duplicating it, elect exactly one credential-capable device at a time for provider sync, disclose scope, and keep connection optional. | required |
| `DT-SYNC-008` | Preview Trakt initial merge and run cursor-based pull, reconcile, push, and verification phases. | required |
| `DT-SYNC-009` | Preserve local history on Trakt deletion/disconnect and require explicit consent for destructive remote pushes. | required |
| `DT-SYNC-010` | Expose operation counts, last success, queue, retries, conflicts, and repair actions without exposing CloudKit implementation jargon. | required |
| `DT-SYNC-011` | Present enabled as the private-iCloud default selection, but perform no account query for replication, binding, hydration, pull, receipt lookup, or send until disclosure is acknowledged without opt-out. Device-only opt-out keeps local use available, atomically fences new cloud enqueue, pauses existing work/evidence without network access, survives relaunch, and does not change another device's preference. Re-enable installs a durable reconciliation-required barrier; enabled-period commands become barrier-paused intents, and reviewed receipt/binding/remote/local-only reconciliation must close an exclusive-fence event high-water before ordinary replication resumes. Disabling sync and deleting cloud data remain separate authorizations. | required; decision: `DEC-SYNC-OPTOUT-001` |

### System integration and settings

| ID | Requirement | Status |
|---|---|---|
| `DT-SYS-001` | Follow system light/dark appearance while allowing paired adaptive theme selection and accessible semantic color fallbacks. | required |
| `DT-SYS-002` | Configure enabled categories, default tracking modes, Library/Enjoying/Logbook home sections, layouts, notifications, and privacy without deleting hidden data. Player and Planner settings appear only in releases that implement those modules. | required |
| `DT-SYS-003` | Index eligible local entities in Spotlight only through a conservative persisted-field ceiling safe regardless of later lock state, and support in-app sharing, App Intents, Shortcuts, Siri, keyboard commands, and deep links with entity resolution. This requirement introduces no extension target, App Group, or new entitlement. | required |
| `DT-SYS-004` | If separately approved, provide privacy-safe widgets and controls that reveal only user-selected content and require confirmation for sensitive mutations. No extension target, App Group, or entitlement exists before `DEC-SYSTEM-EXTENSIONS-001`. | decision: `DEC-SYSTEM-EXTENSIONS-001` |
| `DT-SYS-005` | Make every primary action operable with VoiceOver, Voice Control, Switch Control, Full Keyboard Access, large Dynamic Type, and non-gesture alternatives. | required |
| `DT-SYS-006` | Schedule background sync, metadata, release, reminder, and any shipped module work with idempotent resumable jobs, visible failure state, and a nonfailure `protectedDataUnavailable` deferral that performs no canonical read, checkpoint, credential access, or empty-store inference until protected data is available. | required |
| `DT-SYS-007` | Ask DownTimed and Foundation Models integration are deferred. Any future intelligence milestone must use explainable local reads and previewed mutations with explicit confirmation; it is not a release-one destination or requirement. | deferred: `DEC-INTELLIGENCE-001` |
| `DT-SYS-008` | Keep every functional capability free. A later separately approved StoreKit surface may unlock only cosmetic themes or record supporter status and may never gate domain commands, lists, custom fields, tracking, Stats, Smart Lists, automation, import/export, backup/restore, sync, accessibility, or repair. | required; decision: `DEC-BUSINESS-001` |
| `DT-SYS-009` | Externalize all user-facing copy, use locale-aware dates/numbers/units, support bidirectional text and right-to-left layout, and define the launch-language policy without embedding English-only identity keys. | decision: `DEC-LOCALIZATION-001` for launch languages |
| `DT-SYS-010` | If separately approved, accept Share-extension input through a bounded device-local App Group ledger with explicit `prepared` → `claimed` → `committed`/`cancelled`/`expired` ownership before canonical capture. No Share extension, App Group, or entitlement exists before `DEC-SYSTEM-EXTENSIONS-001`. | decision: `DEC-SYSTEM-EXTENSIONS-001` |

## Release-one adaptive product hierarchy

```mermaid
flowchart TB
  Entry["Launch and system entry points"] --> Root["Fixed TabView: Library, Enjoying, Logbook"]
  Root --> Phone["iPhone bottom tab presentation"]
  Root --> Pad["iPad adaptive tab/sidebar presentation"]

  Phone --> PLib["Library"]
  Phone --> PEnjoy["Enjoying"]
  Phone --> PLog["Logbook"]

  Pad --> ILib["Library tab"]
  Pad --> IEnjoy["Enjoying tab"]
  Pad --> ILog["Logbook tab"]
  ILib --> LSplit["Sources → items/lists → detail"]
  IEnjoy --> ESplit["Active/resurfaced items → tracking detail"]
  ILog --> GSplit["Timeline → event detail"]

  Global["Global search and Add"] --> PLib
  Global --> ILib
  Settings["Settings and Data Management"] --> Phone
  Settings --> Pad
```

### iPhone navigation contract

- A tab switch preserves each tab's `NavigationStack` and scroll/search state.
- Library opens to Home; Pile and lists push within that stack.
- Add is a focused sheet. Multi-step imports and backup restore may use a
  full-screen cover because interruption/recovery state must remain legible.
- Item detail normally pushes. Quick capture, rating, progress, reminder, and
  list assignment may use sheets or confirmation dialogs.
- Settings is opened from a toolbar menu and returns focus to its invoker.

### iPad navigation contract

- A native adaptive `TabView` owns exactly Library, Enjoying, and Logbook. The
  three tabs cannot be hidden or reordered, and the tab/sidebar presentation
  may change only as a non-destructive response to available width or the
  person's system-provided choice.
- Secondary navigation never changes the active primary tab. Library adapts
  from sources → items/lists → detail; Enjoying adapts from active/resurfaced
  content → tracking detail; Logbook adapts from timeline → event detail.
- A revealed root sidebar and a destination's secondary navigation must not
  produce a redundant four-column shell. The approved Figma prototype in
  [19](19-figma-prototype-coverage-ledger.md) may illustrate the decided state,
  but the normative contract in [18](18-ipad-experience-blueprint.md), Apple
  platform behavior, and verified SwiftUI runtime/tests control conformance.
- Selection, bulk operations, list reordering, and drag/drop have menu and
  keyboard alternatives.
- Item detail can occupy the detail column; short metadata and queue controls
  may use an inspector. Import review and conflict review use full-width content
  with a stable row selection and detail pane.
- Compact-width iPad uses the same three-tab hierarchy and task order as
  iPhone, not a separate product. Resizing restores the widest composition that
  fits without losing selection, route, focus, filters, scroll, or safe drafts.
- Opening a second window creates a new scene presentation owner, not another
  repository or mutable copy. A scene-restoration payload may contain only
  stable IDs and noncanonical UI state; on resume it drops or repairs stale
  selections and drafts rather than recreating deleted data or rebinding work.

## Full screen and presentation-state inventory

Every data-backed screen supports the applicable states `loadingLocal`,
`content`, `empty`, `offline`, `queued`, `syncing`, `needsAttention`, `failed`,
and `readOnlyDuringMigration`. Empty is never represented by an endless
spinner. A provider outage never hides saved local content.

Player and Planner rows below are post-release destination contracts. They have
no release-one tab, sidebar source, mini-player, settings section, or runtime
target until their separately approved module milestone begins.

| Area | Screen or presentation | Required content and actions | iPhone | iPad | Requirement owners |
|---|---|---|---|---|---|
| Launch | Store and migration gate | protected-data availability, local-store open, schema migration, recoverable/fatal distinction; protected bytes unavailable is deferred, never empty/corrupt | launch phase | launch phase | `DT-SHELL-003`, `DT-DATA-005` |
| Launch | iCloud readiness | available, unavailable, signed out, restricted, account changed, hydrating | onboarding/status sheet | status detail | `DT-SHELL-003`, `DT-SYNC-006` |
| Onboarding | Privacy and ownership | private library, local-first behavior, no household setup | paged flow | centered flow | `DT-SHELL-003`, `DT-SYNC-002` |
| Onboarding | Category setup | built-in categories, defaults, skip | paged flow | form/detail | `DT-SYS-002`, `DT-LIB-004` |
| Onboarding | Migration offer | TV Time rescue, backup restore, Trakt later, skip | paged flow | form/detail | `DT-DATA-001`, `DT-SYNC-007` |
| Shell | Library Home | Pile count, pinned lists/items, recent capture, suggested/resurfaced items, sync summary | tab root | source/content | `DT-SHELL-001`, `DT-LIB-001`, `DT-TRACK-008` |
| Shell | Global search | local results first, typed filters, category browsing, disclosed provider sections, and local recent/empty state; no generic provider Trending lane in release one | sheet/search | toolbar search/content | `DT-SHELL-002`, `DT-LIB-002` |
| Capture | Search result detail | identity, source, duplicate confidence, destination, tracking default | sheet step | detail pane | `DT-LIB-002`, `DT-LIB-003` |
| Capture | Add from link or ISBN | recognized source, canonicalized value, failure/manual fallback | sheet step | detail pane | `DT-LIB-002`, `DT-DATA-003` |
| Capture | Add custom item | category, title, fields, artwork, date, destination, tracking | form sheet | form/detail | `DT-LIB-004` |
| Capture | Duplicate review | existing/incoming/matched fields/confidence and valid choices | sheet | row/detail | `DT-LIB-003` |
| Library | Pile | untriaged items, selection, file/start/archive/trash | push | source/content | `DT-LIB-001`, `DT-LIB-009` |
| Library | Lists and groups | pinned/grouped lists, create, reorder, archive, Trash | push | sidebar/content | `DT-LIB-005`, `DT-LIB-006` |
| Library | List detail | layout, grouping, sort, completed visibility, entries, bulk actions | push | content/detail | `DT-LIB-005`, `DT-LIB-009` |
| Library | Smart List editor | predicates, live result preview, invalid-rule repair | sheet | content/inspector | `DT-LIB-007` |
| Library | Categories | enabled and custom categories, defaults, dependent-value preview | settings push | settings content | `DT-LIB-004`, `DT-LIB-008`, `DT-SYS-002` |
| Library | Custom field editor | type, options, assignments, retirement/migration | sheet | detail/inspector | `DT-LIB-008` |
| Detail | LibraryItem detail | metadata, placements, tracking, fields, notes, history, one-tap Log Now, visible Choose Date for a validated past/today `LocalDate`, external sources, archive/trash | push plus native date editor | detail column plus anchored date editor | `DT-SHELL-004`, `DT-LIB-010`, `DT-TRACK-001`, `DT-TRACK-003` |
| Enjoying | Enjoying overview | All, Finish Tonight, On a Roll, Dusty, paused, categories | tab root | source/content | `DT-TRACK-008` |
| Tracking | Session detail | authoritative current state, progress basis, native Pause Session or Resume Session action, Cancel Session behind a destructive confirmation only when the active-or-paused Just Enjoying session is provably empty, and shared Log Now/Choose Date occurrence actions; submission progress; no lifecycle backdating control | push/detail plus native date editor | content/detail plus anchored date editor | `DT-TRACK-001`, `DT-TRACK-003`, `DT-TRACK-008` |
| Tracking | Choose/change mode | five modes, recommended reason, conversion consequences | sheet | inspector/sheet | `DT-TRACK-001` through `DT-TRACK-006` |
| Tracking | Progress editor | current value, unit, total, correction, effective date | sheet | inspector | `DT-TRACK-004` |
| Tracking | Journal | entries, add, edit, effective date, remove | push | content/detail | `DT-TRACK-005`, `DT-LOG-003` |
| Tracking | Checklist | hierarchy, complete/undo/range operations | push | content/detail | `DT-TRACK-006` |
| Tracking | Partial-completion choice | finish here, fill and finish, cancel | confirmation sheet | dialog | `DT-TRACK-007` |
| TV | Show and season detail | next episode, seasons, aired progress, caught up, time remaining | push | content/detail | `DT-TV-001` through `DT-TV-005` |
| TV | Episode detail | spoiler-safe metadata, completion, backdate, repeat, skip | push/sheet | detail/inspector | `DT-TV-002`, `DT-TV-003` |
| Rating | Rating editor | display scale, clear, effective date, provider difference | sheet | popover/inspector | `DT-RATING-001` through `DT-RATING-003` |
| Detail | Private note/review editor | authored text, target item/session/episode, attachments, correction lineage, remove | sheet/push | detail/inspector | `DT-NOTE-001` |
| Player | Player home | Up Next, Played, Archived, Skipped, followed shows, playlists | post-release module root | post-release source/content | `DT-PLAYER-001`, `DT-PLAYER-002`, `DT-PLAYER-008` |
| Player | Podcast discovery/show | catalog/RSS, follow, episodes, show settings | push | content/detail | `DT-PLAYER-001`, `DT-PLAYER-006` |
| Player | Now Playing | artwork, transport, speed, chapters, timer, notes, route | full-screen push | detail/inspector | `DT-PLAYER-003`, `DT-PLAYER-004`, `DT-PLAYER-007` |
| Player | Queue and playlists | reorder, add/remove, insertion policy, bulk archive/skip | push | content/detail | `DT-PLAYER-002` |
| Player | Downloads and storage | device usage, policies, retry, delete, downloaded-only | settings push | settings content | `DT-PLAYER-005`, `DT-PLAYER-006` |
| Planner | Planner home | Upcoming, Today, Past, Someday, type/category filters | post-release module root | post-release source/content | `DT-PLAN-001`, `DT-PLAN-002` |
| Planner | Entry editor/detail | type-specific fields, dates, links, location, attachments, lifecycle | sheet/push | detail/inspector | `DT-PLAN-001`, `DT-PLAN-003` |
| Planner | Trip and itinerary | date range, ordered stops, maps, weather, budget, expenses | push | content/detail | `DT-PLAN-004` through `DT-PLAN-006` |
| Planner | Releases | category views, source, notification, linked item, dedupe | push | content/detail | `DT-PLAN-007` |
| Logbook | Recent and All | event feed, filters, groupings, multiple occurrences | tab root | source/content | `DT-LOG-001`, `DT-LOG-002`, `DT-LOG-004` |
| Logbook | Event detail/editor | effective date, note, source, correction/removal and exact inverse restore; tombstoned-subject snapshot when the live subject was purged | sheet/push | detail/inspector | `DT-LOG-003` |
| Logbook | Stats | year/month/category metrics, calculation explanation, unavailable data | push | content/detail | `DT-LOG-005` |
| Data | Import source picker | supported adapters, privacy, raw-source preservation | settings push | settings content | `DT-DATA-001`, `DT-DATA-002` |
| Data | Import review | row states, matching, corrections, counts, commit/cancel/resume; cancel remains available and fenced through every state before atomic publication | full-screen flow | content/detail | `DT-DATA-003` |
| Data | Export and backup | capability (`losslessRestorable`, `interoperableLossyImport`, or `diagnosticOnly`), included/excluded data, availability/decryption/compatibility/count verification | settings push | settings content | `DT-DATA-004` through `DT-DATA-007` |
| Data | Restore review | validate, version, merge/replace, conflicts, counts, rollback point | full-screen flow | content/detail | `DT-DATA-005` |
| Data | Trash | item/list/field/category tombstones, restore, permanent delete | settings push | settings content | `DT-LIB-010`, `DT-DATA-008` |
| Sync | Sync status | local commit state, iCloud state, Trakt state, queue, last success | settings push | settings content | `DT-SHELL-005`, `DT-SYNC-010` |
| Sync | Conflict journal | field/identity conflict, local/base/remote, provenance, resolution | push | row/detail | `DT-SYNC-004`, `DT-SYNC-010` |
| Sync | Trakt connection/merge | synced nonsecret intent, this-device credential/relink state, elected sync-device status, OAuth scope, initial preview, mapping, progress, disconnect | sheet/full-screen | content/detail | `DT-SYNC-007` through `DT-SYNC-009` |
| Settings | Settings root | Appearance, Library, Tracking, Notifications, Sync, Data, Privacy, About; Player/Planner rows appear only in releases containing those modules | push | source/content | `DT-SHELL-006`, `DT-SYS-001`, `DT-SYS-002` |
| System | Intent/entity confirmation | resolved entity, proposed mutation, confirmation, result; optional Share-extension capture exists only after `DEC-SYSTEM-EXTENSIONS-001` | system sheet | system sheet | `DT-SYS-003`, conditional `DT-SYS-010` |

## Launch and onboarding flow

```mermaid
stateDiagram-v2
  [*] --> ReadProtectedOnboardingReceipt
  ReadProtectedOnboardingReceipt --> TemporaryLocked: protected data unavailable
  TemporaryLocked --> ReadProtectedOnboardingReceipt: retry after unlock
  ReadProtectedOnboardingReceipt --> ExplainOwnership: receipt absent
  ReadProtectedOnboardingReceipt --> PrepareLocalStore: completed receipt
  ExplainOwnership --> ExplainSyncDefault
  ExplainSyncDefault --> CommitEnabledPreference: keep enabled default
  ExplainSyncDefault --> CommitOptOutPreference: opt out explicitly
  CommitEnabledPreference --> PrepareLocalStore: durable receipt committed
  CommitEnabledPreference --> ExplainSyncDefault: receipt commit failed; retry
  CommitOptOutPreference --> PrepareLocalStore: durable receipt committed
  CommitOptOutPreference --> ExplainSyncDefault: receipt commit failed; retry
  PrepareLocalStore --> FirstInstall: empty canonical root
  FirstInstall --> PrepareLocalStore: durable generation published
  PrepareLocalStore --> LegacyReview: prerelease family detected
  LegacyReview --> PrepareLocalStore: reviewed deletion confirmed
  PrepareLocalStore --> MigrationGate: candidate generation found
  MigrationGate --> Recovery: migration cannot complete safely
  MigrationGate --> ReadyLocal: verified local store ready
  ReadyLocal --> OptionalSetup
  OptionalSetup --> ChooseCategories
  OptionalSetup --> OfferMigration
  OptionalSetup --> FirstCapture
  OptionalSetup --> CheckICloud: skip or finish
  ChooseCategories --> CheckICloud
  OfferMigration --> CheckICloud
  FirstCapture --> CheckICloud
  CheckICloud --> Hydrate: private iCloud available
  CheckICloud --> ReadyLocal: unavailable, offline, restricted, or signed out
  CheckICloud --> ReviewAccountChange: account changed
  ReviewAccountChange --> ReadyLocal: quarantine prior binding and show review
  Hydrate --> ReadySynced
  Hydrate --> ReadyLocal: partial or delayed
  ReadyLocal --> [*]: usable offline
  ReadyLocal --> ReadySynced: sync later succeeds
  ReadySynced --> [*]
  Recovery --> [*]
```

`ReadyLocal` is a successful usable state, not onboarding failure. Account-change
handling is defined by `FLOW-DT-CLOUD-001` and the selected topology in
[04 Domain and sync](04-downtimed-domain-and-sync.md). Under
`DEC-FIRST-INSTALL-001`, required onboarding ends after the ownership and
private-iCloud disclosure receipt is durable. Categories, migration import, and
first capture are optional post-install setup and never require pre-store library
drafts.

## Core journey map

| Flow ID | Entry | Required terminal outcome | Requirement owners |
|---|---|---|---|
| `FLOW-DT-ONBOARD-001` | first launch or reset onboarding | usable local library with disclosed default-on private-iCloud intent or explicit opt-out | `DT-SHELL-003`, `DT-SYNC-002`, `DT-SYNC-006`, `DT-SYNC-011` |
| `FLOW-DT-SEARCH-001` | global or scoped search | local and provider results remain distinguishable; open, capture, or cancel produces no duplicate item | `DT-SHELL-002`, `DT-LIB-002`, `DT-LIB-003`, `DT-SYS-003` |
| `FLOW-DT-CAPTURE-001` | Add, search, main-app URL/ISBN/RSS, Files/Open In, Intent | one intentional capture or a clear cancel/failure with no partial object | `DT-SHELL-002`, `DT-LIB-002` through `DT-LIB-004` |
| `FLOW-DT-TRIAGE-001` | Pile or selection | placement moved/copied/filed without lifecycle/history mutation | `DT-LIB-001`, `DT-LIB-005`, `DT-LIB-009` |
| `FLOW-DT-TRACK-001` | Start, Pause, Resume, Cancel Empty, progress, Quick Log Now/Choose Date, or change tracking | valid authoritative session/mode with its local event committed; a Quick Log owns one explicit date-only occurrence while Pause/Resume preserve the current-session claim and Cancel Empty releases only a provably empty Just Enjoying claim; all three lifecycle commands leave Logbook unchanged | `DT-TRACK-001` through `DT-TRACK-006` |
| `FLOW-DT-TV-001` | show/season/episode | explicit episode/range event and correctly derived next/caught-up state | `DT-TV-001` through `DT-TV-005` |
| `FLOW-DT-COMPLETE-001` | Finish action | explicit partial-progress decision, locally committed ended session, at most one new LogEvent, and queued sync; normal completion never waits for every registered-device ACK | `DT-TRACK-007`, `DT-LOG-001` |
| `FLOW-DT-REPEAT-001` | reopen/rewatch/reread/replay/relisten/correct ending | repeat creates a new session/event while preserving the original occurrence; accidental-ending reopen atomically appends audited compensation and creates exactly one linked successor while keeping the ended session immutable and inactive | `DT-TRACK-001`, `DT-LOG-001`, `DT-LOG-004` |
| `FLOW-DT-RATING-001` | item/log completion/rating editor | auditable rating set, revised, cleared, or cancelled | `DT-RATING-001` through `DT-RATING-003` |
| `FLOW-DT-NOTE-001` | item/session/episode detail or Logbook | private note/review committed, corrected, removed, or cancelled; no private record is published | `DT-NOTE-001`, `DT-DATA-007` |
| `FLOW-DT-PEOPLE-001` | item/session/event companion editor | private person reference created or selected and a typed context attached or cancelled; Contacts denial preserves name-only use | `DT-PEOPLE-001`, `DT-PEOPLE-002` |
| `FLOW-DT-LOG-001` | Logbook or event-producing flow | browse/correct/backdate/remove/restore without corrupting item state or duplicating an occurrence; retained history survives subject purge through its explicit tombstoned-subject snapshot | `DT-LOG-001` through `DT-LOG-005` |
| `FLOW-DT-PLAYER-001` | podcast search, RSS, show, queue | followed/queued/downloaded/played/archived state committed and resumable | `DT-PLAYER-001` through `DT-PLAYER-008` |
| `FLOW-DT-PLAN-001` | Planner Add, release, linked item | valid entry/reminder/trip mutation with optional LogEvent | `DT-PLAN-001` through `DT-PLAN-007` |
| `FLOW-DT-IMPORT-TV-001` | TV Time export | raw artifact preserved; staged rows reviewed, committed or cancelled; counts reconcile | `DT-DATA-001`, `DT-DATA-003` |
| `FLOW-DT-IMPORT-001` | any supported import/backup | versioned adapter result committed idempotently, cancelled under a prepublication fence, or rolled back through per-owner compensating events/tombstones and queued destination intents | `DT-DATA-002`, `DT-DATA-003`, `DT-DATA-007` |
| `FLOW-DT-TRAKT-001` | Connect Trakt or Sync now | verified cursor/operations or inspectable partial failure; local data retained | `DT-SYNC-007` through `DT-SYNC-010` |
| `FLOW-DT-CLOUD-001` | local edit, remote change, retry, account event | local data preserved and records synced, queued, conflicted, or safely quarantined | `DT-SYNC-002` through `DT-SYNC-006` |
| `FLOW-DT-BACKUP-001` | export/backup/restore | capability-classified verified artifact or verified restore with rollback point; strict erase accepts only a full lossless currently revalidated point | `DT-DATA-004` through `DT-DATA-007` |
| `FLOW-DT-LIST-SEND-001` | list share action | one versioned redacted package is prepared and handed to the system share sheet, or cancelled with no publication | `DT-DATA-009` |
| `FLOW-DT-LIST-IMPORT-001` | Files/Open In/import picker | compatible package reviewed and imported as an independent copy with duplicate decisions, or rejected/cancelled without partial publication | `DT-DATA-009`, `DT-LIB-003` |
| `FLOW-DT-DELETE-001` | remove/archive/trash/permanent delete | intended ownership layer changed, recovery terms explicit, tombstone queued | `DT-LIB-010`, `DT-DATA-008`, `DT-SYNC-005` |
| `FLOW-DT-SETTINGS-001` | Settings or system permission result | preference committed locally without deleting hidden category/tab data | `DT-SYS-001`, `DT-SYS-002`, `DT-SHELL-006` |
| `FLOW-DT-SYSTEM-001` | Spotlight, Shortcut, Siri, in-app share, URL; widget/control/Share extension only after `DEC-SYSTEM-EXTENSIONS-001` | entity resolved; persisted Spotlight data never exceeds its lock-independent ceiling; any approved Share stage reaches committed/cancelled/expired exactly once; read result returned or mutation explicitly confirmed and committed | `DT-SYS-003`; conditional `DT-SYS-004`, `DT-SYS-010` |

## Capture, triage, and start

```mermaid
flowchart TD
  Entry["Add entry point"] --> Input{"Input kind"}
  Input -->|query| Search["Local and provider search"]
  Input -->|URL, ISBN, RSS| Resolve["Resolve typed identifier"]
  Input -->|manual| Custom["Custom item form"]
  Input -->|import| Import["Versioned staging flow"]
  Search --> Match["Identity and duplicate check"]
  Resolve --> Match
  Custom --> Match
  Match --> Existing{"Existing or probable match?"}
  Existing -->|exact| ExactDecision{"Open existing, create separate with required reason, or cancel?"}
  ExactDecision -->|open existing| Open["Open existing item"]
  ExactDecision -->|create separate| Destination
  ExactDecision -->|cancel| Cancelled["Exit with no write"]
  Existing -->|probable| Review["Review identity evidence"]
  Existing -->|new| Destination["Choose placement and optional action"]
  Review --> Decision{"Decision"}
  Decision -->|merge with candidate| Destination
  Decision -->|keep separate with reason| Destination
  Decision -->|cancel| Cancelled
  Destination --> Placement{"Choose one placement outcome"}
  Placement -->|Pile| Pile["Plan PileEntry"]
  Placement -->|one regular list| Filed["Plan one ListEntry"]
  Placement -->|no placement| Unplaced["Direct action only"]
  Pile --> Post{"Choose optional post-capture action"}
  Filed --> Post
  Unplaced --> Post
  Post -->|none| Save["Save capture only"]
  Post -->|start tracking| Start["Plan new TrackingSession"]
  Post -->|quick log| Log["Plan Quick LogEvent"]
  Save --> Commit["One atomic local transaction"]
  Start --> Commit
  Log --> Commit
  Commit --> Outbox["Queue sync and enrichment"]
```

The duplicate review never presents “keep both” for a scalar metadata conflict;
that choice applies only when the person intentionally wants two LibraryItems,
such as editions, platform releases, or separate playthroughs.

## Orthogonal user-visible lifecycle

```mermaid
flowchart LR
  Item["LibraryItem<br/>active, archived, trashed"]
  Placement["Pile and ListEntry<br/>independent placement"]
  Session["TrackingSession<br/>planned, active, paused, ended"]
  Progress["ProgressEvent or CheckpointCompletion"]
  Playback["PlaybackState and QueueEntry"]
  Plan["PlannerEntry"]
  History["LogEvent projection"]

  Item --> Placement
  Item --> Session
  Session --> Progress
  Item --> Playback
  Item --> Plan
  Progress --> History
  Playback --> History
  Plan --> History
```

The interface must not imply that moving a list entry completes an item, that
downloading a podcast marks it played, that deleting a log deletes a library
item, or that archiving an item removes its history.

## Tracking and completion flow

```mermaid
stateDiagram-v2
  [*] --> NotStarted
  NotStarted --> SessionActive: start and choose mode
  SessionActive --> Paused: separate Pause command; remains current
  Paused --> SessionActive: separate Resume command; remains current
  SessionActive --> SessionActive: append progress or journal event
  SessionActive --> ActiveCompletionChoice: finish
  Paused --> PausedCompletionChoice: finish while paused
  ActiveCompletionChoice --> SessionActive: cancel
  PausedCompletionChoice --> Paused: cancel
  ActiveCompletionChoice --> Completed: finish at current or fill remaining
  PausedCompletionChoice --> Completed: finish at current or fill remaining
  SessionActive --> Abandoned: abandon at current progress
  Paused --> Abandoned: abandon while paused
  Completed --> SuccessorSession: begin repeat
  Abandoned --> SuccessorSession: begin again
  SuccessorSession --> SessionActive: create new linked session ID
  NotStarted --> Logged: quick log
  Logged --> NotStarted: disposition unchanged
```

`SuccessorSession` is a newly created aggregate linked to the ended session; the
ended session never transitions back to active. Completion and abandon actions
separately ask whether to add a Logbook event
when the category or list policy does not already make that behavior explicit.
The event uses an idempotency key so retry cannot produce duplicate history.

## Player and Planner coexistence

```mermaid
flowchart LR
  Content["ContentRecord and LibraryItem"] --> Player["Podcast subscription, queue, playback, download"]
  Content --> Planner["Task, note, event, trip, release"]
  Player --> PlaybackEvent["Playback semantic event"]
  Planner --> PlannerEvent["Planner semantic event"]
  PlaybackEvent --> Logbook["Logbook projection"]
  PlannerEvent --> Logbook
  Player -. device local .-> Audio["Downloaded audio"]
  Planner -. replaceable .-> Weather["Weather snapshot"]
```

Player and Planner share identity, attachments, transactions, and Logbook
projection. They do not share mutable UI state, and neither may force a special
LibraryItem lifecycle.

## Destructive-action language

| User action | Owner changed | History effect | Recovery |
|---|---|---|---|
| Remove from Pile/list | `PileEntry` or `ListEntry` | none | add placement again |
| Complete Todo entry | `ListEntry` | optional/new LogEvent according to list policy | show completed or reopen entry |
| Archive LibraryItem | LibraryItem visibility | none | unarchive |
| Trash LibraryItem | LibraryItem tombstone/recovery snapshot | retained during recovery window | restore |
| Remove LogEvent | exact event-removal generation | removes only that occurrence from projection | append an inverse restore event for that exact active removal; never duplicate the occurrence |
| Unfollow podcast | subscription | listening history retained | follow again |
| Delete download | device-local `DownloadAsset` | playback/history retained | download again |
| Permanent delete | selected aggregate plus sync tombstone; retained LogEvents seal privacy-minimized tombstoned-subject snapshots | explicit, previewed consequence without orphaning retained history | only a currently available/decryptable/compatible/count-reconciled full lossless backup if policy permits |
| Delete all app data | complete private store and iCloud scope | explicit irreversible consequence | only a currently available/decryptable/compatible/count-reconciled full lossless external backup under strict recovery policy |

The recommended 30-day Trash window remains a decision under
`DEC-DELETE-001`; screens describe it as a recommended policy until the
decision is locked, not as shipped behavior.

## Settings hierarchy

1. **Appearance** — paired theme, layout density, artwork treatment.
2. **Library** — categories, category search region, default destination,
   default tracking modes, custom fields, Pile and pinned layouts.
3. **Home and Navigation** — Library, Enjoying, and Logbook section order and
   presentation preferences; the three release-one destinations cannot be
   replaced by hidden Player or Planner placeholders.
4. **Tracking and Logbook** — completion/log defaults, episode spoiler policy,
   resurfacing preferences, rating display.
5. **Notifications** — release visibility, reminder permissions, and delivery
   preferences for capabilities present in the tracker release.
6. **Sync and Integrations** — default-on private iCloud status and opt-out,
   Trakt, conflict journal,
   retries, diagnostics.
7. **Data Management** — import, export, backup, restore, Trash, delete all.
8. **Privacy and System Integration** — Spotlight, Intents, separately approved
   widgets/extensions, analytics consent if ever added, diagnostics export, and
   cosmetic/supporter purchase status if separately approved.
9. **About and Support** — version, privacy information, acknowledgements,
    support and App Store review-safe provenance.

Accessibility settings remain system-owned unless DownTimed has a genuine
app-specific choice. The app reacts to Dynamic Type, VoiceOver, Reduce Motion,
Reduce Transparency, Increase Contrast, Differentiate Without Color, and button
shape preferences rather than duplicating them as cosmetic toggles.

## Selected-sync validation boundary visible to IA

`DEC-SYNC-001` selects the explicit local-store plus `CKSyncEngine` topology.
Before production schema freeze, that topology must prove the same UI contract:

- local edits acknowledge immediately;
- offline edits remain editable;
- duplicate creation and relationship races are repairable;
- delete/edit races do not resurrect records;
- iCloud sign-out or replacement never silently mixes accounts;
- queued, synced, conflicted, quarantined, and failed states are inspectable;
- backup and restore can verify record counts and stable IDs.

The IA exposes no implementation selector. If the selected adapter cannot
satisfy a behavior, the affected release promise is removed or repaired before
the full persistence schema is frozen; managed sync is not substituted
silently.

## Stable-ID ledger

| Prefix | Inclusive range | Count |
|---|---:|---:|
| `DT-SHELL` | `DT-SHELL-001`–`DT-SHELL-006` | 6 |
| `DT-LIB` | `DT-LIB-001`–`DT-LIB-010` | 10 |
| `DT-TRACK` | `DT-TRACK-001`–`DT-TRACK-008` | 8 |
| `DT-TV` | `DT-TV-001`–`DT-TV-005` | 5 |
| `DT-RATING` | `DT-RATING-001`–`DT-RATING-003` | 3 |
| `DT-NOTE` | `DT-NOTE-001` | 1 |
| `DT-PEOPLE` | `DT-PEOPLE-001`–`DT-PEOPLE-002` | 2 |
| `DT-PLAYER` | `DT-PLAYER-001`–`DT-PLAYER-008` | 8 |
| `DT-PLAN` | `DT-PLAN-001`–`DT-PLAN-007` | 7 |
| `DT-LOG` | `DT-LOG-001`–`DT-LOG-005` | 5 |
| `DT-DATA` | `DT-DATA-001`–`DT-DATA-009` | 9 |
| `DT-SYNC` | `DT-SYNC-001`–`DT-SYNC-011` | 11 |
| `DT-SYS` | `DT-SYS-001`–`DT-SYS-010` | 10 |
| `FLOW-DT` | 24 named IDs in the Core journey map | 24 |

Total DownTimed requirements defined here: **85** private core/roadmap
requirements. Superseded Community IDs remain historical references only and
are not part of the normative count. Active ranges are reserved; new
requirements append within their prefix and never renumber existing IDs.
