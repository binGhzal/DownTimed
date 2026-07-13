# DownTimed Information Architecture

Status: pre-implementation native product specification
Applies to: iPhone and iPad
Implementation status: not started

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
the expanded success/failure/cancel/offline/interruption/recovery contracts and
diagrams belong in [09 DownTimed flow atlas](09-downtimed-flow-atlas.md), and
release evidence belongs in [08 Test and release strategy](08-test-and-release-strategy.md).

The compact `FLOW-DT-*` table in this file defines the canonical journey IDs.
File `09` is the detailed behavioral and visual authority for those IDs; a
surface may not introduce a second write path that bypasses its contract.

## Product boundary

- `DT-SHELL-001` through `DT-SYS-009` describe a fully native SwiftUI product.
- iPhone uses a tab bar, `NavigationStack`, native search, menus, and sheets.
- iPad uses adaptive `NavigationSplitView`, inspectors where useful, keyboard
  commands, pointer interaction, drag and drop, and multi-selection.
- Every iPad window owns only noncanonical scene presentation state (navigation
  path, selection, search/filter, inspector visibility, scroll anchors, and
  uncommitted drafts). All scenes resolve stable IDs against the same canonical
  repository and no scene state enters CloudKit, backup, outbox, or domain
  history.
- No screen selects a household, person, role, shared space, or participant.
- No screen assumes a web session, email login, PostgreSQL server, or Mac-only
  window geometry.
- Player and Planner are modeled at full destination depth but are outside the
  user-approved tracker-first release-one milestone; their IA is not provisional.
- Persistence topology is `prototype-first` under `DEC-SYNC-001`. UI promises
  local commit, recoverability, and understandable sync state without claiming
  that either managed SwiftData sync or explicit `CKSyncEngine` has been chosen.

## Stable requirement inventory

All requirements are `required` and `not-started` unless the row explicitly
says `prototype-first` or `decision`.

### Shell and navigation

| ID | Requirement | Status |
|---|---|---|
| `DT-SHELL-001` | Provide an adaptive five-area shell: Library, Enjoying, Player, Planner, and Logbook. | required |
| `DT-SHELL-002` | Make global search and Add reachable from every primary area without adding a sixth permanent tab. | required |
| `DT-SHELL-003` | Launch into usable local data, run onboarding when needed, and disclose protected-data-unavailable, migration, and iCloud readiness without treating an unopened protected store as empty, corrupt, signed out, or ready. Offline access remains usable after protected data becomes available. | prototype-first |
| `DT-SHELL-004` | Present item, episode, planner-entry, conflict, and import detail with native push, sheet, inspector, or popover behavior appropriate to size class; each window keeps scene-scoped noncanonical navigation, selection, search, scroll, and draft state and re-resolves stable IDs after sync, delete, restore, or account/store replacement. | required |
| `DT-SHELL-005` | Expose queued, syncing, synced, needs-attention, paused, and failed states in plain language. | required |
| `DT-SHELL-006` | Centralize Settings, Trash, Data Management, integrations, and diagnostics without turning them into a primary content tab. | required |

### Library and organization

| ID | Requirement | Status |
|---|---|---|
| `DT-LIB-001` | Provide one undeletable Pile as the inbox for untriaged captures; Pile is a placement, not a consumption status. | required |
| `DT-LIB-002` | Capture from catalog search, local search, URL, ISBN, RSS, Share Sheet, manual input, App Intent, Shortcut, and import. | required |
| `DT-LIB-003` | Detect exact and probable duplicates before commit and offer open existing, merge, keep separate, or cancel as semantically valid. | prototype-first |
| `DT-LIB-004` | Create custom items and categories with editable metadata, artwork, destination, fields, release date, and tracking defaults. | required |
| `DT-LIB-005` | Support Todo, Collection, and Smart Lists. Completion on Todo/Collection membership is owned by its canonical manual `ListEntry`, never the `LibraryItem`; Smart List membership is derived and read-only for entry completion, though an explicit action may target another declared canonical owner. | required |
| `DT-LIB-006` | Create, rename, reorder, move, duplicate, archive, trash, and restore list groups and lists. | required |
| `DT-LIB-007` | Build Smart Lists from inspectable rules; derived membership never creates duplicate physical ListEntries. | required |
| `DT-LIB-008` | Support reusable tags, typed custom fields, built-in category preferences, and custom-category assignments as orthogonal organization. | required |
| `DT-LIB-009` | Support list layouts, artwork shapes, grouping, sorting, manual order, pinned lists/items, selection, bulk actions, and non-gesture alternatives. | required |
| `DT-LIB-010` | Keep remove-placement, archive, trash, restore, and permanent delete distinct in language and behavior. | required |

### Tracking and Enjoying

| ID | Requirement | Status |
|---|---|---|
| `DT-TRACK-001` | Start, pause, resume, complete, abandon, cancel, reopen, and repeat a tracking session without rewriting earlier sessions. | required |
| `DT-TRACK-002` | Implement Just Enjoying with start/end state and no fabricated quantitative progress. | required |
| `DT-TRACK-003` | Implement Quick Log as an occurrence that may be recorded without first entering an active session. | required |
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
| `DT-RATING-002` | Set, revise, clear, backdate, import, and sync ratings through auditable RatingEvents. | required |
| `DT-RATING-003` | Allow display-scale and rating-field customization without changing canonical history or making ratings mandatory. | required |

### Private notes and reviews

| ID | Requirement | Status |
|---|---|---|
| `DT-NOTE-001` | Create, attach, revise, correct, and remove private item/session/episode notes or reviews with optional attachments; never publish them socially or expose them to providers without explicit future consent. | required |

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
| `DT-DATA-005` | Create and verify a versioned backup; classify every RecoveryPoint as `losslessRestorable`, `interoperableLossyImport`, or `diagnosticOnly`; configure approved destination/cadence/retention; and restore through source-account/schema/scope validation, preview, rollback point, immutable-staging fork, merge/replace or policy-reviewed seed, exact-once target publication, atomic binding switch, and post-restore verification. A strict erase gate accepts only a currently available, decryptable, schema-compatible, count-reconciled full `losslessRestorable` point that survives the selected erase scope. | decisions: `DEC-BACKUP-SCHEDULE-001`, `DEC-RESTORE-ACCOUNT-001` |
| `DT-DATA-006` | Exclude every device-operational event/entity, OAuth/private-feed secret or reference, transient cache, timer/system receipt, download job, and device-local podcast audio from portable exports/backups while disclosing omissions. | required |
| `DT-DATA-007` | Protect attachments and policy-safe import evidence, retain source-safe checksums/parser/adapter versions/redaction manifests, and include artifact bytes only under an explicit backup policy that cannot reintroduce reusable credentials. | required |
| `DT-DATA-008` | Provide soft Trash, higher-generation restore, compact-barrier permanent delete, and account-wide delete-data flows with dependent-owner preview, strict lossless recovery-point survival where policy requires it, typed confirmation, generation fencing, and honest requested/cleanup-pending/verified states. Purging a subject referenced by retained LogEvents seals an explicit privacy-minimized tombstoned-subject snapshot for those events before removing the live subject payload. | decisions: `DEC-DELETE-001`, `DEC-ERASE-RECOVERY-001`, `DEC-DEVICE-ERASE-QUARANTINE-001`, `DEC-ERASE-BARRIER-001` |

### Private iCloud and Trakt sync

| ID | Requirement | Status |
|---|---|---|
| `DT-SYNC-001` | Treat the local repository as canonical and external providers as adapters with provenance. | required |
| `DT-SYNC-002` | Sync only through the person's private iCloud database; never create shared-database or `CKShare` flows. | required |
| `DT-SYNC-003` | Commit locally first and enqueue idempotent outbox work; UI success and normal session completion never wait for network acceptance or acknowledgements from every registered device. A server/aggregate epoch CAS rejects stale offline terminal publication into an inspectable conflict instead of using fleet-wide ACK as a completion barrier. | prototype-first |
| `DT-SYNC-004` | Merge append-only events and disjoint field edits automatically while journaling meaningful same-field conflicts. | prototype-first |
| `DT-SYNC-005` | Propagate recoverable soft Trash, purge barriers, compact tombstones, and higher-generation restore without resurrection or silent destructive cascades; an offline old device cannot make a retired generation current. | prototype-first |
| `DT-SYNC-006` | Handle iCloud unavailable, sign-out, account replacement, private-cloud erase, partial hydration, retry, and repair with account/store-generation-bound work, quarantining prior outbox data and preserving explicitly retained local-only data. | prototype-first |
| `DT-SYNC-007` | Connect Trakt through OAuth, sync only the nonsecret ExternalAccount connection intent, store credentials as per-device Keychain bindings, relink an existing synced account intent instead of duplicating it, elect exactly one credential-capable device at a time for provider sync, disclose scope, and keep connection optional. | required |
| `DT-SYNC-008` | Preview Trakt initial merge and run cursor-based pull, reconcile, push, and verification phases. | required |
| `DT-SYNC-009` | Preserve local history on Trakt deletion/disconnect and require explicit consent for destructive remote pushes. | required |
| `DT-SYNC-010` | Expose operation counts, last success, queue, retries, conflicts, and repair actions without exposing CloudKit implementation jargon. | required |

### System integration and settings

| ID | Requirement | Status |
|---|---|---|
| `DT-SYS-001` | Follow system light/dark appearance while allowing paired adaptive theme selection and accessible semantic color fallbacks. | required |
| `DT-SYS-002` | Configure enabled categories, default tracking modes, tabs, home sections, layouts, Player, Planner, notifications, and privacy without deleting hidden data. | required |
| `DT-SYS-003` | Index eligible local entities in Spotlight only through a conservative persisted-field ceiling safe regardless of later lock state, and support Share Sheet, App Intents, Shortcuts, Siri, keyboard commands, and deep links with entity resolution. Share-extension input is bounded and device-local in an App Group ledger with explicit `prepared` → `claimed` → `committed`/`cancelled`/`expired` ownership before canonical capture. | required |
| `DT-SYS-004` | Provide privacy-safe widgets and controls that reveal only user-selected content and require confirmation for sensitive mutations. | required |
| `DT-SYS-005` | Make every primary action operable with VoiceOver, Voice Control, Switch Control, Full Keyboard Access, large Dynamic Type, and non-gesture alternatives. | required |
| `DT-SYS-006` | Schedule background sync, metadata, release, reminder, and podcast work with idempotent resumable jobs, visible failure state, and a nonfailure `protectedDataUnavailable` deferral that performs no canonical read, checkpoint, credential access, or empty-store inference until protected data is available. | prototype-first |
| `DT-SYS-007` | Restrict on-device AI to explainable read tools and previewed mutations; external or destructive actions require explicit confirmation. | required |
| `DT-SYS-008` | If entitlements are introduced, never gate reading existing data, export, restore, accessibility, cleanup, or cause synced devices to interpret the same record differently. | decision: `DEC-BUSINESS-001` |
| `DT-SYS-009` | Externalize all user-facing copy, use locale-aware dates/numbers/units, support bidirectional text and right-to-left layout, and define the launch-language policy without embedding English-only identity keys. | decision: `DEC-LOCALIZATION-001` for launch languages |

## Adaptive product hierarchy

```mermaid
flowchart TB
  Entry["Launch and system entry points"] --> Phone["iPhone tab shell"]
  Entry --> Pad["iPad split-view shell"]

  Phone --> PLib["Library"]
  Phone --> PEnjoy["Enjoying"]
  Phone --> PPlayer["Player"]
  Phone --> PPlan["Planner"]
  Phone --> PLog["Logbook"]

  Pad --> Sidebar["Primary sidebar"]
  Sidebar --> ILib["Library sources"]
  Sidebar --> IEnjoy["Enjoying sources"]
  Sidebar --> IPlayer["Player sources"]
  Sidebar --> IPlan["Planner sources"]
  Sidebar --> ILog["Logbook sources"]
  Pad --> Content["Content column"]
  Content --> Detail["Detail or inspector"]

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
- The mini-player sits above the tab bar and expands to the Player now-playing
  screen without changing the selected tab unexpectedly.
- Settings is opened from a toolbar menu and returns focus to its invoker.

### iPad navigation contract

- `NavigationSplitView` adapts from two to three columns without changing task
  ownership: source, collection, then detail.
- Sidebar sections mirror the five iPhone tabs and expose their source lists.
- Selection, bulk operations, list reordering, and drag/drop have menu and
  keyboard alternatives.
- Item detail can occupy the detail column; short metadata and queue controls
  may use an inspector. Import review and conflict review use full-width content
  with a stable row selection and detail pane.
- Compact-width iPad falls back to the iPhone hierarchy, not a separate product.
- Opening a second window creates a new scene presentation owner, not another
  repository or mutable copy. A scene-restoration payload may contain only
  stable IDs and noncanonical UI state; on resume it drops or repairs stale
  selections and drafts rather than recreating deleted data or rebinding work.

## Full screen and presentation-state inventory

Every data-backed screen supports the applicable states `loadingLocal`,
`content`, `empty`, `offline`, `queued`, `syncing`, `needsAttention`, `failed`,
and `readOnlyDuringMigration`. Empty is never represented by an endless
spinner. A provider outage never hides saved local content.

| Area | Screen or presentation | Required content and actions | iPhone | iPad | Requirement owners |
|---|---|---|---|---|---|
| Launch | Store and migration gate | protected-data availability, local-store open, schema migration, recoverable/fatal distinction; protected bytes unavailable is deferred, never empty/corrupt | launch phase | launch phase | `DT-SHELL-003`, `DT-DATA-005` |
| Launch | iCloud readiness | available, unavailable, signed out, restricted, account changed, hydrating | onboarding/status sheet | status detail | `DT-SHELL-003`, `DT-SYNC-006` |
| Onboarding | Privacy and ownership | private library, local-first behavior, no household setup | paged flow | centered flow | `DT-SHELL-003`, `DT-SYNC-002` |
| Onboarding | Category setup | built-in categories, defaults, skip | paged flow | form/detail | `DT-SYS-002`, `DT-LIB-004` |
| Onboarding | Migration offer | TV Time rescue, backup restore, Trakt later, skip | paged flow | form/detail | `DT-DATA-001`, `DT-SYNC-007` |
| Shell | Library Home | Pile count, pinned lists/items, recent capture, suggested/resurfaced items, sync summary | tab root | source/content | `DT-SHELL-001`, `DT-LIB-001`, `DT-TRACK-008` |
| Shell | Global search | local results first, disclosed provider sections, local recent/empty state; provider trending only if selected by `DEC-SEARCH-001` | sheet/search | toolbar search/content | `DT-SHELL-002`, `DT-LIB-002` |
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
| Detail | LibraryItem detail | metadata, placements, tracking, fields, notes, history, external sources, archive/trash | push | detail column | `DT-SHELL-004`, `DT-LIB-010`, `DT-TRACK-001` |
| Enjoying | Enjoying overview | All, Finish Tonight, On a Roll, Dusty, paused, categories | tab root | source/content | `DT-TRACK-008` |
| Tracking | Choose/change mode | five modes, recommended reason, conversion consequences | sheet | inspector/sheet | `DT-TRACK-001` through `DT-TRACK-006` |
| Tracking | Progress editor | current value, unit, total, correction, effective date | sheet | inspector | `DT-TRACK-004` |
| Tracking | Journal | entries, add, edit, effective date, remove | push | content/detail | `DT-TRACK-005`, `DT-LOG-003` |
| Tracking | Checklist | hierarchy, complete/undo/range operations | push | content/detail | `DT-TRACK-006` |
| Tracking | Partial-completion choice | finish here, fill and finish, cancel | confirmation sheet | dialog | `DT-TRACK-007` |
| TV | Show and season detail | next episode, seasons, aired progress, caught up, time remaining | push | content/detail | `DT-TV-001` through `DT-TV-005` |
| TV | Episode detail | spoiler-safe metadata, completion, backdate, repeat, skip | push/sheet | detail/inspector | `DT-TV-002`, `DT-TV-003` |
| Rating | Rating editor | display scale, clear, effective date, provider difference | sheet | popover/inspector | `DT-RATING-001` through `DT-RATING-003` |
| Detail | Private note/review editor | authored text, target item/session/episode, attachments, correction lineage, remove | sheet/push | detail/inspector | `DT-NOTE-001` |
| Player | Player home | Up Next, Played, Archived, Skipped, followed shows, playlists | tab root | source/content | `DT-PLAYER-001`, `DT-PLAYER-002`, `DT-PLAYER-008` |
| Player | Podcast discovery/show | catalog/RSS, follow, episodes, show settings | push | content/detail | `DT-PLAYER-001`, `DT-PLAYER-006` |
| Player | Now Playing | artwork, transport, speed, chapters, timer, notes, route | full-screen push | detail/inspector | `DT-PLAYER-003`, `DT-PLAYER-004`, `DT-PLAYER-007` |
| Player | Queue and playlists | reorder, add/remove, insertion policy, bulk archive/skip | push | content/detail | `DT-PLAYER-002` |
| Player | Downloads and storage | device usage, policies, retry, delete, downloaded-only | settings push | settings content | `DT-PLAYER-005`, `DT-PLAYER-006` |
| Planner | Planner home | Upcoming, Today, Past, Someday, type/category filters | tab root | source/content | `DT-PLAN-001`, `DT-PLAN-002` |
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
| Settings | Settings root | Appearance, Library, Tracking, Player, Planner, Notifications, Sync, Data, Privacy, About | push | source/content | `DT-SHELL-006`, `DT-SYS-001`, `DT-SYS-002` |
| System | Intent/entity confirmation | resolved entity, proposed mutation, confirmation, result; Share input claims one device-local App Group staging owner before capture | system sheet | system sheet | `DT-SYS-003`, `DT-SYS-007` |

## Launch and onboarding flow

```mermaid
stateDiagram-v2
  [*] --> OpenLocalStore
  OpenLocalStore --> MigrationGate
  MigrationGate --> Recovery: migration cannot complete safely
  MigrationGate --> CheckOnboarding: local store ready
  CheckOnboarding --> CheckICloud: onboarding complete
  CheckOnboarding --> ExplainOwnership: first run
  ExplainOwnership --> ChooseCategories
  ChooseCategories --> OfferMigration
  OfferMigration --> FirstCapture
  OfferMigration --> CompleteOnboarding: skip
  FirstCapture --> CompleteOnboarding
  CompleteOnboarding --> CheckICloud
  CheckICloud --> Hydrate: private iCloud available
  CheckICloud --> ReadyLocal: unavailable or offline
  Hydrate --> ReadySynced
  Hydrate --> ReadyLocal: partial or delayed
  ReadyLocal --> [*]: usable offline
  ReadyLocal --> ReadySynced: sync later succeeds
  ReadySynced --> [*]
  Recovery --> [*]
```

`ReadyLocal` is a successful usable state, not onboarding failure. Account-change
handling is defined by `FLOW-DT-CLOUD-001` and the prototype-first policy in
[04 Domain and sync](04-downtimed-domain-and-sync.md).

## Core journey map

| Flow ID | Entry | Required terminal outcome | Requirement owners |
|---|---|---|---|
| `FLOW-DT-ONBOARD-001` | first launch or reset onboarding | usable local library with explicit private-iCloud state | `DT-SHELL-003`, `DT-SYNC-002`, `DT-SYNC-006` |
| `FLOW-DT-SEARCH-001` | global or scoped search | local and provider results remain distinguishable; open, capture, or cancel produces no duplicate item | `DT-SHELL-002`, `DT-LIB-002`, `DT-LIB-003`, `DT-SYS-003` |
| `FLOW-DT-CAPTURE-001` | Add, search, share, URL, ISBN, RSS, Intent | one intentional capture or a clear cancel/failure with no partial object | `DT-SHELL-002`, `DT-LIB-002` through `DT-LIB-004` |
| `FLOW-DT-TRIAGE-001` | Pile or selection | placement moved/copied/filed without lifecycle/history mutation | `DT-LIB-001`, `DT-LIB-005`, `DT-LIB-009` |
| `FLOW-DT-TRACK-001` | Start or change tracking | valid session and mode with local event committed | `DT-TRACK-001` through `DT-TRACK-006` |
| `FLOW-DT-TV-001` | show/season/episode | explicit episode/range event and correctly derived next/caught-up state | `DT-TV-001` through `DT-TV-005` |
| `FLOW-DT-COMPLETE-001` | Finish action | explicit partial-progress decision, locally committed ended session, at most one new LogEvent, and queued sync; normal completion never waits for every registered-device ACK | `DT-TRACK-007`, `DT-LOG-001` |
| `FLOW-DT-REPEAT-001` | reopen/rewatch/reread/replay/relisten/correct ending | repeat creates a new session/event while preserving the original occurrence; accidental-ending reopen atomically appends audited compensation and creates exactly one linked successor while keeping the ended session immutable and inactive | `DT-TRACK-001`, `DT-LOG-001`, `DT-LOG-004` |
| `FLOW-DT-RATING-001` | item/log completion/rating editor | auditable rating set, revised, cleared, or cancelled | `DT-RATING-001` through `DT-RATING-003` |
| `FLOW-DT-NOTE-001` | item/session/episode detail or Logbook | private note/review committed, corrected, removed, or cancelled without social/provider publication | `DT-NOTE-001`, `DT-DATA-007` |
| `FLOW-DT-LOG-001` | Logbook or event-producing flow | browse/correct/backdate/remove/restore without corrupting item state or duplicating an occurrence; retained history survives subject purge through its explicit tombstoned-subject snapshot | `DT-LOG-001` through `DT-LOG-005` |
| `FLOW-DT-PLAYER-001` | podcast search, RSS, show, queue | followed/queued/downloaded/played/archived state committed and resumable | `DT-PLAYER-001` through `DT-PLAYER-008` |
| `FLOW-DT-PLAN-001` | Planner Add, release, linked item | valid entry/reminder/trip mutation with optional LogEvent | `DT-PLAN-001` through `DT-PLAN-007` |
| `FLOW-DT-IMPORT-TV-001` | TV Time export | raw artifact preserved; staged rows reviewed, committed or cancelled; counts reconcile | `DT-DATA-001`, `DT-DATA-003` |
| `FLOW-DT-IMPORT-001` | any supported import/backup | versioned adapter result committed idempotently, cancelled under a prepublication fence, or rolled back through per-owner compensating events/tombstones and queued destination intents | `DT-DATA-002`, `DT-DATA-003`, `DT-DATA-007` |
| `FLOW-DT-TRAKT-001` | Connect Trakt or Sync now | verified cursor/operations or inspectable partial failure; local data retained | `DT-SYNC-007` through `DT-SYNC-010` |
| `FLOW-DT-CLOUD-001` | local edit, remote change, retry, account event | local data preserved and records synced, queued, conflicted, or safely quarantined | `DT-SYNC-002` through `DT-SYNC-006` |
| `FLOW-DT-BACKUP-001` | export/backup/restore | capability-classified verified artifact or verified restore with rollback point; strict erase accepts only a full lossless currently revalidated point | `DT-DATA-004` through `DT-DATA-007` |
| `FLOW-DT-DELETE-001` | remove/archive/trash/permanent delete | intended ownership layer changed, recovery terms explicit, tombstone queued | `DT-LIB-010`, `DT-DATA-008`, `DT-SYNC-005` |
| `FLOW-DT-SETTINGS-001` | Settings or system permission result | preference committed locally without deleting hidden category/tab data | `DT-SYS-001`, `DT-SYS-002`, `DT-SHELL-006` |
| `FLOW-DT-SYSTEM-001` | Spotlight, widget, Shortcut, Siri, share, URL, AI | entity resolved; persisted Spotlight data never exceeds its lock-independent ceiling; Share staging reaches committed/cancelled/expired exactly once; read result returned or mutation explicitly confirmed and committed | `DT-SYS-003`, `DT-SYS-004`, `DT-SYS-007` |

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
  SessionActive --> Paused: pause
  Paused --> SessionActive: resume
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
3. **Tabs and Home** — module visibility and section order. Hiding Player does
   not implicitly stop podcast syncing; syncing is a separate explicit setting.
4. **Tracking and Logbook** — completion/log defaults, episode spoiler policy,
   resurfacing preferences, rating display.
5. **Player** — seek, speed, queue, series mode, downloads, storage, per-show
   overrides.
6. **Planner and Notifications** — weather units, release visibility,
   reminders, Planner-to-Logbook policy.
7. **Sync and Integrations** — private iCloud status, Trakt, conflict journal,
   retries, diagnostics.
8. **Data Management** — import, export, backup, restore, Trash, delete all.
9. **Privacy and System Integration** — Spotlight, widgets, Intents, analytics
   consent if ever added, diagnostics export, and entitlement safeguards if a
   business model is introduced.
10. **About and Support** — version, privacy information, acknowledgements,
    support and App Store review-safe provenance.

Accessibility settings remain system-owned unless DownTimed has a genuine
app-specific choice. The app reacts to Dynamic Type, VoiceOver, Reduce Motion,
Reduce Transparency, Increase Contrast, Differentiate Without Color, and button
shape preferences rather than duplicating them as cosmetic toggles.

## Architecture-spike boundary visible to IA

`DEC-SYNC-001` is an explicit schema-freeze gate. The managed SwiftData and
explicit `CKSyncEngine` prototypes must both prove the same UI contract:

- local edits acknowledge immediately;
- offline edits remain editable;
- duplicate creation and relationship races are repairable;
- delete/edit races do not resurrect records;
- iCloud sign-out or replacement never silently mixes accounts;
- queued, synced, conflicted, quarantined, and failed states are inspectable;
- backup and restore can verify record counts and stable IDs.

The IA does not expose an implementation selector and does not guess the spike
winner. If one candidate cannot satisfy these behaviors, it is rejected before
the full persistence schema is frozen.

## Stable-ID ledger

| Prefix | Inclusive range | Count |
|---|---:|---:|
| `DT-SHELL` | `DT-SHELL-001`–`DT-SHELL-006` | 6 |
| `DT-LIB` | `DT-LIB-001`–`DT-LIB-010` | 10 |
| `DT-TRACK` | `DT-TRACK-001`–`DT-TRACK-008` | 8 |
| `DT-TV` | `DT-TV-001`–`DT-TV-005` | 5 |
| `DT-RATING` | `DT-RATING-001`–`DT-RATING-003` | 3 |
| `DT-NOTE` | `DT-NOTE-001` | 1 |
| `DT-PLAYER` | `DT-PLAYER-001`–`DT-PLAYER-008` | 8 |
| `DT-PLAN` | `DT-PLAN-001`–`DT-PLAN-007` | 7 |
| `DT-LOG` | `DT-LOG-001`–`DT-LOG-005` | 5 |
| `DT-DATA` | `DT-DATA-001`–`DT-DATA-008` | 8 |
| `DT-SYNC` | `DT-SYNC-001`–`DT-SYNC-010` | 10 |
| `DT-SYS` | `DT-SYS-001`–`DT-SYS-009` | 9 |
| `FLOW-DT` | 21 named IDs in the Core journey map | 21 |

Total DownTimed requirements defined here: **80**. These ranges are reserved;
new requirements append within their prefix and never renumber existing IDs.
