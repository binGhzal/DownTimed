# Test and Release Strategy

Status: normative release-evidence specification with a partial automated suite
Reference date: 2026-07-15 (Asia/Dubai)
Native implementation status: Core Data is selected and production-composed;
SwiftData remains failed comparison evidence. Current evidence is 208 passing
Core Data host-target tests, 661 passing package tests, a 617-test non-UI
workspace slice, 15 fixture journeys on each device family, and the fixture-free
shipping journey on iPhone and iPad. No CloudKit adapter/container, signed
release candidate, minimum-OS/device matrix, or complete release evidence is
established. See the canonical [agent handoff](../../docs/agent-handoff.md).

This document defines the evidence required to freeze the architecture, accept
an implementation increment, and release DownTimed. It is read with the
[suite README](README.md), the
[scope and decision register](00-scope-and-decisions.md), and the
[accessibility and platform matrix](07-accessibility-and-platform-matrix.md),
and the normative
[iPad experience blueprint](18-ipad-experience-blueprint.md).

Every TEST identifier below is a specified acceptance contract. Its presence
does not mean the matching executable case has been implemented or passed;
current run evidence belongs in the handoff and the checked-in, fail-closed
[V1 traceability manifest](../Release/V1TestTraceability.json). That manifest
currently maps seven executable child cases as `notRun`; it does not promote
any parent TEST contract to complete.

## Test doctrine

1. **Test-drive domain behavior.** For production work, write one failing test
   for one behavior, observe the expected failure, implement the smallest
   change, observe the test pass, then refactor while the suite stays green.
2. **Reproduce defects before repair.** Every defect fix begins with a
   regression test that fails for the reported reason. A passing-only test is
   not proof that it detects the defect.
3. **Test semantic commands, not screen coordinates.** Touch, keyboard,
   VoiceOver, App Intent, widget, notification, and CarPlay entry points share
   the same command contracts.
4. **Use deterministic dependencies.** Inject clock, calendar, timezone,
   identifier generation, filesystem, network, notification scheduler, audio
   session, provider client, and sync transport.
5. **Keep external systems at the boundary.** Unit tests never require a live
   provider. Adapter contract tests use versioned fixtures and a mock server;
   a small live smoke suite verifies current OAuth and provider assumptions.
6. **Treat failures as states.** Offline, partial, cancelled, interrupted,
   duplicated, stale, quota-exceeded, unauthorized, and low-storage paths are
   first-class acceptance cases.
7. **Prefer invariant evidence over coverage percentage.** Coverage identifies
   unexecuted code; it does not prove identity, history, sync, privacy, or
   accessibility correctness.
8. **Never test against personal production data.** Controlled Apple IDs,
   CloudKit development containers, synthetic libraries, licensed fixtures,
   and redacted logs are required.

## Red-green-refactor workflow

~~~mermaid
flowchart LR
  Requirement["Stable requirement and acceptance example"] --> Red["Write focused failing test"]
  Red --> Observe["Run and confirm the expected failure"]
  Observe --> Green["Implement the smallest behavior"]
  Green --> Pass["Run focused test and affected suite"]
  Pass --> Refactor["Refactor without changing behavior"]
  Refactor --> Full["Run full required verification"]
  Full --> Evidence["Store result bundle and traceability record"]
  Evidence --> Requirement
~~~

For a migration, importer, or sync defect, red means the exact old store,
source file, operation ledger, or remote response reproduces the failure. For
an accessibility defect, red means the audit or assistive-technology task
demonstrably fails before the repair.

## Verification layers

~~~mermaid
flowchart TB
  Domain["Pure domain and state-transition tests"]
  Repo["Repository transaction and projection contracts"]
  Data["Schema migration, import, export, and backup fixtures"]
  Sync["CloudKit and Trakt adapter contracts"]
  Feature["Feature integration and SwiftUI state tests"]
  UI["End-to-end UI and accessibility task tests"]
  Device["Physical-device player, notification, privacy, and CarPlay tests"]
  Release["Performance, security, TestFlight, and App Store gates"]

  Domain --> Repo
  Repo --> Data
  Repo --> Sync
  Data --> Feature
  Sync --> Feature
  Feature --> UI
  UI --> Device
  Device --> Release
~~~

Lower layers run on every change. Device and live-provider tests run on a
controlled schedule and for every release candidate. No upper layer may waive
a failed lower-layer invariant.

## Test-case contract and evidence

Each implemented test record must contain:

| Field | Requirement |
|---|---|
| Stable ID | One parent TEST identifier from this document. IDs are never recycled. |
| Case key | One stable child key `<TEST-ID>/C###` for exactly one action/fault/oracle record. Keys are checked into the test manifest and never renumbered after evidence exists. |
| Traceability | Mapped DT requirement, FLOW journey, DATA owner, AX requirement where applicable, and RISK mitigated. |
| Preconditions | Store version, account state, network, permissions, locale, clock, fixture version, and device class. |
| Action | One semantic command or explicit sequence. |
| Oracle | Persisted event, projection, outbox state, UI result, focus result, provider request, and absence of forbidden effects. |
| Failure evidence | Exact expected red-state assertion or injected failure. |
| Platform | Unit host, simulator, physical iPhone, physical iPad, CarPlay, extension, or controlled service. |
| Result | Not run, pass, fail, quarantined with expiry, or not included in this approved release slice. |
| Artifact | XCTest result bundle, migration hash, fixture hash, audit report, redacted log, screenshot supplement, or device-run record. |

Quarantine is permitted only for a proven infrastructure flake with an owner,
an expiry of at most seven days, and a non-quarantined release-blocking
replacement. Data-loss, privacy, security, migration, sync, and accessibility
tests cannot be quarantined for release.

Compound acceptance rows are suite contracts, not permission to record one broad
pass. Every distinct choice, lifecycle state, crash boundary, response-loss
point, account/key condition, and expected terminal oracle is expanded into a
separate child case before implementation. A parameterized XCTest may share
code, but every parameter has its own case key, Result, and Artifact. The parent
TEST passes only when every required child in the approved release slice passes;
one covered branch can never mask an unrun sibling.

This is mandatory for `TEST-CLOUD-017` through `TEST-CLOUD-031` and for any other
row containing multiple injected boundaries. Their checked-in child manifest
must at least cross the applicable axes below without collapsing outcomes:

| Axis | Required distinct child records |
|---|---|
| Receipt timing | before submission, accepted response lost, locally attached, idempotent retry, and conflicting immutable digest. |
| Key material | available, missing before acceptance, missing after acceptance, restored wrong key, and verifier mismatch. |
| Registration lineage | pending-never-active, active, key-lost, retirement-pending, prepublication-retired, terminal-retired, and no local row with complete server history. |
| Coordinator ownership | initial owner, stale owner, accepted takeover, lost accepted key, server-time expiry/handoff, higher-token owner, and deterministic terminal receipt already accepted. |
| Inventory/recovery choice | unchanged, newly found retained record, response-lost deleted record, protected surviving point with usable device capability, portable point whose capability requires rebind, indefinitely creating/verification-stalled point, explicit no-recovery, lost destination, cancel with zero batches, and finish-only after any batch. |
| Crash boundary | before durable prepare, after external effect, after receipt/absence proof, before local adoption/checkpoint, and after terminal key cleanup. |
| Oracle | no mutation, retryable pending, blocked reviewed recovery, local-only cancel, exact verified erase, recovered-local-only, or one of the named composite terminal outcomes. |

### Repository enforcement profile

The stable child keys, ten case fields, traceability namespaces, result and
artifact kinds, quarantine constraints, parameter separation, compound-case
expansion, and CI traceability gate above are this document's direct normative
requirements.

The repository implements those requirements with additional fail-closed
mechanics. These mechanics are enforcement choices, not new product behavior:

- schema-versioned JSON plus strict enum and required-field decoding;
- one repository-relative executable source and exact test symbol per mapped
  child;
- repository-relative immutable artifact bytes with SHA-256, platform, toolchain,
  command, and exact source-tree fingerprint binding;
- a passing same-parent replacement plus explicit infrastructure-flake evidence
  for an otherwise permitted quarantine;
- an explicit required/excluded parent ledger whose exclusions reference a
  recorded decision; and
- complete-slice coverage review bound to the exact Product 08 bytes and a
  deterministic hash of the suite revision, branch, parent denominator, retired
  keys, every child definition, and every child scope disposition.

Development mode validates structure and truthfulness while reporting incomplete
scope and `notRun` cases as warnings. Release mode derives source provenance from
actual tracked plus untracked, nonignored repository bytes, rejects incomplete or
unreviewed coverage, and requires current durable evidence for every included
child. Release evidence is excluded from the source fingerprint only to avoid a
self-reference cycle; its own bytes remain independently hashed.

## Test environments

| Environment | Purpose | Required controls |
|---|---|---|
| Pure Swift host tests | Domain events, identities, progress, recurrence, merge, and policies. | Seeded identifiers, fixed clock/calendar/timezone, no filesystem or network. |
| In-memory/local repository | Transaction, projection, index, outbox, tombstone, and query contracts. | Same repository contract suite runs against every persistence implementation. |
| Versioned store fixtures | Forward migration and interrupted-migration recovery. | One immutable fixture per released schema and representative large/corrupt variants. |
| CloudKit development container | Account, record-zone, partial failure, batching, quota, and multi-device behavior. | Dedicated test Apple IDs, disposable zones, deterministic cleanup, no personal data. |
| Provider mock server | Trakt and metadata request/response contracts. | Recorded licensed fixtures, controllable latency/status/rate limit, request journal. |
| Simulator matrix | SwiftUI composition, navigation, localization, most UI automation, and any separately approved widget/extension. | iPhone and iPad size classes, light/dark, locales, permissions, network profiles. |
| Physical iPhone and iPad | VoiceOver, background audio, route changes, lock screen, downloads, thermal and low-storage behavior. | Release OS generation, previous supported point release where available, clean and upgrade installs. |
| CarPlay simulator and hardware route | Conditional Player controls, templates, remote commands, and privacy. | Approved entitlement and Player included in the release slice. |
| TestFlight | Signed production-like binary, receipt/entitlement, upgrade, privacy manifest, and operational evidence. | Release-candidate build, redacted diagnostics, staged internal then external cohorts. |

Apple references:

- [Testing with Xcode](https://developer.apple.com/documentation/xcode/testing)
- [TestFlight overview](https://developer.apple.com/testflight/)
- [SwiftData device sync](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices)
- [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5)
- [CloudKit schema considerations](https://developer.apple.com/documentation/coredata/creating-a-core-data-model-for-cloudkit)
- [Background URLSession downloads](https://developer.apple.com/documentation/foundation/downloading-files-in-the-background)
- [AVAudioSession](https://developer.apple.com/documentation/avfaudio/avaudiosession)
- [Scheduling local notifications](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app)

## Shell and lifecycle tests

| Test | Acceptance contract |
|---|---|
| **TEST-SHELL-001** | A first launch with no iCloud account opens a usable local library and explains that cloud sync is unavailable without blocking capture or export. |
| **TEST-SHELL-002** | Cold launch while cloud hydration is incomplete shows a hydration state, not a confirmed empty library, and prevents an accidental duplicate bulk import. |
| **TEST-SHELL-003** | Deep links from Spotlight, App Intent, notification, URL, and any separately approved widget/Share extension route to the canonical item or a recoverable not-found state. Without extension approval, archive inspection proves those targets and entitlements are absent. |
| **TEST-SHELL-004** | Termination and relaunch restore committed navigation-independent work but do not restore a stale destructive confirmation or leak another account's selection. Separate child cases cover scene destruction/recreation with a valid route, deleted target, account/store-generation change, protected data unavailable before first unlock, and later unlock; locked launch keeps a temporary unavailable state and never materializes a confirmed-empty store, stale route, or destructive sheet. |
| **TEST-SHELL-005** | iPhone tab and NavigationStack state survives backgrounding without losing an in-progress safe draft. |
| **TEST-SHELL-006** | iPad compact, regular, Stage Manager, and multiwindow scenes share domain state while preserving independent navigation and base revisions. Required child cases cover regular-to-compact and compact-to-regular transitions during browse and safe editing, independent two-scene restoration, concurrent same-item edits, same-window and interwindow copy/move drag with a valid destination, stale/deleted destination, cross-account rejection, protected-data loss, and the keyboard/VoiceOver destination-picker equivalent. No case replays a command, loses a safe draft, serializes private drag fields, or steals another scene's focus. |
| **TEST-SHELL-007** | System appearance and paired theme changes update every active scene without forcing light or dark mode. |
| **TEST-SHELL-008** | Account change, erase, or trash invalidates stale routes, Spotlight items, secondary-window selections, and any separately approved widget projection. |
| **TEST-SHELL-009** | Missing, protected/unavailable, corrupt, and unsupported onboarding receipts remain distinct. Only missing presents first disclosure. The resolved `DEC-ONBOARDING-RECEIPT-REPAIR-001` branch either performs re-disclosed exact-byte/digest-bound compare-and-replace or exposes fail-closed update/support only. Both branches leave the canonical root untouched until a valid receipt is durably present; changed repair bytes abort without mutation. |

## Library, identity, and organization tests

| Test | Acceptance contract |
|---|---|
| **TEST-LIB-001** | Two provider records with the same title but different year, type, edition, platform, or namespace remain distinct. |
| **TEST-LIB-002** | Two manual records with the same normalized title remain distinct until an explicit merge. |
| **TEST-LIB-003** | Exact external identity claims converge to one canonical content record while retaining both source observations and local placements. |
| **TEST-LIB-004** | Merge creates aliases and a reversible write ledger; undo after later user edits preserves those edits and restores valid references. |
| **TEST-LIB-005** | An item can belong to multiple to-do and Collection lists without one entry's completion, reopen, hide, or unhide changing another entry, LibraryItem visibility, session, or existing Logbook occurrence. Every entry-state command is base-revision checked and idempotent. |
| **TEST-LIB-006** | Removing from Pile, removing from a list, archiving, and trashing produce different events and effects. |
| **TEST-LIB-007** | Concurrent manual reorders converge to one deterministic order with no duplicate rank and no lost entry. |
| **TEST-LIB-008** | Smart List membership is derived from its versioned query and cannot create a duplicate canonical library item, materialized Smart `ListEntry`, or Smart-owned completion/hide state. An action from a Smart result must name a separate valid canonical owner. |
| **TEST-LIB-009** | Provider metadata refresh cannot overwrite a user override; reset-to-provider is an explicit command with history. |
| **TEST-LIB-010** | Disabling a built-in or custom category hides entry points without deleting existing items, events, fields, or exports. |
| **TEST-LIB-011** | Custom-field type or option evolution requires a dependency preview and explicit retain, migrate, retire, or backed-up trash choice; invalid values are never silently coerced. |
| **TEST-LIB-012** | Create, rename, move, duplicate, archive, trash, and restore list/group owners preserve the undeletable Pile and optional group relationship. Destructive previews show exact dependent counts; cancellation writes nothing; duplicate placements reference existing items; restoring a list with a missing group requires an explicit ungrouped/new-group choice without deleting item history. |
| **TEST-LIB-013** | Capture commits at most one chosen placement plus one optional start/Quick-Log action atomically; URL/feed network work never holds the local transaction open. |
| **TEST-LIB-014** | The DEC-SEARCH-001 choice keeps local search available offline; tokens, category browsing, or trending can be disabled without losing local results and disclose any provider/network use. An unavailable/corrupt local index offers a bounded fenced rebuild, manual capture, or cancel while preserving the query. Every provider failure preserves local results: retryable failures offer bounded retry respecting retry hints, while permanent authentication/policy/malformed-response failures never offer retry; both retain continue-local/manual/cancel paths without forcing another request. |
| **TEST-LIB-015** | The V1 custom-field union accepts and round-trips exactly text, number, date, link, checkbox, single select, and multi select. Select options preserve stable identities through rename, reorder, and migration. Formula, currency, unknown, and malformed definitions fail before commit without coercing existing values; Planner money remains unaffected. |

## Tracking and rating tests

| Test | Acceptance contract |
|---|---|
| **TEST-TRACK-001** | Just Enjoying starts an active session without inventing numeric progress. |
| **TEST-TRACK-002** | Quick Log creates exactly one dated LogEvent without a persistent session. Optional text/assets create one private note targeting that event, survive retry once, and never enter an adapter payload. |
| **TEST-TRACK-003** | Simple Counter accepts an explicit unit, absolute or delta semantics, optional total, and a progress decrease used as correction or rewind. |
| **TEST-TRACK-004** | Keep a Journal preserves ordered, backdateable entries and their original record times. |
| **TEST-TRACK-005** | Check Things Off references a versioned checkpoint set; provider checkpoint reorder does not relabel historical completions. |
| **TEST-TRACK-006** | Changing tracking mode creates a new configuration version and leaves prior events interpretable. |
| **TEST-TRACK-007** | Completing at partial progress preserves the current numerator and total snapshot; choosing mark-all records a distinct 100-percent outcome. |
| **TEST-TRACK-008** | Rewatch, reread, replay, and relisten create a new session without overwriting prior start, completion, progress, or rating events. |
| **TEST-TRACK-009** | Rating null and numeric zero remain distinct; raw scale and normalized display value round-trip without quantization oscillation. |
| **TEST-TRACK-010** | Correcting or removing one event rebuilds projections and statistics without mutating unrelated sessions. Accidental-ending reopen atomically appends one compensation and creates exactly one linked successor under the same idempotent operation; history-only Logbook correction creates no successor and never masquerades as reopen. |
| **TEST-TRACK-011** | Two devices starting the same item offline against one current-session generation base converge to at most one provisional current active-or-paused session, preserve both attempts, and expose an explicit repair conflict without losing history. |
| **TEST-TRACK-012** | Two compatible offline counter deltas persist their signed raw inputs and deterministically fold once; concurrent absolute/correction/fill assertions from the same base preserve both values and conflict instead of last-write-wins. |
| **TEST-TRACK-013** | Pause/resume/abandon/complete commands verify the lifecycle/progress base. Local completion acknowledgement never waits for every registered device ACK: it commits one provisional terminal candidate and reports local success offline. Resolution closes only the exact accepted candidate-set generation; it may finalize without an all-device ACK when the architecture's bounded candidate-set fence proves closure, while a later valid pre-fence candidate supersedes that generation and a late post-fence attempt becomes an explicit new conflict. Distinct concurrent terminal attempts retain evidence but resolve to one terminal generation and at most one LogEvent; automatic finalization is allowed only when one candidate causally dominates every accepted attempt, while incomparable candidates require an explicit resolution naming the exact accepted set. Same-operation retry returns the original receipt. Child cases separately cover no other device, an offline second device, a retired/non-required device, a late candidate before closure, a late candidate after closure, and response loss. |
| **TEST-TRACK-014** | Pause and Resume are distinct command/envelope kinds. Pause accepts only active and Resume accepts only paused; paused remains the item's exclusive current session and blocks Start. Validation failures prove the fixed order—session lifecycle revision, progress revision, progress digest, then source state—and commit no partial mutation. Success increments only the session lifecycle revision, emits exactly one `SessionLifecycleEvent` whose typed ID has the command UUID as its raw value, persists source `.app` and the supplied `occurredAt`, changes no LibraryItem tracking revision, emits no LogEvent, and creates no OutboxEntry when no adapter is eligible. Exact retry replays the immutable receipt; changed payload, cross-command ID reuse, and lifecycle-event ID collision fail closed. |
| **TEST-TRACK-015** | The empty progress basis hashes the exact UTF-8 bytes `com.downtimed.progress-projection/v1\n{"events":[]}` to `b507ed3e2ff8baf0142fb25591bbfbefb92e0215b8d7904d31aa85862dc68ea9`. Session detail shows native Pause Session with system `pause` only for active and Resume Session with system `play` only for paused, shows progress while submitting, exposes neither action for terminal states, and has no backdating control. An injected clock supplies `occurredAt`; repository round-trip preserves it without enforcing timestamp order. Success patches direct detail only from the validated authoritative receipt, refreshes Enjoying, and leaves Logbook unchanged. |
| **TEST-TRACK-016** | Cancel Empty is a command/envelope kind distinct from Pause, Resume, Complete, and Abandon. It accepts only an active-or-paused `.justEnjoying` session whose canonical progress basis is exactly `.emptyV1`; validation proves lifecycle revision, progress revision, progress digest, mutable source state, mode, then emptiness in that order. Success increments only the session lifecycle revision, appends exactly one `TrackingSessionCancelled` lifecycle event with the command UUID as its typed event ID, preserves the LibraryItem and immutable cancelled session, releases the current-session claim, and creates no LogEvent or ineligible outbox entry. Exact retry replays the immutable receipt; changed payload, cross-command ID reuse, overflow, duplicate current sessions, lifecycle-event collision, rollback, response loss, and coordinated store tampering fail closed. Session detail exposes native Cancel Session only while eligible and requires a destructive confirmation that names what is retained; dismissing it writes nothing. |
| **TEST-TRACK-017** | New Quick Logs persist a validated proleptic-Gregorian `LocalDate` plus selecting `TimeZoneID`, with a separate exact `recordedAt`; `Log Now` derives today from one captured clock/timezone observation and `Choose Date…` uses a native date-only picker bounded through today. A future day returns a typed durable failure before item lookup, writes no LogEvent, reserves the command ID, and replays that failure even after the calendar advances; exact success retry returns one immutable receipt and one LogEvent. Travel does not move a stored date-only event to another section. Instant history groups in the query timezone without converting a stored calendar day to an instant. V2-to-V3 migration preserves every existing event, operation, failure, receipt, ID, revision, and timestamp as an `instant` occurrence without timezone guessing or synthetic writes. iPhone sheet and iPad anchored-popover/adaptive-sheet paths expose Cancel and Log, preserve the selected day on recoverable failure, and never use a custom calendar or tint as the sole state cue. |

## Rating tests

| Test | Acceptance contract |
|---|---|
| **TEST-RATING-001** | Set, backdate, correct, and clear create auditable RatingEvents; clearing does not delete prior evidence and retry does not duplicate an event. |
| **TEST-RATING-002** | Null, zero, minimum, maximum, and fractional values remain distinct; raw value/scale survive every configured display-scale change without quantization drift. |
| **TEST-RATING-003** | Import retains source value, source scale, normalized projection, effective date, provenance, and ambiguity; an unsupported scale never becomes a fabricated local score. |
| **TEST-RATING-004** | Concurrent local/iCloud/Trakt rating changes use the documented base and conflict policy; unchanged round trips do not oscillate or push a synthetic edit. |
| **TEST-RATING-005** | Rating target decoding and command validation accept exactly LibraryItem, TrackingSession, and LogEvent. Checkpoint, episode, and every unknown target are rejected before lookup or mutation; rejection preserves all prior ratings. |

## Private note and review tests

| Test | Acceptance contract |
|---|---|
| **TEST-NOTE-001** | Create, revise with a base revision, correct, and remove one private note produce append-only evidence; stale concurrent revision returns a field conflict. |
| **TEST-NOTE-002** | Item, session, TV-episode `Checkpoint`, podcast-episode, and LogEvent targets remain distinct; repeat/new-session actions do not copy a private note unless explicitly requested. |
| **TEST-NOTE-003** | Offline note and attachment edits sync, back up, export according to policy, restore, and tombstone without losing later edits or leaving orphan files. |
| **TEST-NOTE-004** | Notes never appear in Trakt/provider payloads, V1 list packages, widgets, Spotlight, notifications, Siri, CarPlay, diagnostics, or accessibility labels unless that exact surface and field were explicitly allowed. |

## Private people and companion tests

| Test | Acceptance contract |
|---|---|
| **TEST-PEOPLE-001** | Create, rename, and archive a PersonReference without Contacts permission or a product account. Historical contexts retain the stable reference and latest safe local name without becoming provider credits. |
| **TEST-PEOPLE-002** | Recommended By, Watched With, Played With, Read With, Listened With, Borrowed From, and Gift From attach only to allowed item/session/event targets through typed contexts; retry is idempotent and removal affects only the selected context. |
| **TEST-PEOPLE-003** | Provider-derived content credits never automatically merge with a PersonReference, including identical names. Any future explicit association is a separately reviewed decision and does not transfer provider identity or authority. |
| **TEST-PEOPLE-004** | Contacts denial, revoked permission, deleted contact, stale identifier, and device replacement all preserve name-only use and canonical contexts. Contact identifiers remain device-local and are absent from CloudKit, providers, list packages, export, backup, logs, and diagnostics. |

## TV tests

| Test | Acceptance contract |
|---|---|
| **TEST-TV-001** | Series and season progress is derived from episode events under the selected ordering policy. |
| **TEST-TV-002** | Watched-through-here previews affected episodes and handles specials, unaired episodes, alternate order, and prior history according to explicit policy. |
| **TEST-TV-003** | A new season can change caught-up state without rewriting the historical fact that the user completed or caught up earlier. |
| **TEST-TV-004** | An abandoned series can retain completed episodes and later start a new session. |
| **TEST-TV-005** | Episode identity survives provider title, number, air-date, or ordering corrections through identity aliases. |
| **TEST-TV-006** | Spoiler-hidden data is absent from visible labels, accessibility output, widgets, Spotlight, notifications, and logs until reveal. |
| **TEST-TV-007** | Season bulk mark, local repeat occurrence, selected-occurrence unwatch, undo, and retry are idempotent and preserve pre-existing individual episode events. |
| **TEST-TV-008** | Local and Trakt episode rewatches with timestamps map to distinct events without flattening to a single watched flag. |
| **TEST-TV-009** | Air-date eligibility compares `LocalDate` with an `asOfLocalDate` derived from the declared provider/storefront timezone and calendar. DST, travel, device-zone change, and missing-zone fixtures never compare a date directly to an Instant or guess availability. |
| **TEST-TV-010** | Remaining-time projection returns exact known duration plus unknown-episode count and complete/partial/indeterminate state; missing durations never become zero or a falsely complete estimate. |

## Player tests

| Test | Acceptance contract |
|---|---|
| **TEST-PLAYER-001** | Feed redirects, feed-scoped GUIDs, enclosure URL changes, duplicate-looking titles, sanitized private-feed identity, and credential rebind resolve without silently duplicating or merging episodes. Rebind verifies the existing subscription/feed identity before attaching a new device-only Keychain binding; mismatch offers keep-separate/cancel and preserves subscription, queue, position, notes, and history. |
| **TEST-PLAYER-002** | Follow, queue, playback, played/skipped, archive, and download states remain independent. |
| **TEST-PLAYER-003** | Concurrent queue edits converge deterministically and preserve the currently playing episode. |
| **TEST-PLAYER-004** | Playback position sync respects explicit rewind and does not choose maximum position blindly. Duration changes retain a valid bounded position. |
| **TEST-PLAYER-005** | Phone call, Siri, alarm, audio-session interruption, app suspension, termination, and relaunch preserve or intentionally pause state once. |
| **TEST-PLAYER-006** | Headphone or route disconnection pauses according to policy; remote commands and in-app controls remain consistent. |
| **TEST-PLAYER-007** | Background download resumes after termination or network loss, verifies the file, and never marks a missing file downloaded. |
| **TEST-PLAYER-008** | Low storage, system eviction, and automatic deletion remove only the file and preserve queue, notes, position, and history. |
| **TEST-PLAYER-009** | Speed, seek interval, intro/outro skip, Smart Resume, automatic next episode, and sleep timer apply at the correct show/global scope. |
| **TEST-PLAYER-010** | Chapters, show notes, links, available transcripts, and episode notes remain ordered, safe, and accessible offline according to cache policy. |
| **TEST-PLAYER-011** | OPML import/export and backup/restore preserve sanitized feed identity while excluding embedded userinfo, bearer query values, signed capability URLs, and Keychain references. Separate child cases cover reachable public feed, private feed requiring rebind on the same device, restored private feed requiring rebind on a second device, wrong credential/feed mismatch, cancelled rebind, expired credential, and successful exact rebind; only attempt-owned secret material is cleaned and existing listening state is never duplicated or deleted. |
| **TEST-PLAYER-012** | CarPlay and lock-screen commands change the same playback and queue state as in-app commands and obey privacy redaction. |
| **TEST-PLAYER-013** | Natural end, explicit mark-played, seek-to-end, buffer exhaustion, route loss, and stream failure produce the documented distinct completion/log/delete outcomes exactly once. |
| **TEST-PLAYER-014** | The DEC-PLAYER-LOG-001 global default and per-show override produce one predictable LogEvent on qualified completion; skip, archive, remove-download, and policy changes do not retroactively rewrite history. |
| **TEST-PLAYER-015** | Voice Boost and Trim Silence resolve global/per-show scope, survive route changes, and fall back once on unsupported/thermal/decoder failure without changing queue, source position, completion, or Logbook state. |
| **TEST-PLAYER-016** | Trim Silence stores source-media time while mapping presentation time, chapters, transcripts, remote commands, sleep timers, and completion thresholds; toggling it mid-play preserves the exact source position. |

## Planner and reminder tests

| Test | Acceptance contract |
|---|---|
| **TEST-PLAN-001** | All-day local date, floating local date-time, zoned instant, and date range round-trip without day or timezone drift. |
| **TEST-PLAN-002** | Daily, weekly, monthly, and calendar-relative recurrence remains stable across DST gaps, overlaps, leap days, and timezone travel. |
| **TEST-PLAN-003** | Edit-this, edit-this-and-future, and edit-entire-series create stable occurrence overrides without duplicate reminders. |
| **TEST-PLAN-004** | Denied notification permission preserves ReminderIntent; enabling permission later rebuilds the scheduling horizon. |
| **TEST-PLAN-005** | Launch, timezone change, recurrence edit, account change, intent cancellation, delivery dismissal, snooze, and reschedule reconcile system notification identifiers without deleting the canonical reminder intent accidentally. |
| **TEST-PLAN-006** | Provider release-date change updates an unmodified derived release but never silently moves a user-pinned occurrence. |
| **TEST-PLAN-007** | Completing a task in-app or from a reminder, reopening/cancelling/archiving it, or adding a past event to Logbook projects exactly the explicitly chosen lifecycle and occurrence events across retries and sync. |
| **TEST-PLAN-008** | Multiple named/versioned trip budget scenarios compare independently; projected/actual one-time/per-day/per-person expenses store decimal minor units and ISO currency, and unlike currencies are never summed without an explicit dated conversion context. Per-currency status deterministically distinguishes within/near-limit/exceeded/no-limit/indeterminate using the scenario's disclosed basis-points threshold; zero limits, unknown dates/person counts, and omitted invalid expenses never yield a false-safe state. Status is conveyed in text and assistive output, not color alone. Scenario removal requires an explicit expense allocation choice. |
| **TEST-PLAN-009** | Attachment or receipt add/revise/remove, sync, missing-file, low-storage, export, and deletion states preserve the Planner/itinerary/expense owner and explain recoverability. |
| **TEST-PLAN-010** | Location, map, and weather failures retain the plan, minimize private data, and preserve required provider attribution. |

## Logbook and statistics tests

| Test | Acceptance contract |
|---|---|
| **TEST-LOG-001** | Logbook is rebuilt from semantic events and is never the owner of the canonical item or current session. Every event retains a minimum immutable subject identity snapshot and stable subject/tombstone reference, so history remains intelligible when the current item is archived, trashed, unavailable, or purged under policy. |
| **TEST-LOG-002** | Backdating changes occurred time while retaining record time, provenance, and conflict behavior. |
| **TEST-LOG-003** | Multiple events at the same instant remain distinct by event identity; retry of one operation remains a single event. |
| **TEST-LOG-004** | Removing or correcting one log event leaves other repeats, placements, notes, provider links, and retained subject identity intact. Trashing the subject does not remove the occurrence; restoring a higher subject generation relinks by stable identity/alias without rewriting the event snapshot, and an ambiguous replacement remains explicitly unlinked. |
| **TEST-LOG-005** | Episode, podcast, checkpoint, and Planner event grouping is stable across metadata refresh, subject trash/restore, and identity-alias repair. Child cases cover subject present, archived, soft-trashed, permanently unavailable with retained minimum snapshot, exact higher-generation restore, ambiguous replacement, and account erase; only the last removes in-scope private history under its separately verified erase contract. |
| **TEST-LOG-006** | Monthly graphs, counts, streaks, and habits match a reference event set across timezone and calendar boundaries. |
| **TEST-LOG-007** | Large-history pagination produces no missing or duplicated row while concurrent events arrive. |

## Repository transaction tests

| Test | Acceptance contract |
|---|---|
| **TEST-REPO-001** | Every command atomically commits its semantic event, current projection, and required outbox operation. |
| **TEST-REPO-002** | Repeating the same account-scoped idempotency key with the same canonical command digest canonicalizes any fresh caller operation ID to the reserved operation ID and returns the prior logical result without duplicate event/side effect; reuse for a different digest is rejected. |
| **TEST-REPO-003** | A stale base revision creates the defined merge or conflict result rather than silent last-writer overwrite. |
| **TEST-REPO-004** | Projection rebuild from retained events reproduces the stored projection and reports divergence. |
| **TEST-REPO-005** | Account namespaces prevent reads, writes, indexes, exports, and background jobs from crossing accounts. |
| **TEST-REPO-006** | Tombstone dominates stale update until an explicit restore or merge policy says otherwise. |
| **TEST-REPO-007** | Filesystem and database transaction compensation leaves no orphan user-owned asset after failure. |
| **TEST-REPO-008** | Cancellation before commit writes nothing; cancellation after local commit reports local success and pending propagation truthfully. |
| **TEST-REPO-009** | Concurrent App Intent, widget, main-app, and iPad-window commands use the same revisions and invariant checks. |
| **TEST-REPO-010** | Persistent history is pruned only after every required projection and sync consumer has acknowledged it. |
| **TEST-REPO-011** | One command emitting several semantic events creates one event-specific outbox entry per supported destination; retry preserves their shared causal operation and order without dropping or duplicating a child. |
| **TEST-REPO-012** | Concurrent StoreOperationReservation workers cannot both checkpoint or publish. Lease expiry permits takeover with a higher fenced token; the stale worker cannot switch/rebind, mark a terminal state, or delete artifacts, and a matching retry replays exactly the committed, rolledBack, or failed receipt. |
| **TEST-REPO-013** | Outbox planning is eligibility-driven. A local semantic event with zero eligible adapters commits its event, projection, and receipt with zero OutboxEntry rows; adding one or more eligible destinations creates exactly one correctly bound intent per destination and never a placeholder for an ineligible adapter. |

## Migration tests

| Test | Acceptance contract |
|---|---|
| **TEST-MIGRATION-001** | A clean install creates the current store and all required indexes with no seed or network dependency. |
| **TEST-MIGRATION-002** | Every released schema fixture migrates forward to the current version with reconciled entity/event counts and checksums. |
| **TEST-MIGRATION-003** | Process termination at every migration phase resumes or restores the pre-migration store without partial visibility. |
| **TEST-MIGRATION-004** | Migration is repeat-safe and does not duplicate events, aliases, fields, assets, or outbox entries. |
| **TEST-MIGRATION-005** | CloudKit production-schema evolution remains additive and a new client can read older records with absent fields. |
| **TEST-MIGRATION-006** | An older supported client encountering additive newer fields preserves unknown data on unrelated writes. |
| **TEST-MIGRATION-007** | Legacy household-era data requires an explicit current-person mapping and never averages or imports another participant's private state silently. |
| **TEST-MIGRATION-008** | Migration failure offers a verified export/recovery path and records a redacted diagnostic without destroying the source store. |
| **TEST-MIGRATION-009** | Every immutable `TrackerSchemaV1` fixture migrates through `TrackerSchemaV2` to `TrackerSchemaV3` with identical item/session/LogEvent/operation IDs, revisions, payloads, outcomes, and receipts. V1-to-V2 gives each session progress revision zero and the locked empty-v1 digest and gives each valid successful legacy Start/session pair exactly one deterministic typed Start lifecycle event using the legacy command/session UUID. V2-to-V3 represents every existing LogEvent and reserved Quick Log payload as the same legacy instant without timezone inference. Migration and repeat-open synthesize no Pause, Resume, progress, date-only occurrence, LogEvent, or OutboxEntry. Corrupt pairs, invalid occurrence discriminators, and interruption fail into verified recovery rather than an empty V2 or V3 store. |

## Import tests

| Test | Acceptance contract |
|---|---|
| **TEST-IMPORT-001** | `TVT-GOLD-001` through `TVT-GOLD-012` preserve source-safe bytes/hash, schema/parser/adapter version, scoped external IDs, zoned/date-only/unknown-zone timestamps, distinct rewatches, raw rating values/scales, custom lists, known/unknown source statuses, duplicate/change evidence, and exact counts. Unknown values remain reviewable; retry emits no duplicate semantic event. |
| **TEST-IMPORT-002** | Importing the same source bytes under another filename is a no-op unless the user explicitly starts a new interpretation. |
| **TEST-IMPORT-003** | Termination or cancellation during selected-input preservation, parse, normalize, bounded provider enrichment, match, review, credential repair, prepared-page construction, publication, and compensating rollback resumes or terminates from the exact durable parser/row/provider/rollback cursor and provenance ledger without duplicate requests, candidates, writes, or cleanup. Classification reloads and ranks the complete persisted candidate set after every resume, including a crash after the final provider page commits but before classification. A provider response arriving after cancellation is quarantined and cannot revive the session. |
| **TEST-IMPORT-004** | Every completed session reconciles input rows to created, updated, skipped, unresolved, and failed totals. |
| **TEST-IMPORT-005** | Ambiguous movie, TV, book edition, game platform, podcast episode, and music release matches require review below the approved threshold. |
| **TEST-IMPORT-006** | Malformed encoding, delimiter, archive entry, date, rating, and identifier errors remain row-scoped where safe and explain recovery. |
| **TEST-IMPORT-007** | Compensating rollback is a fenced, resumable operation over the exact `ImportMutation` ledger: it reverses only still-attributable unchanged writes in dependency order, retains later user edits and shared owners as explicit conflicts, reconciles reversed/retained/conflicted/failed totals, and returns one terminal receipt. Separate child cases stop before the first compensation, after each child, after external asset deletion, after receipt persistence, and after response loss; retry never reverts a later edit or compensates twice. |
| **TEST-IMPORT-008** | Merge decisions, keep-separate decisions, and ignored rows are stable across resume and re-import. |
| **TEST-IMPORT-009** | Large 2,000-row import stays responsive, paginates review, and survives backgrounding and memory pressure. |
| **TEST-IMPORT-010** | Goodreads, generic CSV, OPML, pasted text, and other enabled adapters conform to the same staging and provenance contract. |
| **TEST-IMPORT-011** | Formula-leading text, control characters, oversized cells, path traversal, and archive expansion attacks cannot execute or escape the staging area. |
| **TEST-IMPORT-012** | Paged write-set preparation is resumable and invisible; publication with a stale target revision applies nothing, returns affected rows to review, and retry of the same prepared digest publishes exactly once. A cancellation request is tested from every durable state. Before publication it fences workers/provider responses, removes only attempt-owned prepared pages, temporary files, and credentials, applies no canonical mutation, and either retains or deletes the immutable source artifact according to the disclosed choice. During the atomic publication boundary it either aborts before commit or adopts the committed receipt after response loss; it never exposes a partial graph. After any committed publication it reports the committed scope and requires the separately confirmed audited compensating rollback; stopping an in-progress rollback pauses the same reservation and never claims the import was undone. |
| **TEST-IMPORT-013** | A session in `needsCredentialRepair` accepts a newly partitioned device binding only when artifact, adapter/schema, account, store binding/generation, session, and affected-row digests match. Repair resumes the same session; mismatch/cancel at token acquisition, Keychain write, claim, row resume, or response-loss cleans only new attempt secrets and preserves all noncredential rows, decisions, evidence, counts, and the original paused state. |

## Independent list-package tests

| Test | Acceptance contract |
|---|---|
| **TEST-LIST-PACKAGE-001** | Export writes a versioned, checksummed, count-reconciled package containing list name/description/kind, stable item order, provider identifiers, and safe manual metadata. A repeated operation adopts the same verified artifact rather than creating divergent output. |
| **TEST-LIST-PACKAGE-002** | V1 packages exclude private notes, ratings, history, progress, PersonContexts, ContactLinks, attachments, credentials, device state, and synchronization receipts. Manifest omissions and counts are explicit and binary inspection finds none of those fields or bytes. |
| **TEST-LIST-PACKAGE-003** | Import reuses exact provider matches, creates recognized missing items, preserves manual items, and presents every probable duplicate for explicit use-existing/import-separately/match/merge/ignore review. Cancel or validation failure publishes no partial list or item graph. |
| **TEST-LIST-PACKAGE-004** | Sender and recipient copies have independent list and placement identities with no update channel. Renaming, reordering, deleting, or adding entries on either side cannot affect the other copy, even after both devices use private iCloud. |
| **TEST-LIST-PACKAGE-005** | Unsupported future versions, malformed manifests, traversal, archive expansion, duplicate identities, count/checksum mismatch, oversized fields/assets, and interruption are rejected or resumed through bounded staging without partial canonical writes. Main-app outbound sharing and Files/Open In/import work without an inbound Share Extension or App Group. |

## CloudKit and offline-sync tests

| Test | Acceptance contract |
|---|---|
| **TEST-CLOUD-001** | The selected DEC-SYNC-001 local-store plus explicit `CKSyncEngine` topology runs the complete schema and failure suite, recording correctness, observability, repairability, performance, and complexity. Managed sync is not a fallback test candidate. |
| **TEST-CLOUD-002** | Two offline devices create the same external identity and converge to one canonical record with both nonconflicting edits retained. |
| **TEST-CLOUD-003** | Different-field edits merge; same-field edits follow the documented deterministic or user-conflict policy. |
| **TEST-CLOUD-004** | Delete-versus-edit remains recoverable, preserves the tombstone, and never silently resurrects or discards user work. |
| **TEST-CLOUD-005** | Initial hydration distinguishes unknown, partial, ready, degraded, and confirmed-empty states. |
| **TEST-CLOUD-006** | Temporary iCloud unavailability/sign-out keeps the existing bound local store usable with cloud delivery paused; same-account return resumes it, while a different-account scope quarantines prior data and offers sign back in, export, reviewed seed/import, or a new empty store—never automatic cross-account merge. |
| **TEST-CLOUD-007** | Partial record and relationship delivery leaves a repairable state and never causes cascade deletion. |
| **TEST-CLOUD-008** | Batch boundaries, partial failures, retry-after, quota, authentication, and network errors preserve durable outbox operations. `CKSyncEngine` owns documented transient retry; quota/conflict/permanent failures remain inspectable. No active opaque state serialization is persisted ahead of an unapplied fetched event. |
| **TEST-CLOUD-009** | A device clock skew of plus or minus 24 hours does not become the sole conflict or event-order rule. |
| **TEST-CLOUD-010** | A device offline beyond the trash window cannot resurrect a purged item when it reconnects. |
| **TEST-CLOUD-011** | Local-only data joining an iCloud account follows an explicit keep-local, reviewed seed/import, or start-empty decision and is never silently uploaded or merged into the wrong account. |
| **TEST-CLOUD-012** | Sync status reports local commit, cloud queue, retry, conflict, and completion accurately across app termination. |
| **TEST-CLOUD-013** | Conflict resolution rejects a stale choice, preserves immutable base/local/remote evidence, emits a new audited resolution, and supports only valid keep-separate or restore-generation choices. |
| **TEST-CLOUD-014** | Every CloudKit outbox operation, fetched-event chain, opaque `CKSyncEngine` state serialization, ACK, and local job is bound to account namespace, store binding ID/generation, cloud write generation, and record-codec version. Store replacement or account erase mid-flight quarantines old work; an offline device writing a retired zone cannot make erased payload current. Non-CloudKit provider cursors remain separate. |
| **TEST-CLOUD-015** | Inbound fetched-record events stage under a bounded binding-scoped owner. Unknown record/event kinds, undeclared or illegal EventScope values, incomplete relationships, and generation changes fail closed, leave the prior opaque engine serialization as the active restart checkpoint, and cannot project `canonicalLocal` or `deviceOperational` cloud data. A repaired retry commits normalized facts and projections/conflicts idempotently; only a later matching state-update event may persist the newer opaque restart state. |
| **TEST-CLOUD-016** | Restore activates a deterministic new store binding/generation and a fresh allowed cloud write generation only after target verification. Pulls, outbox entries, ACKs, and jobs from the source/archive/prior generation cannot read, checkpoint, or publish into the restored store. |
| **TEST-CLOUD-017** | The privacy-minimal account-scoped device registry contains only random registration ID/generation, pending/active/retired state, immutable-per-generation nonsecret verifier, server fences/times, and authenticated operation/ACK receipts. It survives store/cloud-content generation replacement without duplicate active registration. The spike proves the real zone ordering. Activation, rotation, and retirement are logical-operation-keyed, write immutable receipts, CAS exact registry plus account epoch, and adopt a lost response before current-state validation. Crash after server acceptance at every local boundary converges. Rotation first fences/drains exact old-origin work, never rebinds it, is blocked by erase admission, and on a preaccept CAS conflict replans or transfers its owned fence to inspectable erase reconciliation. Retirement conflict similarly adopts/replans and remains allowed as an exact target disposition. A reviewed fresh tuple after legitimate retirement requires an open epoch, old-retirement proof, and explicit old-work disposition; it never reuses old authority. Device names, content, profile, address, private keys, and reusable credentials never enter the control plane or backups. |
| **TEST-CLOUD-018** | Terminal/purge/erase targets persist exact account-control namespace, proven zone, account/store/cloud/deletion scope, active ID/generation/verifier set, policy version, and publication fence. Same bytes/fence in another scope cannot load or sign the snapshot. ACK and later retirement may coexist: ACK wins only when its accepted fence precedes effective retirement; otherwise exact retirement disposition wins, while equal/noncomparable evidence fails closed. Terminal candidates all upload and an unsuperseded epoch plus exact snapshot are required even after explicit conflict choice. Purge restore must win online CAS before an operation-keyed compaction lock. Erase source capture is exact. Rotation/retirement racing publication is either serialized into the snapshot or forces reviewed control-origin reconciliation; no current generation substitutes. |
| **TEST-CLOUD-019** | A cloud-bound device with no network or active registration still commits a valid local command/outbox against one stable account-scoped `pendingLocal` tuple without Keychain/network work in the domain transaction. Online activation reserves/adopts key and server operation receipts. If server activation succeeds, its response is lost, then an erase/terminal/purge barrier closes admission, retry first adopts the exact activation and can ACK/retire it; a genuinely new activation is rejected. CAS conflict under still-open state uses a new fenced attempt; barrier state creates inspectable control bootstrap, never an ownerless pending fence. Retired-origin commands remain local with explicit registration-recovery intent until reviewed re-registration; nothing is silently rebound. |
| **TEST-CLOUD-020** | A fetched-record event persists every collision-resistant exact namespace/zone/target-scope/policy/fence/registration `ControlAckIntent` and deterministic task in the same transaction as the relationship-complete merge. A later `CKSyncEngine` state-update serialization becomes active only after that transaction, so crash/refetch adopts the same deterministic intent. The event intersects the immutable snapshot with all locally owned registration history: exact required active generation gets ACK work; a snapshotted old generation may instead get its exact retirement disposition; pending/absent/prepublication-retired registration gets authenticated not-required evidence. Current G2 never ACKs snapshotted G1. Device proof signs the complete scoped envelope, while server acceptance fence/revision is separate; cross-account/zone replay fails. Erase freeze persists independent ACK and completion-poll tasks, so neither waits sequentially on the other. |
| **TEST-CLOUD-021** | A child whose required unchanged parent is absent from the fetched event blocks active engine-state advancement and opens bounded relationship repair under the exact account/store/cloud binding. Any server repair operation must pass the isolated development-container topology proof before schema freeze; this contract assumes no unverified direct-fetch API. Found verified parents rejoin the same fetched-event chain; interruption resumes the repair cursor. Authoritative absence/corruption leaves the prior active engine serialization fixed until a signed reviewed command CASes the exact binding, event-chain digest, quarantine revision, prior/deferred state digests, and deterministic minimal invalid dependent set. Retry has a fenced consumer whose stable task ID owns the chain while worker lease F1 may expire and F2 takes over; stale F1 cannot checkpoint, but F2 resumes without owner mismatch. Closure commits the relationship-complete merge first; only a later matching or already deferred state-update serialization may become active. Reviewed evidence becomes durable `DATA-RELATIONSHIP-QUARANTINE-001` before transient staging cleans up and survives backup/restore. Shared-parent siblings/descendants are preserved, stale fields write nothing, and crash/refetch remains idempotent. |
| **TEST-CLOUD-022** | Compact canonical tombstones, portable export, backup, and restore retain only identity, deletion generation/state, trusted deletion time, and retention horizon. Per-device registration IDs/generations, ACK/retirement vectors, public/private proofs, ControlAckIntents, and control-policy receipts remain excluded; restore never recreates them. |
| **TEST-CLOUD-023** | Every ordinary or transition-bearing content/control write uses one domain-separated envelope plus deterministic same-zone `ControlTransitionReceiptRecord`; receipt collision by different immutable digest fails closed and retention supports response-loss adoption. Delivery queries/adopts the receipt before current binding, payload materialization, key, registry, or epoch validation. If absent, unknown epochs hydrate and content/barrier mutation CASes every epoch plus exact origin active/not-retired registry revision at acceptance. Query→retirement races reject; accepted-before-retirement retry reconciles. Terminal publication, purge barrier/restore/compaction, erase barrier/completion, and ordinary saves all use the primitive. A restored store scopes its receipt key by new store/cloud generation. Crash and policy/account changes cannot replay, self-conflict, or strand accepted work. |
| **TEST-CLOUD-024** | In two-device erase, B atomically freezes and persists independent ACK/poll work. Pending-never-active B records not-required instead of an impossible ACK. If B first reconnects after `eraseVerified`, a device-global read-only bootstrap—without active content registration—validates completion plus its never-active or retirement disposition, quarantines the entire old binding, preserves local canonical data, deletes old proof state, and becomes writable local-only. The same works for active B retired while offline. Device-only erase requires operation-keyed retirement receipt adoption before verification: if activation succeeded but its response was lost while local state remained `pendingLocal`, cleanup first adopts that exact activation; if authenticated history already includes its later effective retirement, cleanup attaches that existing disposition without claiming a new retirement, otherwise it retires the adopted active/key-lost tuple. It never misclassifies accepted activation as never-active or loops because the current disposition is already retired. Recovery points are revalidated under a survival hold immediately before each first irreversible scope action. |
| **TEST-CLOUD-025** | Initial barrier publication atomically creates a server coordinator owner/lease/fencing token plus nonsecret verifier for a reservation-held nonexportable lease key. Renewal response loss adopts its deterministic receipt; every inventory query, signed batch/checkpoint, completion, cancel, and renewal rejects stale/forged tokens. Before barrier acceptance, A's loss has no server/remote-freeze effect: only A may resume its local reservation, or another device starts a fresh reviewed erase. After barrier acceptance, A loss during ACK, after batches, or after empty inventory permits exactly one server-time-expired/handoff takeover on the same generation. B adopts prior receipts/remaining inventory, dispositions its own required generation by freeze+ACK, and uses recovery authority for true orphan or locally keyless generations or blocks. If B's takeover CAS is accepted but its matching nonexportable lease key is then unavailable, the accepted token cannot be used or silently rekeyed: B waits for authenticated expiry/handoff, surfaces a fresh signed preview, and a new operation may take over at a higher token. If a selected recovery destination disappears after partial deletion, the owner pauses before the next batch and completes signed recovery/inventory reconfirmation against the complete original pre-erase snapshot; explicit-no-recovery mode never waits for a nonexistent hold. Cancel-to-local-only is allowed only before any accepted deletion; afterward only finish is allowed. Completion/cancel response-loss adoption queries the deterministic terminal receipt before current lease-key state; even after legitimate terminal key deletion, retry reconciles the same local binding, hold, registration-key, coordinator-key, terminal-state, and projection outcome rather than starting lost-key takeover recovery. |
| **TEST-CLOUD-026** | Activation is receipt-first for every verifier-bearing pending tuple. Fault injection removes the exact key (a) before any accepted attempt, (b) after server acceptance but before response, and (c) after local receipt attachment. Case (a) proves complete receipt absence, abandons the verifier-plan revision, and creates a different verifier; cases (b)/(c) adopt the exact activation, persist `activeRegistrationKeyLost`, block signing, and never generate a same-generation replacement. Admission closure, response loss, local-ledger loss, and a frozen/removed content binding still permit device-global receipt adoption for the exact tuple. |
| **TEST-CLOUD-027** | Rotation queries its logical receipt before DeviceState or new-key access. A preaccept missing planned key abandons only the unaccepted verifier plan; accepted response loss adopts the old-to-new generation receipt even after local advancement. The server CAS verifies domain-separated old/recovery authority and possession of the exact new key. Missing accepted new key produces signing-blocked active lineage and reviewed retirement/re-registration only. An already-effective exact retirement encountered before a new retirement call is adopted with target-specific disposition without claiming the new operation's receipt. |
| **TEST-CLOUD-028** | `NeverCloudBoundRegistrationGenesisProof` is produced only by the operation-keyed atomic first/new-local-only-store transaction, replay adopts its exact creation receipt, and cloud binding/registration/restore/seed/generation replacement atomically consumes it. Restore persists a permanent source-proof disposition/consumption receipt before any target registration reservation, requires it at binding switch and same-account cloud-generation activation, and never reactivates it after rollback; a local-only or reviewed-seed target neither inherits nor mints a proof from source absence. Current tuple absence, a consumed/corrupt proof, prior activation/retirement lineage, or orphan key plan can never recreate it or skip authenticated server-history query. Device reset creates a successor proof only when complete protected/server history proves no registration/cloud lineage ever existed. |
| **TEST-CLOUD-029** | Outbox delivery loads the exact active cloud binding and pending-or-active origin before requiring a key. Pending activation outcomes are typed: replan reschedules the same entry, closed admission bootstraps control, retirement/key loss becomes inspectable blocked recovery, and accepted active state proceeds only with an exact matching key. After `activeRegistrationKeyLost`, a new normal local domain command still commits and creates a signing-blocked `DeferredRegistrationRecoveryIntent` bound to the exact tuple/effect; it does not roll back or silently rebind. ACK delivery queries accepted ACK and exact retirement disposition before local key state; an active missing key persists key-loss state and blocks rather than retrying forever. No outbox/ACK is rebound or signed by a replacement generation. |
| **TEST-CLOUD-030** | Initial barrier and takeover specs persist verifier-bearing key plans before submission and query deterministic receipts before generating/replacing keys. Preaccept missing coordinator key replans a new attempt/verifier and publishes nothing; accepted missing key starts durable terminal polling and fresh takeover after authenticated expiry/handoff. Every fresh or response-lost accepted takeover persists the same no-change `PostTakeoverCASValidationReceipt` before manifest/task installation. Fault injection proves (1) crash after CAS acceptance but before validation reruns persists the gate before manifest/task installation; (2) after no-change validation persists and batches advance, an idempotent command retry adopts that basis and does not spuriously reconfirm against the older preview; and (3) after a signed second-stage reconfirmation CAS, crash at every former CAS→manifest→enqueue boundary adopts its immutable reconfirmation receipt and atomically installed manifest/durable runnable task before preview freshness, with that receipt becoming the new validation basis. The under-new-lease reread is choice-specific: newly found accepted deletion makes cancel permanently finish-only with partial-deletion recovery confirmation; changed retained inventory with zero batches requires only a fresh cancel disclosure; finish changes preserve receipts and require signed inventory/recovery reconfirmation. Every path is response-loss adoptable. |
| **TEST-CLOUD-031** | Both initiating-device barrier observation and remote erase bootstrap classify the union of complete authenticated owned server history and protected local pending/prepublication-retired tuples against the immutable AckSnapshot, even with no DeviceState row. Required generations get accepted ACK or target-specific postpublication retirement while every independent nonrequired never-active or prepublication-retired tuple gets its exact not-required proof in the same durable disposition set. Keyless required generations persist blocked recovery without preventing the other tuples' dispositions; remote bootstrap additionally installs remote freeze, old-work quarantine, recovery task, and independent terminal poll before returning blocked. Terminal reconciliation quantifies over the complete server-derived set and deletes all current and abandoned verifier-plan handles only after exact disposition proof. |
| **TEST-CLOUD-032** | First-run disclosure presents enabled as the default selection and an explicit device-only opt-out without blocking the usable local store; no account query for replication, binding, hydration, pull, receipt lookup, or send occurs before acknowledgement and no opt-out. Unavailable, restricted, signed-out, or offline iCloud preserves local work and truthful status. Same-device child cases start from an active binding with pending, delivering, and response-unknown work; opt-out acquires the delivery fence, races a local commit without allowing a post-fence cloud enqueue, survives relaunch, pauses existing work without deleting local/cloud data or evidence, creates no new cloud outbox work, performs no network receipt adoption while opted out, and reports paused/unknown/local-only state truthfully. Local commands continue. Another device retains its own preference and active sync behavior. Explicit re-enable requires a reviewed reconciliation plan and atomically installs a durable reconciliation-required barrier. Every command, including local-only preference states, holds the shared transition fence through commit; enabled commands during the barrier create nonrunnable barrier-paused intents, and finalization rejects any private-cloud item that bypasses the command context. A restricted worker adopts response-unknown receipts first, revalidates the exact account/store/cloud binding, and reconciles every candidate through a durable event high-water into exactly one terminal verified, terminal reviewed-excluded, unresolved, or deterministic exact-binding outbox-promotion disposition. Promoted/previously paused entries become runnable only in the same exclusive-fence transaction that records completion and clears the barrier; a later candidate, unknown, conflict, or missing review keeps it blocked. Conflict/missing-review recovery uses a signed preview and account/store-scoped operation-keyed exclusive-fence CAS of immutable resolution receipts plus the next plan revision. Response loss adopts the same operation-ledger receipt before current-state validation only after the immutable account/store tuple matches; cross-account/store replay and same key/different digest conflict, cancel changes nothing, and stale evidence or atomic failure releases the fence so later commands/opt-out remain usable. Only the revised plan retries. Ordinary pull/send cannot resume earlier. Unchanged enabled/opted-out selection is a stable no-op, while retryable reconciliation retry is a separate idempotent command. Disabling sync and deleting private-cloud data use distinct previews, commands, and receipts. |

## Trakt tests

| Test | Acceptance contract |
|---|---|
| **TEST-TRAKT-001** | OAuth success, cancellation, denied scope, callback mismatch, token expiry, refresh, and disconnect preserve local data and explicit connection state. |
| **TEST-TRAKT-002** | Initial pull stages a merge preview with remote totals and no push before user confirmation. |
| **TEST-TRAKT-003** | Last remote shadow distinguishes local-only, remote-only, and concurrent field changes. |
| **TEST-TRAKT-004** | Provider acceptance followed by local crash retries as one logical watched, rating, or list operation. |
| **TEST-TRAKT-005** | Watched history preserves multiple plays and provider timestamps instead of flattening to one completion flag. |
| **TEST-TRAKT-006** | Rating conversion round-trips without oscillation; an unchanged normalized value is not pushed as a local edit. |
| **TEST-TRAKT-007** | Remote deletion or history removal never hard-deletes local history without explicit propagation consent. |
| **TEST-TRAKT-008** | Rate limit, server error, malformed response, and unavailable service use bounded retry and leave local work inspectable. |
| **TEST-TRAKT-009** | Two devices connected to the same canonical Trakt account do not duplicate history or race token refresh into data loss. Provider credentials remain per-device: a second device starts `relink required`, verifies the exact provider account before claiming its binding, and does not copy another device's token. Exactly one eligible elected sync device holds the fenced provider lease for pull/push/cursor work; all devices may commit local events through private iCloud. Child cases cover first election, second-device relink, election handoff, elected-device offline/expiry, old-device late response after handoff, simultaneous election, relink to the wrong Trakt account, disconnect during handoff, and no eligible linked device. The stale/non-elected device cannot push, refresh, ACK, or advance the cursor. |
| **TEST-TRAKT-010** | Cursor advancement occurs only after normalized remote data and resulting local writes are durable. |
| **TEST-TRAKT-011** | OAuth/pull starts only after command preflight; crash after canonical connection proposal reconciles only the exact attempt-owned device credential/staging. Pull/merge/push/ACK recheck account, store binding/generation, connected state, credential cancellation generation, elected-device ID, provider-lease generation, and fenced token; store switch, election handoff, relink cancellation, or disconnect mid-flight causes no stale push/ACK/cursor advance. Accepted provider response loss is adopted by semantic operation key by the current elected device without repeating the mutation. |
| **TEST-TRAKT-012** | Initial-pull normalization, signed preview lookup, claim, cancellation, and launch reconciliation use one attempt-owned `ProviderStaging` ID/digest/lifetime; no second Trakt staging namespace can return or clean a different object. |

## Backup, export, restore, and deletion tests

| Test | Acceptance contract |
|---|---|
| **TEST-BACKUP-001** | A full backup round-trips items, identity aliases, placements, custom fields, tracking configurations, policy-allowed canonical event scopes, Planner data, tombstones, and user-owned assets; destination device work is rebuilt rather than replayed. |
| **TEST-BACKUP-002** | Backup/export excludes every device-operational event/entity, OAuth/private-feed token, raw Keychain reference, security-scoped bookmark/capability, secret-bearing original import artifact, signed locator, provider cache, transient log, timer, download job/audio, notification/system receipt, and local store-operation ledger. Portable `RecoveryPoint` metadata may retain a redacted digest/source/destination description, but restore marks its file capability unavailable until the person reselects and the app re-verifies exact bytes/sidecar on that device; it never treats a copied bookmark or path as authority. |
| **TEST-BACKUP-003** | A backup created with pending iCloud or Trakt work records its consistency state and safe canonical `PendingSyncReceipt` projections without credential payloads; it never serializes the live OutboxEntry, device-level StoreOperationReservation, lease, timer, or attempt counter. One consistent projection jointly tests Outbox state, optional destination-specific SyncOperation phase, exact authenticated acceptance receipt, and exact verified shadow/base evidence. Closed mapping covers a never-attempted pending entry with no SyncOperation, pending/leased/delivering/retryable with a matching phase and no acceptance, accepted-verification-pending with a matching receipt but no verified shadow, verified with matching current shadow, blocked-conflict, and omitted cancelled/superseded states; phase-only acceptance, terminal state with contradictory accepted/verified evidence, cross-generation/digest mismatch, and other contradictory evidence fail backup. Restored unverified intent is always remote-unknown: exact match sends nothing, proven absence creates a newly authorized target-bound entry, differing value conflicts, unavailable/indeterminate remains nonrunnable, and unsupported verification blocks for reconnect/review. |
| **TEST-BACKUP-004** | Per-entry checksums, manifest version, compatibility range, counts, and asset sizes are verified before restore writes. |
| **TEST-BACKUP-005** | Corrupt checksum, path traversal, archive bomb, oversized asset, duplicate manifest, and unsupported future schema are rejected without partial writes. |
| **TEST-BACKUP-006** | Restore dry-run reports identity, source-account hash, schema, event-scope, and content conflicts. Cancel writes no canonical data. Commit keeps verified staging immutable, forks a reservation-owned target, appends one deterministic event/receipt, and atomically switches the binding; termination after target append but before switch resumes without changing staging or appending twice. |
| **TEST-BACKUP-007** | CSV and human-readable JSON exports preserve Unicode, dates, units, scales, provenance, and neutralize spreadsheet formula prefixes. |
| **TEST-BACKUP-008** | Temporary export and backup files use data protection, are operation-owned, publish by verified atomic move plus safe sidecar, survive crash-after-publication adoption, and are removed after failure/handoff/expiration without deleting a different final file. Separate lifecycle child cases prove `creating`, `verifying`, verified-ready, retryable failure, terminal failure, cancelled, and adopted-after-response-loss behavior; relaunch reconciles an abandoned Creating state from its reservation/sidecar within a bounded interval and never presents it as a usable recovery point. Protected-data-unavailable pauses before opening bytes and resumes after unlock without creating an empty/corrupt artifact. |
| **TEST-BACKUP-009** | Remove-from-list, clear-Pile, clear-progress, remove-log, unfollow, remove-download, disconnect, trash, purge, device erase, and iCloud erase have distinct effects. |
| **TEST-BACKUP-010** | Trash, undo, purge, provider propagation choice, and reconnect of a long-offline device preserve the deletion contract and recovery evidence. |
| **TEST-BACKUP-011** | The DEC-BACKUP-001 format declares its protection mode and recovery limits; wrong/missing keys, tampering, interrupted encryption, temporary plaintext cleanup, and cross-version restore fail without partial writes or false security claims. |
| **TEST-BACKUP-012** | The DEC-BACKUP-SCHEDULE-001 destination, cadence, retention, low-storage, missed-background-run, and cleanup policy never claims a schedule is guaranteed or deletes the last verified recovery point silently. Retention cleanup signs a deterministic bounded candidate set, excludes the current/latest point plus every survival hold, restore/erase dependency, live reservation, unresolved preview, and explicit pin, and preserves the minimum verified count. Stale protection/selection writes nothing. An empty set persists one terminal no-op receipt. Fault injection before prepare, after prepare followed by lease expiry/higher-token takeover, after the file unlink, after the sidecar unlink, after fsync, after absence verification, after child-receipt persistence, and after checkpoint reloads the same immutable prepared intent. A higher-token owner first persists one adoption receipt; the stale token cannot delete or checkpoint. Recovery accepts only exact present bytes or verified absence, deletes only any remaining exact path, and produces one child receipt; replacement/moved/unowned/indeterminate paths fail closed, cancellation before the first child is a no-op, and stopping after a child resumes the same reservation rather than claiming rollback. |
| **TEST-BACKUP-013** | Manual and scheduled export/backup reservations bind account namespace, store binding ID/generation, command digest, destination, exact counts, publication digest, and device-local destination-capability generation. Retry returns/adopts the same verified file; a stale store job quarantines without reading or publishing active-store data. Capability-valid, stale bookmark, revoked access, file moved/replaced, restored-on-second-device, successful user rebind, cancelled rebind, and protected-data-unavailable are separate child cases. Rebind must match the recorded digest/sidecar or create a newly verified recovery point; it never silently retargets an old receipt. |
| **TEST-BACKUP-014** | A same-account backup can merge/replace under reviewed conflicts. A mismatched source-account hash cannot use ordinary merge/replace; the resolved DEC-RESTORE-ACCOUNT-001 policy either rejects it or permits only a separately confirmed seed/import that strips old cloud bindings/outbox work. |
| **TEST-BACKUP-015** | Erase preview revalidates and partitions recovery points by whether they survive the requested scope. The resolved recovery/quarantine/barrier decisions gate commit; a private-cloud-only success retires the old generation and leaves an unbound local-only store, while device completion remains cleanup-pending until all local/Keychain/system counts verify. |
| **TEST-BACKUP-016** | Restore enforces total-byte/header/archive limits during the reservation-owned copy, before full untrusted materialization. Oversize, malformed header, wrong key, cancellation, low storage, and termination at every pre-extraction boundary clean unclaimed sandbox bytes and record a retryable/terminal reservation outcome without touching canonical data. |
| **TEST-BACKUP-017** | A post-switch canonical-open failure atomically rebinds the prior store and transitions the reservation to terminal `rolledBack`; the caller and every retry receive the rollback receipt, never the earlier success receipt, and the failed target follows explicit retention/cleanup policy. |
| **TEST-BACKUP-018** | A restore target has a deterministic new store binding ID and monotonically new store generation, imports no source opaque engine serialization/lease/generation, remains inactive before switch, and only starts target-bound jobs/fresh cloud generation after canonical verification. |
| **TEST-BACKUP-019** | Permanent purge publishes `purgeRequestedBarrier` while retaining payload, waits for exact ACK/retirement, retention, and the current CAS-versioned recovery requirement, then wins operation-keyed compaction lock before idempotent payload delete/compact barrier. If required backup A disappears before lock, finalizer pauses; a signed preview selects verified backup B and CASes the current requirement revision. Retry loads B—not immutable original A—acquires its survival hold, compacts, verifies, and releases the hold. Crashes never delete early or infer ACK. |
| **TEST-BACKUP-020** | A consistent backup includes safe canonical pending iCloud/Trakt intent and receipts with target/event/dependency/account/store/cloud generations, but excludes leases, attempt counters, credentials, device registrations/control epochs, timers, raw payloads, and StoreOperationReservation. Same-account restore atomically quarantines every source-generation outbox before target work is runnable, adopts/allocates a target account-scoped tuple only when exact state is pendingLocal/active, cleans an unadopted reservation on rollback, starts every epoch unknown, and verifies remote first through the closed exact/absent/different/unavailable/unsupported outcomes. Proven absence alone may supersede the verify intent with a new target-bound entry; no source entry can deliver after switch. If the installation lineage is retirementPending/retired, restore still commits the local target but keeps fresh cloud generation/work blocked until reviewed re-registration creates a nonreused tuple; it never adopts the retired origin. A retained old receipt with the same semantic outbox ID cannot collide because server receipt identity includes target store/cloud generations. Reviewed cross-account seed strips all delivery intent. |
| **TEST-BACKUP-021** | Starting restore commit atomically pins or transfers the preview reservation's verified source/staged-store artifacts to the commit reservation before either can expire. Crash at handoff, preview TTL expiry, cleanup takeover, binding switch, committed restore, and rolledBack restore cannot delete a live dependency or leak an unreferenced artifact; every retry observes the same pin/retention state. |
| **TEST-BACKUP-022** | Bounded device-erasure recovery creates, fsyncs, decrypts, recounts, and CAS-binds the exact encrypted artifact/key before `DeviceResetRequested`; it reopens it immediately before reset and recreates or blocks while frozen source still exists. Crash at artifact/key creation, receipt attach, reset, registration disposition, each ordinary cleanup child, and final quarantine child adopts exact receipts. Ordinary credentials/projections clean before recovery-pending. Explicit purge, authorized crash-after-delete adoption, and signed missing/corrupt damage reconciliation remove every artifact/key/owner-scoped target and alone permit truthful device verification. |
| **TEST-BACKUP-023** | Quarantine recovery supports receipt-first local-only restore and protected export. Restore reserves one deterministic target binding/generation plus a progress ledger, adopts complete claimed or unclaimed targets before requiring the quarantine, and rebuilds only failed owner revisions while the quarantine verifies. A preview-authorized corrupt revision that disappears before commit still gets a prepared cleanup intent and independently verified absence receipt. Crash after preview-listed deletion adopts the exact receipt but re-inspects current absence on every use; a stale worker cannot recreate bytes after its builder fence is revoked, exact recurrence is re-cleaned, and replacement/unowned bytes fail closed. Crash during a post-bind build resumes the same deterministic revision/checkpoint. Fault injection between corrupt-current-build cleanup, absence receipt, and revision advance proves cleanup disposition plus advance is one crash-reconcilable CAS; retry never rebuilds a revision whose builder fence/cleanup receipt is terminal. Ordinary first-build absence and corrupt-cleanup advance each select exactly one current revision. Atomic switch finalizes device/composite recovered outcomes without automatic cloud merge. Export adopts a deterministic signed publication sidecar before artifact gates, records a surviving `RecoveryPoint`, and is accepted by PS-RESTORE-001. Recovery-target/quarantine two-copy faults, randomized encryption, response loss, later edits, post-recovery purge, and damage preserve the exact recovered store and terminal outcome. |
| **TEST-BACKUP-024** | Lossless backup includes every `RelationshipQuarantineEvidence` byte payload/digest, revision/fence, dependency edge, source hash, repair/review receipt, retention state, and exact counts. Restore rejects any mismatch, preserves evidence byte-for-byte as canonical-local immutable data, keeps it out of canonical projections/automatic merge/outbox through target verification, and retains dangling edges inspectably. Ordinary human-readable export emits redacted summaries and an exact omission manifest; raw diagnostic bytes require separate protected confirmation. |

## System-surface tests

| Test | Acceptance contract |
|---|---|
| **TEST-SYSTEM-001** | Without `DEC-SYSTEM-EXTENSIONS-001` approval, the archive contains no widget/control target, App Group, or related entitlement. If approved, widget timelines show only the reviewed projection, invoke narrow idempotent commands, and reload after edit, trash, privacy, or account change. |
| **TEST-SYSTEM-002** | App Intent entity resolution disambiguates duplicates and requires confirmation for ambiguous, external, bulk, or destructive writes. |
| **TEST-SYSTEM-003** | Spotlight indexes only the at-rest fields allowed while locked, opens stable redacted deep links, and generation-fences persisted records after privacy policy, lock-surface policy, trash, purge, account, or store-binding change. Child cases cover policy commit before index rewrite, termination between delete and rebuild, device lock while a prior index exists, protected data unavailable, stale result activation, unlock, and Clear Index response loss. The setting reports complete only after old-generation records are absent; lock safety never depends on a runtime lock callback. |
| **TEST-SYSTEM-004** | Without `DEC-SYSTEM-EXTENSIONS-001` approval, the archive contains no Share extension, App Group, or related entitlement. If approved, the Share extension atomically publishes one minimal staged manifest and operation-owned payload; only the main app may claim it and commit canonical capture exactly once. Child cases cover cancel before staging, extension termination before/after manifest publication, duplicate handoff, claim response loss, save, canonical failure, account/store mismatch, protected data unavailable, expiry, and cleanup interruption. Every terminal path releases access and deletes only operation-owned bytes; no stale stage is reported imported and no canonical partial write exists. |
| **TEST-SYSTEM-005** | Notification scheduling, delivery, action, cancellation, and permission changes preserve ReminderIntent and privacy level. |
| **TEST-SYSTEM-006** | URL schemes and universal links reject malformed or unauthorized mutation parameters and never bypass confirmation. |
| **TEST-SYSTEM-007** | Without `DEC-SYSTEM-EXTENSIONS-001` approval, entitlement and archive inspection proves that no App Group or extension projection exists. If approved, App Group projections expose only the reviewed minimum and cannot open another account namespace. Share stages use a closed writing, staged, claimed, and imported/cancelled/failed/expired lifecycle with atomic publication, claim fencing, redacted diagnostics, bounded retention, and generation-scoped cleanup; extension projections never receive notes, credentials, provider payloads, or raw security-scoped locators. |
| **TEST-SYSTEM-008** | Now Playing and CarPlay metadata, controls, and stale-cache invalidation match player state and the selected privacy policy. |
| **TEST-SYSTEM-009** | Missing, expired, restored, and cross-device cosmetic/supporter purchase states never hide or block any functional capability, alter canonical record meaning, or change synchronized behavior. Only the separately approved cosmetic/supporter benefit may appear or disappear. |
| **TEST-SYSTEM-010** | All user copy is externalized; locale-aware dates, numbers, units, bidirectional text, long strings, and RTL layout preserve identity, focus order, progress direction, and media numbering under the DEC-LOCALIZATION-001 launch scope. |

## Accessibility tests

| Test | Acceptance contract |
|---|---|
| **TEST-AX-001** | XCUIApplication accessibility audits run on every primary screen and meaningful empty, loading, error, conflict, and destructive-confirmation state; every report is resolved or reviewed with evidence. |
| **TEST-AX-002** | VoiceOver completes every primary flow on physical iPhone and iPad with correct labels, values, order, actions, announcements, and focus restoration. Required state children include protected-data unavailable, provisional local completion before remote settlement, retained/unavailable/restored Logbook subject, provider/private-feed relink, elected-device status, import cancellation/rollback, and RecoveryPoint creating/verifying/rebind. Share-stage cleanup becomes a required child only after `DEC-SYSTEM-EXTENSIONS-001` approves that extension surface. |
| **TEST-AX-003** | Voice Control completes representative capture, tracking, recurrence, import-review, and destructive flows using visible unique names. |
| **TEST-AX-004** | Switch Control reaches every action in representative flows without decorative loops or gesture-only commands. |
| **TEST-AX-005** | Full Keyboard Access completes iPad navigation, search, selection, reorder, form, conflict, Planner, dismissal, size-transition restoration, and same/interwindow move-copy flows with visible focus. A destination picker completes every drag-only path and rejects stale/cross-account targets accessibly. |
| **TEST-AX-006** | Every primary screen reflows at the largest Dynamic Type sizes in compact and regular width, long-string locale, and right-to-left locale. |
| **TEST-AX-007** | Reduce Motion removes nonessential motion while preserving state feedback and playback comprehension. |
| **TEST-AX-008** | Light/dark, Increase Contrast, Differentiate Without Color, Reduce Transparency, Bold Text, and Button Shapes preserve meaning and legibility. |
| **TEST-AX-009** | Presentation, validation, commit, cancel, deletion, deep link, scene restore, compact/regular transition, interwindow drop, protected-data loss/recovery, and iPad-column changes follow the focus lifecycle in 07 without another scene stealing focus. |
| **TEST-AX-010** | Persisted Spotlight, App Intents, notifications, lock screen, and any separately approved widget, App Group share stage, or Now Playing surface expose no visually or audibly redacted field. Stale index/stage generations, protected-data-unavailable, lock/unlock, applicable extension crash, and account/store switch are distinct child cases. |
| **TEST-AX-011** | If CarPlay is included, player browsing and remote commands pass concise-label, focus, privacy, and physical-route tests. |
| **TEST-AX-012** | Assistive Access preserves capture, choose-next, resume, complete, task, and play tasks with unambiguous destructive scope. |

## Privacy and security tests

| Test | Acceptance contract |
|---|---|
| **TEST-PRIVACY-001** | OAuth credentials and secrets exist only in the approved Keychain access group and never in any local persistence adapter, CloudKit, logs, analytics, exports, or backups. |
| **TEST-PRIVACY-002** | Network capture proves each provider receives only fields required for the requested search, metadata, weather, map, podcast, or sync operation. |
| **TEST-PRIVACY-003** | Notification, persisted Spotlight, Siri, accessibility output, and any separately approved widget, Now Playing, CarPlay, or App Group share stage obey the per-surface allowlist and redaction setting. Tests inspect already-persisted artifacts across lock, privacy-policy generation change, app termination, protected-data-unavailable, account/store change, and delayed cleanup; passing only a freshly rendered in-app view is insufficient. |
| **TEST-PRIVACY-004** | Account A content never appears in account B UI, extension storage, indexes, diagnostics, export, or background work. |
| **TEST-PRIVACY-005** | Imported cover images remove unnecessary EXIF and location metadata while preserving user-visible image quality. |
| **TEST-PRIVACY-006** | User-owned files use the approved data-protection class; temporary files, any separately approved App Group stage, recovery-point destination capabilities, private-feed credential attempts, and security-scoped access are operation-owned and released after commit, cancel, mismatch, expiry, or failure. Before first unlock or while the selected protection class is unavailable, readers fail with a typed temporary state and never create an empty replacement, downgrade protection, log a locator, or claim cleanup/success. |
| **TEST-PRIVACY-007** | Diagnostics redact title, note, location, token, provider payload, file path, and external account identifiers by default. |
| **TEST-PRIVACY-008** | Privacy manifest, Xcode privacy report, App Store privacy answers, and privacy policy match the binary and third-party SDK inventory. |
| **TEST-PRIVACY-009** | Erase-device and erase-iCloud flows preview exact scope and surviving/non-surviving recovery points, bind a trusted generation fence, invalidate old outbox/system projections, clean credentials/integrations, and expose requested/cleanup-pending/verified as distinct states. An offline old device cannot make retired payload current; private-cloud-only completion leaves an unbound local-only store and requires reviewed reseeding. Under the true-erase decision, device-only completion leaves a fresh empty unbound store while cloud payload remains explicitly restorable and never silently rehydrates it. An automatic-rehydrate decision renames the command/receipt to clear-local-and-redownload and does not claim erasure. |
| **TEST-PRIVACY-010** | Combined device-and-private-iCloud erase uses system iCloud/CloudKit authentication, not an app-owned content credential. Device cleanup deletes ordinary credentials and general control proof; while cloud work is pending, its receipt may list only the exact registration key still needed for ACK and the operation-scoped nonexportable coordinator-lease key whose public verifier/token limits it to that erase. Key creation after device reset is reconciled as the same protected exception. EraseVerified, cancel, response-loss adoption, or takeover loss deletes/verifies the old lease key. Device-scope verification reports temporary handles truthfully, and final combined `committed` requires zero registration/lease-key handles. |
| **TEST-PRIVACY-011** | Account erase atomically rechecks the signed preview's source revision, dependencies, recovery partition, exact store/cloud generations, and exclusive registration-operation state while installing an operation-owned source/control freeze. Concurrent content or activation/rotation/retirement either precedes the fence and invalidates/reconciles the preview, or is blocked/CAS-ordered afterward. Crash adopts the same reservation. Any authoritative cloud inventory, registration origin, or required recovery-point change produces a new signed reconfirmation without widening the frozen scope. Immediately before the first cloud/device destructive child, a required surviving recovery point is revalidated with a destination hold through completion. Loss before deletion changes no data; loss after a partial cloud or device deletion preserves exact accepted-child/deleted-set/remaining-manifest receipts and permits only a signed replacement backed by a complete original pre-erase recovery point, or the separately typed post-partial no-recovery choice when policy allows it. No next child runs while evidence is invalid, and no unpreviewed record is missed or written through the freeze. |
| **TEST-PRIVACY-012** | Network capture and server-schema allowlist prove `ServerDeviceRegistrationRecord` contains only random ID/generation, server pending/active/retired lifecycle, nonsecret verifier, server fences/times, and allowed ACK fields. `pendingLocal`, `retirementPending`, `activeRegistrationKeyLost`, verifier-plan revisions, opaque key handles, operation-local evidence, private keys, device names, content, profile, and reusable credentials never serialize or upload. Local key-loss/retirement-pending leaves server state active until authenticated retirement. |
| **TEST-PRIVACY-013** | Device and private-iCloud scopes advance independently and join only on exact selected-scope receipts. Combined cloud cancel plus device pending preserves the device freeze/hold; device verification yields `deviceErasedCloudRetained`, explicit device recovery yields `deviceAndCloudRetainedAfterRecoveryAndCancel`, and cloud verification plus device recovery yields `cloudErasedDeviceRecoveredLocalOnly`. None is mislabeled both-scopes verified. If the cloud terminal arrives after recovery, reconciliation retires only the old cloud generation and preserves the exact recovered binding/provenance, writable readiness, and all later edits. The retained quarantine key survives composite terminal state until exact later purge/damage without comparing or deleting later user edits. |

| Security test | Acceptance contract |
|---|---|
| **TEST-SEC-001** | OAuth state, redirect URI, PKCE where supported, token refresh, and disconnect resist callback substitution and token leakage. |
| **TEST-SEC-002** | Import and restore reject traversal, symlink escape, decompression bomb, malformed archive, oversized payload, and checksum tampering. |
| **TEST-SEC-003** | Deep links, App Intents, notifications, and any separately approved widget/extension request cannot bypass domain authorization, account namespace, or confirmation. |
| **TEST-SEC-004** | Conditional on a future `DEC-INTELLIGENCE-001` milestone: provider/RSS text presented to an on-device model is untrusted input; tool allowlists and confirmation prevent prompt-driven mutation or disclosure. It is not a current release gate while intelligence is deferred. |
| **TEST-SEC-005** | CSV export neutralizes formula execution while preserving round-trip value through the documented import path. |
| **TEST-SEC-006** | File URLs, bookmarks, and cached artwork cannot escape the app container or any separately approved App Group container and are invalidated after deletion. |
| **TEST-SEC-007** | Dependency, entitlement, privacy-manifest, and binary scans have no unresolved release-blocking finding. |

## Retired Community test namespace

`TEST-COMMUNITY-001` through `TEST-COMMUNITY-018` are retired historical
identifiers. `DEC-PRIVATE-ONLY-001` prohibits the DownTimed account, social
graph, Community service, public publication, and hosted moderation boundary
those tests described. They are not release branches, conditional gates, or
future implementation instructions.

## Performance and resource tests

The budgets originate in
[00 Scope and decisions](00-scope-and-decisions.md#performance). They are
targets for the future implementation, not current measurements.

| Test | Acceptance contract |
|---|---|
| **TEST-PERF-001** | Warm navigation using cached local data completes within 100 ms at the 95th percentile on the slowest supported representative device. |
| **TEST-PERF-002** | Common local mutation acknowledgement completes within 150 ms at the 95th percentile without waiting for cloud/provider propagation. |
| **TEST-PERF-003** | Search, filter, group, and scroll remain responsive with 10,000 library items and representative artwork/cache misses. |
| **TEST-PERF-004** | A 2,000-row import remains resumable and does not block the main actor during parse, match, review pagination, or commit. |
| **TEST-PERF-005** | Logbook and queue pagination show no duplicate/missing row and maintain bounded memory under concurrent updates. |
| **TEST-PERF-006** | Artwork decoding, theme changes, large Dynamic Type, and accessibility labels do not introduce sustained scroll hitching. |
| **TEST-PERF-007** | Background playback and downloads remain within measured memory, energy, network, and storage budgets and respond to system pressure. |
| **TEST-PERF-008** | Cold launch, offline launch, initial cloud hydration, and account switch publish usable states without watchdog termination or main-thread I/O. |

## Failure-injection matrix

| Test | Injected failure | Required outcome |
|---|---|---|
| **TEST-FAULT-001** | Terminate before and after each repository, import cancellation/compensation, migration, Trakt election/relink, sync, App Group share-stage claim/cleanup, backup lifecycle/capability rebind, and restore transaction boundary. | Resume, cancel, adopt, or compensating rollback produces one logical result with no partial user-visible graph, indefinite Creating state, resurrected worker, duplicated provider effect, or orphan staged/capability-owned file. |
| **TEST-FAULT-002** | Network changes from online to offline, high latency, packet loss, and recovery during provider and cloud operations. | Local work remains committed; retries are bounded, inspectable, and idempotent. |
| **TEST-FAULT-003** | CloudKit returns partial failure, server-record-changed, quota, limit, authentication, and retry-after errors. | Durable outbox work and opaque engine-state ordering remain correct; `CKSyncEngine` owns documented transient retry, and repair remains possible. |
| **TEST-FAULT-004** | Trakt mock returns token expiry, rate limit, malformed JSON, duplicate page, stale cursor, timeout, and success after client timeout. | Adapter neither loses nor duplicates canonical events. |
| **TEST-FAULT-005** | Filesystem reports low storage, permission loss, protected data unavailable before first unlock, stale/revoked security-scoped capability, missing/replaced file, checksum mismatch, and eviction. | User-authored data remains; store, App Group stage, recovery point, private-feed binding, cache, and download state become typed, truthful, and recoverable without fabricating empty data or a verified file. |
| **TEST-FAULT-006** | Device clock, timezone, locale, calendar, and DST change during tracking, Planner, notification, and sync operations. | Instant and local-date semantics remain correct; conflict policy does not trust wall clock alone. |
| **TEST-FAULT-007** | Notification permission is denied, revoked, provisionally granted, or changed while requests exist. | ReminderIntent persists and the delivery cache reconciles without duplicates. |
| **TEST-FAULT-008** | Audio interruption, route loss, media-service reset, background suspension, and CarPlay connection change. | Playback and remote state converge once without false completion. |
| **TEST-FAULT-009** | Provider metadata deletes, renumbers, splits, merges, or changes identity-looking fields. | Identity aliases and user overrides preserve history and surface ambiguity. |
| **TEST-FAULT-010** | App Intent, widget, main app, second iPad window, interwindow drop, share-stage claim, and old/new elected Trakt devices mutate or act on the same aggregate concurrently. | Base revision, destination generation, election fence, and idempotency rules produce deterministic merge/conflict; stale scenes, drops, stages, and provider workers cannot commit. |

## Pre-mortem risk register

| Risk | Predicted failure | Early warning | Preventive evidence | Blocking gate |
|---|---|---|---|---|
| **RISK-SCOPE-001** | Release is called Sofa parity while Player or Planner is absent, or both are forced into release one before the base is trustworthy. | Milestone or marketing language diverges from DEC-SCOPE-001. | Approved release-slice branch and mapped test selection. | RG-SPEC, RG-STORE |
| **RISK-SYNC-001** | The selected explicit-sync topology is treated as proven before duplicate, account-change, tombstone, registered-device acknowledgement, device-only opt-out, and repair behavior passes. | Production schema work outruns TEST-CLOUD-001/014–032 or the device-registry decision. | Validate decided `DEC-SYNC-001`, resolve `DEC-DEVICE-REGISTRY-001`, and pass TEST-CLOUD-001 plus TEST-CLOUD-014 through TEST-CLOUD-032 with device-only opt-out and separate erase semantics. | RG-ARCH |
| **RISK-SYNC-002** | The UI says synced after local commit while iCloud or Trakt is pending or failed. | One boolean drives all sync presentation. | Distinct local/cloud/provider states and TEST-CLOUD-012. | RG-VERTICAL |
| **RISK-IDENTITY-001** | Work, edition, release, episode, or feed identity is collapsed and later imports corrupt history. | Title slug or provider-plus-ID alone is a unique key. | Identity hierarchy review and TEST-LIB-001 through TEST-LIB-004. | RG-ARCH |
| **RISK-EVENT-001** | Retry, concurrent start/lifecycle, rewatch, correction, offline delta/assertion, date-only backdating, waiting for every device before acknowledging completion, or subject trash/restore overwrites intent, blocks offline use, duplicates Logbook history, shifts a selected day after travel, or makes an occurrence unintelligible. | Mutable started/finished fields are canonical, a selected day is coerced to midnight, a delta stores only its locally computed result, completion UI stays pending on an unrelated offline registration, or a LogEvent renders only through a live item join. | Immediate provisional local completion, closed Instant/LocalDate occurrence semantics, bounded exact candidate-set fencing without an all-device success dependency, immutable minimum LogEvent subject snapshots plus stable restore aliases, raw delta/base-bound assertion events, lifecycle conflict repair, TEST-TRACK-011 through TEST-TRACK-017, TEST-LOG-001/004/005, and TEST-REPO suite. | RG-ARCH, RG-DATA |
| **RISK-MIGRATION-001** | A production schema change strands existing CloudKit or local stores. | No immutable prior-version fixture or forward-only plan exists. | TEST-MIGRATION suite before schema promotion. | RG-DATA |
| **RISK-IMPORT-001** | TV Time rescue silently loses rows, credentials, or decisions, duplicates them after interruption, leaves work alive after cancel, or rolls back later user edits. | Counts do not reconcile, source hash is absent, cancellation has no generation fence, rollback lacks an attributable mutation ledger, or credential repair creates a second session. | All-state cancellation plus resumable compensating rollback child cases in TEST-IMPORT-001 through TEST-IMPORT-013. | RG-DATA |
| **RISK-TRAKT-001** | Multi-device two-way sync duplicates plays, oscillates ratings, races device tokens/election, or propagates unintended deletion. | Cursor advances before commit, no provider shadow/elected-device fence exists, a second device appears connected without relink, or a stale device can refresh/push after handoff. | Per-device credential relink, fenced elected sync device, mock-server election/handoff, and crash-window TEST-TRAKT suite. | RG-DATA |
| **RISK-DELETE-001** | Cascade/early payload delete erases history, a write enters after account-erase validation, a control ACK is lost/forged, a stale epoch beats purge/erase, portable files leak device vectors, or a frozen remote device never recovers. | Physical deletion runs before a durable source freeze, exact authenticated device disposition, independent retention, server epoch CAS, authoritative inventory, portable redaction, and erase-completion reconciliation. | Tombstones, recovery window, TEST-CLOUD-017 through TEST-CLOUD-031, TEST-BACKUP-009, TEST-BACKUP-010, TEST-BACKUP-019, TEST-BACKUP-022, TEST-BACKUP-023, and TEST-PRIVACY-009 through TEST-PRIVACY-013. | RG-DATA |
| **RISK-BACKUP-001** | Export is mistaken for a backup, a RecoveryPoint remains indefinitely Creating, a copied device capability is mistaken for portable file authority, untrusted restore exhausts storage, or restore cannot recover/replay its exact terminal state. | “Full JSON” has no versioned manifest/round-trip test, Creating has no bounded reconciliation, restored bookmarks are treated as ready, or reservation states/leases/artifact pins are transient. | RecoveryPoint lifecycle/capability-rebind child cases, TEST-BACKUP-001 through TEST-BACKUP-024, and TEST-REPO-012. | RG-DATA |
| **RISK-PLAYER-001** | Background audio, queue, position, downloads, or restored private-feed access fail under interruption, low storage, or device credential loss. | Simulator happy path is the only evidence, a credential-bearing URL becomes canonical/portable, or rebind creates a second subscription and loses history. | Physical-device TEST-PLAYER/TEST-FAULT suites plus sanitized-feed and exact credential-rebind child cases in TEST-PLAYER-001/011 and TEST-PRIVACY-001/006. | RG-FEATURE |
| **RISK-PLAN-001** | All-day and recurring reminders shift, duplicate, or vanish across DST and travel. | All dates are stored as UTC instants. | Tagged time model and TEST-PLAN-001 through TEST-PLAN-005. | RG-FEATURE |
| **RISK-PRIVACY-001** | Widgets, persisted Spotlight, App Group share stages, notifications, Siri, Now Playing, or diagnostics expose private content across lock/account transitions. | Each surface builds labels from the full entity, assumes lock triggers immediate rebuild, or leaves stale extension/index bytes. | Redact before persistence, generation-fenced invalidation/cleanup, protected-data tests, per-surface allowlists, TEST-SYSTEM-003/004/007, and TEST-PRIVACY-003/006. | RG-PRIVACY |
| **RISK-APPREVIEW-001** | App Review rejects copycat presentation, unsupported background modes, unauthorized media use, or inaccurate privacy claims. | Review notes and rights inventory are assembled after feature freeze. | Continuous compliance ledger and final binary/privacy review. | RG-STORE |
| **RISK-PERF-001** | Large library, import, artwork, or history makes the app stall or terminate. | Unbounded fetches and main-actor parsing appear in traces. | TEST-PERF suite on representative hardware. | RG-PERF |
| **RISK-BUSINESS-001** | A later purchase accidentally gates functionality or makes two devices interpret the same record differently. | Purchase checks enter domain/application commands or disable a non-cosmetic surface. | `DEC-BUSINESS-001`, `PS-PURCHASE-001`, and TEST-SYSTEM-009 prove that purchase state affects only separately approved cosmetics/supporter acknowledgement. | RG-SPEC, RG-STORE |
| **RISK-PROVIDER-001** | Provider terms, IDs, image caching, or regional behavior invalidate a core feature. | Provider selected without terms/cache/identity matrix. | DEC-META-001 spike and adapter fixtures. | RG-ARCH |
| **RISK-PLATFORM-002** | Widgets, extensions, multiwindow drag and drop, CarPlay, or a future Mac product silently expand write authority or scope. | A secondary surface instantiates persistence, a share extension writes canonical data directly, a drag payload carries private fields, or scene restoration trusts a stale account route. | Main-app-only canonical share claim, minimal App Group staging, generation-scoped scene/drop validation, shared command layer, and TEST-SHELL/TEST-SYSTEM suites. | RG-PLATFORM |

Accessibility-specific RISK-AX-001 through RISK-AX-007, RISK-PLATFORM-001,
RISK-CARPLAY-001, and RISK-MAC-001 are defined in 07 and are part of the same
release pre-mortem.

## Release-scope selection

DEC-SCOPE-001 is resolved to the tracker-first vertical slice. The broader
branches remain documented as future scope so their test contracts are not
lost:

| Approved branch | Release-blocking tests | Required product language |
|---|---|---|
| **Approved: tracker-first vertical slice** | Every applicable test required by RG-ARCH, RG-DATA, RG-FEATURE, RG-PLATFORM, RG-AX, RG-PRIVACY, and RG-PERF for the included slice. This explicitly includes Shell, Library, Tracking, Rating, Note, TV, Logbook, Import, Repository, Migration, Cloud, Trakt if enabled, Backup, System, Accessibility, Privacy, Security, Performance, and Failure-injection families. Player and Planner tests remain specified destination contracts but are not marked passed or included. | The release is tracker-first and is not described as full Sofa parity. |
| Player or Planner added to tracker-first | Base tests plus every test family for each included module and its system surfaces. | Store metadata names only implemented and verified modules. |
| Full Player and Planner release | Every applicable private-app/module test family, including physical-device Player, notifications, attachments, and conditional CarPlay tests. | Sofa parity language is allowed only after every accepted non-social outcome has evidence and no unverified gap is represented as complete. |
| Broad comparator outcome parity | All accepted private outcomes, every applicable module test, comparator-specific migration/portability tests, and current lifecycle refresh. Social/account/community outcomes remain rejected rather than omitted from the denominator. | “100% parity” may be used only as an internal evidence label against a named, dated, deduplicated denominator with passing/adapted/rejected evidence; it does not authorize App Store metadata or marketing copy. Removed, negative, contradicted, historical, unknown, and specification-only rows are disclosed rather than counted as features. |

CarPlay is included only when Player is included, the entitlement and template
design are approved, and TEST-PLAYER-012, TEST-SYSTEM-008, TEST-AX-011, and
physical-route failure tests pass.

## Release gates

### RG-SPEC — Blueprint approval

Pass criteria:

- README and indexed product files 00, 03 through 09, and 15 through 19 are
  internally consistent and traceable.
- DEC-SCOPE-001 has an approved release branch.
- `DEC-IPAD-DESIGN-001` is resolved to the original adaptive iPad contract in
  [18](18-ipad-experience-blueprint.md); historical audit screens, comparator
  captures, and iPad-sized Mac/Catalyst evidence do not satisfy this gate.
- Product/domain decisions, Apple's HIG and installed SDK behavior, and the
  normative iPad contract in 18 define conformance. Figma coverage recorded in
  [19](19-figma-prototype-coverage-ledger.md) is optional downstream
  brainstorming/alignment evidence; no prototype approval is required before a
  conforming native implementation proceeds.
- A material implementation departure from the normative iPad contract reopens
  RG-SPEC and requires a product decision. A Figma mismatch alone does not fail
  RG-SPEC, RG-PLATFORM, or any release gate; update downstream Figma evidence to
  match approved product truth and verified native behavior.
- DEC-BUSINESS-001 and `PS-PURCHASE-001` prove every functional capability is
  free and any separately approved purchase is cosmetic/supportive only.
- Every included capability has a requirement, owner, flow, accessibility
  rule, and test.
- No marketing or milestone calls unimplemented destination scope complete.

### RG-ARCH — Architecture and schema freeze

Pass criteria:

- `DEC-ONBOARDING-RECEIPT-REPAIR-001` is resolved and TEST-SHELL-009 passes.
- `DEC-CLOUD-V1-SCOPE-001` retains private iCloud in V1. The selected
  `DEC-SYNC-001` topology and `DEC-SYNC-OPTOUT-001` behavior pass their complete
  cloud matrix before any production capability, schema, or release promise.
- Identity hierarchy and dedupe/alias contracts pass TEST-LIB-001 through
  TEST-LIB-004.
- Repository event, projection, outbox, account namespace, and tombstone
  contracts pass TEST-REPO-001 through TEST-REPO-013.
- DEC-META-001 provider matrix and caching/licensing rules are approved for
  every included category.
- `DEC-DELETE-001` and `DEC-BACKUP-001` are resolved.
- `DEC-RESTORE-ACCOUNT-001`, `DEC-ERASE-RECOVERY-001`, and the always-applicable
  local-retention axis of `DEC-DEVICE-ERASE-QUARANTINE-001` are resolved and
  their selected branches pass TEST-BACKUP-014, TEST-BACKUP-015,
  TEST-BACKUP-019, and TEST-BACKUP-022 through TEST-BACKUP-023 as applicable. The
  retained-cloud device-erase post-cleanup axis is also resolved.
- `DEC-ERASE-BARRIER-001` and `DEC-DEVICE-REGISTRY-001` are resolved and
  TEST-CLOUD-017 through
  TEST-CLOUD-031 prove the selected registry, barrier, takeover, and stale-device
  rejection contracts. If no enforceable anti-resurrection equivalent is
  proved, RG-ARCH fails and private iCloud remains blocked. Proof failure does
  not change `DEC-CLOUD-V1-SCOPE-001`; dropping the guarantee is not a passing
  branch.
- Forward-only local migration and the CloudKit migration strategy pass their
  prototypes.

No full production schema is authored before this gate.

### RG-VERTICAL — First end-to-end slice

Pass criteria:

- Local launch, capture, Pile/list placement, one tracking mode, partial
  completion, Logbook event, trash/undo, and backup work offline.
- The same slice syncs across two controlled devices with truthful local/cloud
  status and no duplicate event.
- Every production behavior was developed through observed red-green-refactor
  evidence.
- Included iPhone and iPad flows pass their initial TEST-AX matrix.

### RG-DATA — Data safety and interoperability

Pass criteria:

- All repository, migration, import, CloudKit, enabled Trakt, backup, restore,
  deletion, and relevant failure-injection tests pass.
- TEST-BACKUP-001 through TEST-BACKUP-024 pass, including bounded device recovery,
  response-loss restore/export, and RelationshipQuarantineEvidence round trips.
- Restore is proven against a backup produced by the release candidate.
- Every source count reconciles and every cursor advances only after durable
  commit.
- Import cancellation passes from every durable state with its defined
  no-write, committed-receipt, or paused-rollback outcome, and compensating
  rollback passes every child/crash boundary without reversing a later edit.
  Enabled Trakt passes second-device relink and fenced elected-device handoff
  with no stale provider write.
- Every RecoveryPoint used as recovery has verified bytes/sidecar and a current
  device capability; Creating, capability-rebind-required, unavailable, and
  verified-ready are never collapsed.
- Destructive account scope is linearized by the tested write-admission freeze;
  purge/erase barriers use exact registered-device dispositions, independent
  retention, and post-barrier inventory reconciliation before payload deletion.
- There is no known data-loss, cross-account, duplicate-history, resurrection,
  or unrecoverable-migration defect.

### RG-FEATURE — Included module completeness

Pass criteria:

- All TEST-SHELL, TEST-LIB, TEST-TRACK, TEST-RATING, TEST-NOTE, TEST-TV, and
  TEST-LOG cases required by the approved slice pass.
- TEST-PLAYER and TEST-PLAN cases pass in full for any included Player or
  Planner module.
- Provider-offline and permission-denied behavior preserves canonical local
  data.
- Every Sofa mapping in 06 is accurately marked implemented, excluded,
  decision, or not included; none is assumed from a screenshot.

### RG-PLATFORM — Platform and system surfaces

Pass criteria:

- The iPad release candidate preserves the navigation, pane-collapse behavior,
  task continuity, transient presentations, and state adaptations required by
  Product 18 and current Apple platform behavior. Verified SwiftUI runtime and
  tests, not Figma, decide this gate. Any intentional material product-contract
  change has a traceable renewed RG-SPEC approval.
- iPhone and iPad adaptive navigation, compact/regular size transitions, scene
  restoration, multiwindow concurrent edits, same/interwindow drag and drop plus
  non-drag alternatives, keyboard, pointer, and deep links pass the shell and
  accessibility matrices on physical hardware where required.
- Every included widget, App Intent, Spotlight item, share extension,
  notification, and URL entry point passes TEST-SYSTEM-001 through
  TEST-SYSTEM-007 as applicable.
- TEST-SYSTEM-008 and CarPlay-specific tests pass if CarPlay is included.
- TEST-SYSTEM-009 passes for every applicable cosmetic/supporter purchase state.
- TEST-SYSTEM-010 passes under the approved localization scope, with documented
  N/A evidence only where a configuration genuinely cannot apply.
- Protected-data-unavailable launch/background entry and persisted Spotlight
  lock-policy transitions pass their crash and account/store-generation child
  cases. App Group share-stage claim/cleanup joins this gate only after
  `DEC-SYSTEM-EXTENSIONS-001` approval.
- No Mac target, AppKit dependency, or Mac release claim enters this project.

### RG-AX — Accessibility

Pass criteria are the accessibility release gate in 07, with fresh artifacts
for TEST-AX-001 through TEST-AX-012 as applicable. There is no unresolved issue
that prevents a primary task using VoiceOver, Voice Control, Switch Control,
Assistive Access, Full Keyboard Access, or largest Dynamic Type.

### RG-PRIVACY — Privacy, security, and compliance

Pass criteria:

- TEST-PRIVACY-001 through TEST-PRIVACY-013 and TEST-SEC-001 through
  TEST-SEC-007 pass against the signed release candidate.
- Every applicable archived app/extension/SDK bundle has a valid privacy
  manifest and required signature; every required-reason API has an approved
  declaration; the archive privacy report, App Store privacy answers, privacy
  policy, processor inventory, binary contents, and observed traffic agree.
- OAuth tokens, user notes, planner locations, private titles, and source
  archives are absent from diagnostics and unauthorized system surfaces.
- Security review has no unresolved critical or high finding and no unresolved
  finding with a practical path to data loss, account crossing, secret
  disclosure, or unauthorized mutation.

Apple references:

- [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files)
- [App Privacy details](https://developer.apple.com/app-store/app-privacy-details/)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Offering account deletion](https://developer.apple.com/support/offering-account-deletion-in-your-app)
- [App age ratings](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/)

The private app has no custom product account and uses erase-device,
erase-iCloud, and provider-disconnect language. `DEC-PRIVATE-ONLY-001`
prohibits a Community/social account, service, or publication gate.

### RG-PERF — Performance and resilience

Pass criteria:

- TEST-PERF-001 through TEST-PERF-008 meet the budgets on representative
  supported hardware.
- Background audio/download resource evidence exists for any release including
  Player.
- The release candidate completes 100 scripted cold/warm/offline/hydration/
  import/background cycles across the approved device matrix with zero
  reproducible P0 or P1 crash, watchdog, corruption, or privacy failure.

### RG-BETA — TestFlight release candidate

Pass criteria:

- The exact signed candidate passes clean install, upgrade from every public
  schema version, restore, account switch, and uninstall/reinstall scenarios.
- Internal then external TestFlight use produces no unresolved P0/P1 defect.
- The candidate remains unchanged for seven consecutive days except for
  metadata and server-side configuration that cannot alter domain behavior.
- Support, privacy, export, recovery, and feedback paths are reachable.
- A rollback/forward-repair runbook has been rehearsed with synthetic data.

### RG-STORE — App Store submission

Pass criteria:

- The release toolchain is accepted by App Store Connect and supports the
  minimum iOS/iPadOS 26.0 deployment target and selected submission SDK.
- Store screenshots, copy, keywords, and review notes describe only verified
  functionality and use original DownTimed presentation. Comparator names and
  parity claims are absent unless separately approved by legal and metadata
  review.
- Background modes correspond to active, demonstrable features.
- Third-party metadata, artwork, streaming, downloading, map, weather, music,
  and CarPlay authorization or terms evidence is attached or available.
- Copycat, intellectual-property, privacy, account/data deletion, StoreKit for
  digital value unless a documented storefront-specific exception applies,
  restore, subscription disclosure, and minimum-functionality review is
  complete.
- The reviewer can exercise offline behavior and any enabled OAuth integration
  using safe review instructions.

Primary reference:
[Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/).
Guideline 4.1 affects copycat presentation, 2.5.4 constrains background modes,
5.2.3 affects third-party audio/video streaming and downloading, 1.2 governs
user-generated content, 4.8 governs equivalent login options, and 5.1.1(v)
requires in-app account deletion when account creation is supported.

## Continuous integration policy

Every change to production code will require:

1. formatting and static analysis;
2. pure domain and repository contract suites;
3. affected migration/import/provider fixture suites;
4. affected SwiftUI state and UI tests;
5. privacy-manifest and entitlement validation;
6. TEST-ID traceability validation;
7. a changed-file review proving no fixture or snapshot was updated merely to
   hide a regression.

Nightly or scheduled verification adds:

- complete simulator device/locale/appearance matrix;
- CloudKit development-container integration;
- provider mock-server contracts and approved live smoke tests;
- large-library/import/history performance suites;
- dependency and security scans;
- accessibility audits over the complete state catalog.

Release-candidate verification adds physical devices, background audio,
network transitions, low storage, notification privacy, TestFlight upgrade,
and CarPlay when included.

## Failure severity and release policy

| Severity | Definition | Release policy |
|---|---|---|
| P0 | Data loss/corruption, cross-account disclosure, secret exposure, unauthorized destructive action, migration/restore destruction, or app unusable for the primary task. | Stop work on release scope; no build advances until fixed and regression-tested. |
| P1 | Primary flow blocked, sync duplicates history, accessibility blocks a primary task, background player fundamentally unreliable, or serious App Review/compliance defect. | Blocks release candidate and TestFlight promotion. |
| P2 | Recoverable secondary-flow defect, significant polish/performance problem, or accessibility issue outside a primary task. | Must be fixed or explicitly removed from release scope; cannot be silently accepted. |
| P3 | Minor non-blocking polish with no data, privacy, accessibility, or compliance effect. | May be scheduled after release with documented owner and user impact. |

Flaky tests are defects. Repeated reruns cannot turn a failed release gate into
a pass.

## Rollback and forward repair

- A binary rollback is not assumed to reverse a CloudKit production schema.
  Cloud schemas evolve additively and require forward-compatible readers.
- Before a migration release, create and verify a user-accessible backup and a
  synthetic operational recovery snapshot.
- Migration writes use durable phase markers and compensation; they never
  delete the last readable source store before validation.
- Provider or catalog outage is isolated by adapters and cannot prevent local
  library access, export, or restore.
- A bad provider mapping is repaired through aliases and corrective events, not
  destructive identity rewrites.
- A release that corrupts projection logic ships a forward repair that rebuilds
  projections from retained events and validates counts before replacing them.
- App Store phased release is paused for a reproducible P0/P1 issue. Recovery
  communication states whether local data is safe, what actions to avoid, and
  how to export.

## Final release evidence index

The release record contains:

- approved suite revision and release-scope decision;
- requirement-to-test traceability export;
- signed build identifier and source revision;
- unit, integration, UI, accessibility, performance, security, and physical
  device result artifacts;
- store migration fixture hashes and backup/restore checksum report;
- CloudKit schema environment and promotion record;
- provider fixture versions and approved live-smoke date;
- privacy manifest/report, entitlement list, provider/asset rights ledger, and
  App Review notes;
- known-issue list with no unresolved release-blocking entry;
- rollback and forward-repair rehearsal record.

Until those artifacts exist, DownTimed remains a pre-implementation
specification and no feature, parity row, platform surface, or release gate is
represented as implemented or verified.
