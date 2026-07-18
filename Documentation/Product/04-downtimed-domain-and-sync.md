# DownTimed Domain and Sync

Status: normative destination-domain specification with a partial tracker
implementation
Applies to: one private app instance on iPhone and iPad
Persistence topology: transactional local canonical store plus explicit
`CKSyncEngine` under decided `DEC-SYNC-001`

Current implementation covers a tracker subset, the selected and
production-composed Core Data local engine, and the failed SwiftData comparison
adapter. The full entity, outbox, import/export, backup, and sync contract is not
implemented. See the canonical [agent handoff](../../docs/agent-handoff.md).

## Reading contract

This document assigns ownership for every durable fact and defines the
transactions, invariants, merge rules, outbox, conflicts, tombstones, imports,
backup, and account-change behavior required by
[03 Information architecture](03-downtimed-information-architecture.md).
It implements the locked decisions in
[00 Scope and decisions](00-scope-and-decisions.md) and the master invariants in
[README](README.md).

The native model contains no product `User`, social `PersonProfile`,
`Household`, `Space`, membership, account role, synchronized participant,
fused item, shared rating, or shared-database entity. It has no web-session,
app-owned server-database, or Mac-shell dependency. All private personal
records belong implicitly to the current private app store. `PersonReference`
is a private contextual name used for facts such as Recommended By or Watched
With; it is not an account, profile, participant, or provider-derived content
credit. `ExternalAccount` means an optional provider connection such as Trakt,
never a DownTimed identity. `DEC-PRIVATE-ONLY-001` prohibits a Community
account or service.

Use-case algorithms belong in [05 Pseudocode](05-downtimed-pseudocode.md),
feature-to-data traceability belongs in
[06 Parity and gap matrix](06-parity-gap-matrix.md), platform/accessibility
verification belongs in [07 Accessibility and platform matrix](07-accessibility-and-platform-matrix.md),
and executable failure evidence belongs in
[08 Test and release strategy](08-test-and-release-strategy.md).

## Architecture boundary

```mermaid
flowchart TB
  UI["SwiftUI feature modules"] --> UseCases["Pure Swift use cases"]
  UseCases --> Repo["Repository protocols and transactions"]
  Repo --> Local["Local persistence implementation"]
  Repo --> Outbox["Durable outbox and background work"]
  Outbox --> PrivateCloud["Person's private CloudKit database"]
  Outbox --> Trakt["Optional Trakt adapter"]
  UseCases --> Providers["Replaceable metadata adapters"]
  UseCases --> Import["Versioned import and restore adapters"]
  UseCases --> Index["Spotlight and App Intent projections"]

  Excluded["Explicitly excluded from this architecture"]:::excluded
  Excluded -.-> Shared["Household or shared CloudKit domain"]:::excluded
  Excluded -.-> Web["Server authority for canonical private data"]:::excluded
  Excluded -.-> Mac["Mac target"]:::excluded

  classDef excluded fill:#eee,stroke:#888,stroke-dasharray: 5 5,color:#555
```

Domain and use-case code may depend on repository protocols, clocks, stable-ID
generators, and adapter protocols. It may not depend on SwiftData model objects,
CloudKit record types, view state, or provider response structs. This boundary
keeps the selected `DEC-SYNC-001` adapter and local persistence framework from
leaking throughout the product.

Each SwiftUI window/scene owns a separate noncanonical presentation record:
scene session ID, navigation path of stable entity IDs, selection, search and
filter terms, inspector/sheet visibility, scroll anchors, and uncommitted draft
references. Scene records are device-local and never domain facts, merge bases,
CloudKit records, provider input, outbox work, or portable backup content. Every
scene resolves IDs against the one active repository binding before display or
command submission; account/store replacement, deletion, restore, or a stale
revision invalidates only the affected route/draft and cannot recreate an entity
or fork canonical state.

## Data ownership inventory

Every durable entity has a stable `DATA-*` ID. “Canonical” means DownTimed owns
the personal fact. “Replaceable” means the record can be refetched or rebuilt.
“Device-local” means it is deliberately not replicated as a CloudKit asset.

### Content and metadata

| Data ID | Entity and ownership | Relationships and invariants |
|---|---|---|
| `DATA-CONTENT-001` | `ContentRecord`; canonical identity shell, replaceable descriptive metadata | Parent of LibraryItems and relations. Work, release/edition, season, episode, and podcast episode are distinct scopes. Provider fields retain provenance. |
| `DATA-RELATION-001` | `ContentRelation`; canonical normalized relationship | Directed relation between two ContentRecords with typed kind and source. Parent/sequence relations cannot form invalid self-cycles. |
| `DATA-EXTERNAL-ID-001` | `ExternalIdentifier`; canonical identity evidence | Belongs to one ContentRecord. Identity key includes provider, namespace, entity kind, value, region/storefront where relevant; never provider value alone. |
| `DATA-PROVIDER-SNAPSHOT-001` | `ProviderSnapshot`; replaceable | Immutable fetched candidate with provider, policy/version, fetched-at, expiry, raw provenance hash, and field payload. It never overwrites an override or history. |
| `DATA-PROVIDER-SHADOW-001` | `ProviderShadow`; canonical sync comparison evidence | Last verified provider-side value and revision for one mapped field/resource. It is the base in three-way delta comparison, advances only after verification, and is distinct from a pagination cursor or operation log. |
| `DATA-OVERRIDE-001` | `UserOverride`; canonical personal edit | Belongs to ContentRecord plus field key. Stores value, effective time, modified time, source operation, and optional cleared state. Highest metadata precedence. |
| `DATA-CONTENT-CREDIT-001` | `ContentCredit`; replaceable provider-derived credit | Relates a ContentRecord to a credited display identity, role, provider identifier, and provenance. It may represent cast, creators, authors, artists, narrators, or similar credits. It never automatically creates, matches, or merges with a private `PersonReference`. |

### Library and organization

| Data ID | Entity and ownership | Relationships and invariants |
|---|---|---|
| `DATA-LIBRARY-ITEM-001` | `LibraryItem`; canonical personal aggregate root | References one ContentRecord. Owns visibility and recovery generation, not list placement, progress, rating, playback, Planner, or Logbook history. Multiple items for one content require an intentional edition/release/instance reason. |
| `DATA-PILE-ENTRY-001` | `PileEntry`; canonical placement | At most one active PileEntry per LibraryItem. Pile is an undeletable system inbox. Removing PileEntry never deletes the item. |
| `DATA-LIST-GROUP-001` | `ListGroup`; canonical organization | Owns ordered list references only. Archive/trash never cascades into LibraryItems. |
| `DATA-LIST-001` | `DowntimeList`; canonical organization | Kind is Todo, Collection, or Smart. Owns list presentation and manual-entry completion policy. Smart Lists own a rule, not materialized membership. Pile presentation is fixed system configuration over `PileEntry`, never a second `DowntimeList` or competing canonical membership owner. |
| `DATA-LIST-ENTRY-001` | `ListEntry`; canonical placement | Joins one Todo/Collection list to one LibraryItem. Active uniqueness is list plus item. Completion/hide state is independent from LibraryItem tracking state. Smart List results are derived and own no `ListEntry` completion state. |
| `DATA-SMART-RULE-001` | `SmartListRule`; canonical query definition | Versioned expression over declared searchable fields. Evaluation is derived and deterministic. Invalid rules remain inspectable and disabled rather than being deleted. |
| `DATA-TAG-001` | `Tag`; canonical reusable label | Stable ID and normalized comparison key; display name remains user-authored. Item association is a set operation with operation provenance. |
| `DATA-CATEGORY-001` | `CategoryDefinition`; built-in or canonical custom definition | Stable kind, title, symbol, artwork shape, default tracking, assigned fields, and feature visibility. Disabling hides entry points and never deletes items. |
| `DATA-FIELD-DEF-001` | `CustomFieldDefinition`; canonical typed schema | V1 type is exactly text, number, date, link, checkbox, single select, or multi select, with validation, stable option identities, category assignments, and lifecycle. Formula and currency fields are deferred; Planner money is a separate typed domain. Retirement requires value migration, retention, or previewed deletion. |
| `DATA-FIELD-VALUE-001` | `CustomFieldValue`; canonical personal value | Belongs to definition and typed target. Invalid-after-schema-change values are quarantined and repairable, not silently coerced. |
| `DATA-PERSON-REFERENCE-001` | `PersonReference`; canonical private contextual name | A local user-authored name is sufficient. It is never an account, social profile, household member, or content credit, and it may be edited or archived without rewriting historical contexts. |
| `DATA-PERSON-CONTEXT-001` | `PersonContext`; canonical typed relationship | Joins one PersonReference to exactly one supported target such as a LibraryItem, TrackingSession, or LogEvent with a closed role including Recommended By, Watched With, Played With, Read With, Listened With, Borrowed From, or Gift From. The relationship shares through private iCloud only when sync is enabled and is excluded from V1 list packages. |
| `DATA-CONTACT-LINK-001` | `ContactLink`; device-local optional convenience | Maps a PersonReference to a permission-gated Contacts identifier on one device. It is never required for name-only use and is excluded from CloudKit, provider adapters, list packages, export, and backup. Denial or contact removal preserves the PersonReference. |

### Tracking, ratings, and history

| Data ID | Entity and ownership | Relationships and invariants |
|---|---|---|
| `DATA-TRACK-CONFIG-001` | `TrackingConfiguration`; canonical policy | Belongs to LibraryItem/category default and chooses Just Enjoying, Quick Log, Simple Counter, Journal, or Checklist plus units/options. |
| `DATA-TRACK-SESSION-001` | `TrackingSession`; canonical repeatable occurrence | Belongs to LibraryItem and carries a lifecycle base revision/generation plus the canonical progress-projection revision/digest basis. At most one current session—active or paused—exists per item; pausing preserves that exclusive current claim and a second Start fails. Concurrent offline starts against the same current-session claim preserve both attempts as evidence, project at most one deterministic provisional current session, and open an explicit repair conflict; they never silently keep two current sessions or discard one attempt. Rewatch/reread/replay/relisten creates a new session. Ended sessions are not reopened by mutation; resume-after-end creates a successor. |
| `DATA-TRACK-LIFECYCLE-EVENT-001` | `SessionLifecycleEvent`; canonical append-only lifecycle fact | Belongs to one TrackingSession and records a closed event kind, from/to states, base and resulting session-lifecycle revisions, progress revision/digest basis, `occurredAt`, `recordedAt`, and explicit source. Its strongly typed event ID uses the originating command UUID as its raw value in the lifecycle-event ID namespace, so exact replay cannot append a second transition. Pause, Resume, and Cancel Empty use separate commands, produce only their matching lifecycle event, and never produce a LogEvent. Empty cancellation retains the cancelled occurrence while releasing the active-or-paused current-session claim. |
| `DATA-PROGRESS-EVENT-001` | `ProgressEvent`; canonical append-only event | Belongs to session and is exactly one of: a signed raw delta with unit/configuration version, or an asserted/corrected value with its base projection revision/digest. Both forms carry effective time, recorded time, source, and idempotency key. Compatible deltas commute by deterministic fold; concurrent assertions or lifecycle-dependent fills never silently last-write-win. Projection may be rebuilt. |
| `DATA-CHECKPOINT-001` | `Checkpoint`; canonical or provider-derived sequence definition | Belongs to LibraryItem/content unit and optional parent. Stable logical key survives provider reorder. Position is not identity. |
| `DATA-CHECKPOINT-COMPLETION-001` | `CheckpointCompletion`; canonical checkpoint/episode occurrence, skip, and reversal event | Belongs to one checkpoint; TrackingSession is optional. Sessionless events are required for direct TV actions and imported episode history and still derive their LibraryItem/show scope through the checkpoint. Repeats use distinct occurrence IDs; unwatch/reversal identifies the exact prior occurrence. Range actions expand into explicit events with one parent operation ID. |
| `DATA-JOURNAL-ENTRY-001` | `JournalEntry`; canonical authored history | Belongs to tracking session, with effective/recorded times and correction lineage. Deletion uses a tombstone or compensating event. |
| `DATA-LOG-EVENT-001` | `LogEvent`; canonical semantic history | References at least one valid subject: LibraryItem, PlannerEntry, or PodcastEpisode, and may also reference a session/checkpoint. Its closed `LogOccurrence` is either a legacy/exact `instant(Instant)` or a user-selected `localDate(LocalDate, selectedIn: TimeZoneID)`; `recordedAt` remains a separate exact Instant. A date-only occurrence never acquires a fabricated midnight or noon. LibraryItem is optional for an independent Planner occurrence. A stable child idempotency key produces at most one LogEvent; one parent range, season, or import operation may own many distinct child LogEvents without duplicates. Removal and restore are linked generations: restore inverts the exact active removal without creating another occurrence. Before a referenced live subject is compact-purged, each surviving event seals or reuses an explicit privacy-minimized `TombstonedSubjectSnapshot` (stable subject ID/kind, safe historical display label/category/artwork reference policy, snapshot digest, and purge generation). That snapshot is history evidence, cannot resolve as an active entity, and cannot resurrect the subject. Authored annotations are `PrivateNote`, not an embedded second note owner. |
| `DATA-RATING-EVENT-001` | `RatingEvent`; canonical rating history | Has exactly one closed typed target: LibraryItem, TrackingSession, or LogEvent. Raw value/scale and normalized value, source, effective time, and cleared state are retained. Current rating is a projection; provider disagreement never destroys either value. |
| `DATA-NOTE-001` | `PrivateNote`; canonical authored text | Has exactly one closed typed target: LibraryItem, TrackingSession, Checkpoint (the canonical TV-episode/content-unit target), PodcastEpisode, or LogEvent; may own attachments and correction lineage. Removal uses tombstone/compensation. The private record has no social publication model, is never sent to a provider, and is excluded from V1 list packages. |

`LocalDate` is a validated proleptic-Gregorian year/month/day value, not a
Foundation `Date`. `TimeZoneID` is a validated timezone identifier retained as
selection provenance. New interactive Quick Logs use
`LogOccurrence.localDate`; `LogOccurrence.instant` remains valid for existing
timestamped history, imports that truly contain an instant, and exact legacy
operation replay. Logbook section membership derives directly from the stored
`LocalDate` for a date-only occurrence and derives a local date from the query
timezone for an instant occurrence. Within a mixed section, instant entries may
be time-ordered only relative to other instants; date-only entries use a stable
recorded-time and event-ID presentation order and never imply an occurrence
time they do not own.

For an empty version-one progress projection, the canonical digest input is the
exact UTF-8 byte sequence `com.downtimed.progress-projection/v1`, one line-feed,
then `{"events":[]}`, with no trailing line-feed. SHA-256 over those bytes must
equal
`b507ed3e2ff8baf0142fb25591bbfbefb92e0215b8d7904d31aa85862dc68ea9`.
This is a locked cross-process and cross-device fixture, not an encoder-dependent
description.

### Podcast Player

| Data ID | Entity and ownership | Relationships and invariants |
|---|---|---|
| `DATA-PODCAST-SHOW-001` | `PodcastShow`; canonical RSS/catalog identity plus replaceable metadata | Specializes a ContentRecord. Feed redirects add aliases; they do not silently create another show. |
| `DATA-PODCAST-EPISODE-001` | `PodcastEpisode`; canonical episode identity plus replaceable metadata | Child of PodcastShow and ContentRecord. Identity considers feed, GUID, enclosure, publication data, and explicit duplicate decisions. `PodcastSupplementalSnapshot` and `TranscriptReference` are replaceable child values under this owner, not durable aggregate roots. Feed-provided transcript links/content retain source, language, format, fetched-at, cache/license/retention policy, and availability; absence is explicit and never fabricated. Cached remote transcript bytes may be evicted without changing episode identity or authored notes. |
| `DATA-PODCAST-SUBSCRIPTION-001` | `PodcastSubscription`; canonical personal policy | One active subscription per show, with series/queue/download/per-show overrides. A private feed stores only a synced opaque feed identity/credential-required intent; each device owns its Keychain binding and may rebind verified credentials to that existing subscription without creating another show. Unfollow preserves episodes, playback, and logs. |
| `DATA-QUEUE-ENTRY-001` | `QueueEntry`; canonical ordered personal state | References episode and optional playlist. Up Next order uses stable ranks plus conflict repair. Played, skipped, and archived are dispositions, not download states. |
| `DATA-PLAYBACK-STATE-001` | `PlaybackState`; canonical resumable personal state | Episode position, duration basis, played marker, speed override, last route-neutral update. Position never implies a local audio file exists. |
| `DATA-DOWNLOAD-ASSET-001` | `DownloadAsset`; device-local | Episode plus device, file URL/bookmark, bytes, checksum, state, retry, and access time. Excluded from CloudKit/export; policy may recreate it. |
| `DATA-PLAYLIST-001` | `Playlist`; canonical personal organization | Owns ordered QueueEntries, not episodes. Deleting a playlist does not delete episodes, playback, or downloads. |

### Planner and attachments

| Data ID | Entity and ownership | Relationships and invariants |
|---|---|---|
| `DATA-PLANNER-ENTRY-001` | `PlannerEntry`; canonical task/note/event/release/deadline shell | Optional LibraryItem/ContentRecord link and optional parent PlannerEntry restricted to an event owner (for event tasks). Parent removal never cascades; child tasks require explicit detach/move/trash handling. Date semantics distinguish instant, local date, floating date, range, and timezone. Lifecycle is kind-specific. Closed recurrence children are `RecurrenceDefinition` (lineage identity and calendar/time-zone policy), versioned `RecurrenceGeneration` (bounded effective range/rule), `RecurrenceOverride`, and `OccurrenceIdentityCarryover`; a split supersedes old future generation coverage while preserving lineage-stable occurrence IDs/reminder/log references. `PlannerEnrichmentSnapshot` is a replaceable provenance-bearing map/weather child value under this owner, expires by provider policy, and never overwrites authored location/date. |
| `DATA-REMINDER-001` | `Reminder`; canonical intent plus replaceable system scheduling receipt | Belongs to PlannerEntry. Denied permission preserves reminder intent and exposes recovery. System notification identifier is not domain identity. |
| `DATA-TRIP-001` | `Trip`; canonical Planner specialization | Owns date range and ordered itinerary references. Cancelling or archiving does not delete history or attachments. |
| `DATA-ITINERARY-001` | `ItineraryItem`; canonical trip child | Location/time/notes plus optional content link. Order is mutable, identity stable. |
| `DATA-BUDGET-001` | `BudgetScenario`; canonical named/versioned trip planning scenario | A Trip may own several scenarios for comparison. Each scenario has a stable ID, user-authored name, version, optional per-currency limits, an explicit warning-threshold basis-points policy, and display order. There is no single implicit active scenario and no automatic currency conversion without an explicit dated provider snapshot and user confirmation. Warning status is a derived per-currency projection and discloses excluded/unknown expenses. |
| `DATA-EXPENSE-001` | `Expense`; canonical trip record | Belongs to one Trip and may be allocated to exactly one BudgetScenario from that Trip. Scenario removal requires an explicit move/detach/trash choice and never silently deletes expenses. Amount, ISO currency, one-time/per-day/per-person policy, person count, projected/actual kind, applicable date/range, payment method, category, itinerary link, note, and attachments remain expense-owned. Sharing an expense across scenarios requires explicit duplication with provenance, not an implicit many-to-many link. |
| `DATA-ATTACHMENT-001` | `Attachment`; canonical authored asset metadata and protected bytes | Has exactly one closed typed target: DowntimeList/ListGroup cover, PlannerEntry, ItineraryItem, Expense, PrivateNote, or JournalEntry. It retains content hash, size, protection class, and sync/backup inclusion policy. Replaceable provider/weather/artwork caches are not attachments. |

### Import, sync, and settings

| Data ID | Entity and ownership | Relationships and invariants |
|---|---|---|
| `DATA-IMPORT-ARTIFACT-001` | `ImportArtifact`; canonical evidence | Immutable policy-safe source bytes, original/source-safe checksums, source, received time, parser version, protection, redaction manifest, and retention/backup policy. A supported TV Time source with no reusable secret is preserved byte-for-byte; if a future schema carries credentials, partition policy takes precedence. A credential-bearing source is partitioned before claim: reusable secrets exist only as temporary Keychain references, while the artifact stores opaque claims and nonsecret structure. |
| `DATA-IMPORT-SESSION-001` | `ImportSession`; canonical work ledger | References artifact/adapter version and owns account namespace, store binding ID/generation, state revision, monotonic cancellation generation, counts, cursor, decisions, prepared/publication digest, commit generation, rollback status, and only an opaque device-binding-required receipt state. Every parser, matcher, preparer, credential repair, and publisher captures and rechecks the same cancellation generation before reading a page, checkpointing, claiming a credential, or entering atomic publication; cancellation is legal from every state before publication and fences stale workers. `needsCredentialRepair` pauses only credential-dependent rows. A repair may bind newly supplied credentials only after the safe artifact digest, adapter/source-schema versions, account namespace, store binding/generation, session ID, affected row IDs, state revision, and cancellation generation match exactly; it reuses the session and preserves every noncredential row/decision/count. Raw Keychain references remain solely in `DeviceState.CredentialBinding`. Same safe artifact plus adapter version is repeat-safe within one account/store binding generation. |
| `DATA-IMPORT-ROW-001` | `ImportRow`; canonical staging record | Source row identity, raw hash, normalized fields, match state, error, decision, and resulting IDs. Invalid/unmatched rows remain reviewable. |
| `DATA-IMPORT-MUTATION-001` | `ImportMutation`; canonical reversible change ledger | Before/after or created-ID receipt for every committed row, including owner kind, originating semantic event IDs, and destination-intent lineage. Rollback only reverses mutations still attributable to that import and never overwrites later user edits; each reversal appends the owning aggregate's typed compensating event or a generation-fenced tombstone and creates corresponding private-cloud/provider intents in the same transaction. It never silently restores a before-image behind the event/outbox model. |
| `DATA-LIST-PACKAGE-001` | `ListPackage`; versioned portable transfer artifact | Contains schema/version, list name/description/kind, order, provider identifiers, and safe manual metadata sufficient to create an independent recipient-owned copy. Import reuses exact matches and reviews probable duplicates. It carries no synchronization identity or later update channel and V1 excludes private notes, ratings, history, progress, companions, Contacts links, and attachments. |
| `DATA-EXTERNAL-ACCOUNT-001` | `ExternalAccount`; canonical synced adapter intent, credentials externalized | Stable provider plus verified nonsecret provider-subject digest, desired connected/disconnected intent, granted scope, mapping policy, state generation, credential-cancellation generation, and last verified success. A matching synced intent is relinked on a new device; OAuth never creates a duplicate account merely because this device lacks a token. OAuth/private-feed tokens and Keychain references live only in per-device `DeviceState.CredentialBinding`, never in this entity, CloudKit, logs, or exports. Provider execution is additionally fenced by one device-operational elected-sync lease at a time; election is not canonical account meaning and is excluded from backup/export. |
| `DATA-SYNC-CURSOR-001` | `SyncCursor`; canonical non-CloudKit adapter checkpoint | Provider/account/resource plus opaque pagination/change cursor and last verified time. Advance only after transaction and verification succeed; comparison bases belong to ProviderShadow. `CKSyncEngine` state is not stored here. |
| `DATA-SYNC-OPERATION-001` | `SyncOperation`; canonical operation journal | Target, direction, phase, counts, retry, error category, timestamps, and source operation IDs. It may be absent for a never-attempted pending OutboxEntry. Attaching an exact acceptance receipt and advancing to `acceptedAwaitingVerification`, and attaching exact verified shadow evidence and advancing to `verified`, are each one local transaction so backup projection cannot observe a manufactured phase-only success. A private-iCloud re-enable plan persists `reconciliationRequired`, intent generation, barrier-paused intent set, exact verified/excluded/promoted/unresolved dispositions, and reconciled event high-water until an exclusive-fence completion receipt proves no later candidate remains. Promoted outbox entries become runnable only in that completion transaction; ordinary replication cannot run through the barrier. Raw sensitive payloads have bounded retention. |
| `DATA-SYNC-CONFLICT-001` | `SyncConflict`; canonical repair record | Target/field, local/base/remote values and provenance, conflict kind, status, resolution, created/resolved times. Resolution is audited and reversible where safe. |
| `DATA-OUTBOX-ENTRY-001` | `OutboxEntry`; canonical durable delivery intent | Created in the same local transaction as domain mutation. Stable semantic operation/idempotency key, target adapter/control zone, payload reference/digest, dependencies, base revision, expected account/aggregate/tombstone control epochs (including explicit `unknownNeedsHydration`), attempt, lease, state, account namespace, store binding ID/generation, destination/cloud write generation, and stable pending-or-active origin device registration ID/generation. The server transition receipt key additionally scopes the semantic ID by exact account-control namespace, zone, store binding ID/generation, and cloud generation, so a restored generation cannot collide with an old accepted receipt. Offline creation never requires network registration; delivery first adopts an already-accepted immutable receipt without needing current payload/key/epoch, then—only if absent—promotes/revalidates that exact origin, resolves unknown epochs without guessing, signs the full immutable write envelope, and CASes every epoch plus origin registry authorization atomically with the content save/receipt. Unknown, retired, stale-epoch, or missing scope/binding/origin metadata fails closed rather than using a current global default. |
| `DATA-TOMBSTONE-001` | `Tombstone`; canonical deletion/restore generation | Target identity/type, explicit `softTrashRecoverable` / `purgeRequestedBarrier` / `compactAntiResurrectionBarrier` state, generation, trusted deletion time, retention deadline, source, prior-parent recovery hints, privacy-minimized deletion verification state, optional restored-by operation, and the minimum barrier fields retained after payload purge. If retained LogEvents referenced the purged subject, the compact transition also authenticates the exact set/digest of their explicit `TombstonedSubjectSnapshot` values before live subject bytes are removed; those snapshots belong to history and confer no restore authority. Per-device registration IDs/generations, ACK vectors, proof keys, and retirement dispositions remain in the device/control ledger and are never embedded in this canonical owner or portable serialization. Soft Trash syncs recoverable payload and never masquerades as a remote record delete. |
| `DATA-DEVICE-STATE-001` | `DeviceState`; device-local operational state | Opaque private-cloud/store binding generation, hydration state, protected-data availability, last tokens, local schema, background capability, scene presentation owners, and quarantined-store reference. Closed child ledgers include `CredentialBinding` (ExternalAccount/subscription/import row, opaque Keychain references, attempt/claim/relink state, cancellation generation, expiry), a fenced `ProviderSyncElection` lease (ExternalAccount, random registered-device generation, lease epoch/expiry), one `ProviderStaging` owner (attempt-owned bounded normalized provider pages plus signed-preview reference and claim/cleanup state), and the protected `NeverCloudBoundRegistrationGenesisProof` lineage. Only after `DEC-SYSTEM-EXTENSIONS-001` approval may it also own a device-local App Group share-capture ledger whose closed states are `prepared`, `claimed`, `committed`, `cancelled`, and `expired`. The genesis proof is created only in the atomic coordinator transaction for a genuinely new local-only store after proving no prior cloud/registration lineage; its exact consumption receipt is permanent and it is revoked before binding, registration, restore, seed, or generation replacement. Current absence can never recreate it, and it is excluded from export/backup/restore. `ProviderStaging` is the sole Trakt staging owner; there is no separate `TraktStaging` store or alias with independent lifetime. Scene, election, credential, and any approved App Group owner never become canonical or syncable. Crash recovery can claim or clean staging without syncing references. It contains no person profile or reusable secret. |
| `DATA-CLOUD-PULL-STAGING-001` | `CloudPullStaging` and unresolved `RelationshipRepairQuarantine`; device-local operational closed ledger | Exact account/store/cloud/resource binding, prior persisted opaque `CKSyncEngine.State.Serialization` revision/digest, immutable fetched-event chain and bytes, deferred state-update serialization/digest when delivered, attempt digest, fenced owner/lease, repair strategy cursor/evidence, invalid dependent-set snapshot, signed-review revision, task/reservation references, and state. Event handling atomically hands ownership to a deterministic repair task; parent staging plus the augmented attempt digest/checkpoint changes in one fenced transaction. Crash adopts the exact owner/checkpoint. Stale/account-changed work returns to a reviewable superseded state or bounded quarantine—never ownerless `retryRequested`. Cleanup is reference-counted and allowed only after the matching merge/state receipt or reviewed evidence publication; account/store replacement quarantines rather than transplants it. It is excluded from sync, portable export, and ordinary backup because the prior engine serialization remains the restart checkpoint while it is the sole evidence owner. |
| `DATA-RELATIONSHIP-QUARANTINE-001` | `RelationshipQuarantineEvidence`; canonical-local immutable reviewed evidence | Created atomically when a reviewed invalid-dependent-set resolution durably dispositions the exact fetched-event chain before a later `CKSyncEngine` state update may be persisted. Owns every exact invalid record byte payload/digest/revision/server fence/dependency edge, source account/store/cloud/resource hash, prior engine-state digest, fetched-event-chain digest, reason, repair evidence, signed review/operation receipt, and retention state. It is not re-merged automatically or represented as a canonical delete. It survives lossless backup/restore and explicit diagnostic export until an explicit reviewed repair/delete action; portable human-readable export discloses/redacts it by policy. It contains no reusable credential, device proof, ACK vector, or CloudKit authority. Transient fetched-event staging may be cleaned only after this durable owner and the matching state receipt commit. |
| `DATA-DEVICE-REGISTRATION-001` | Privacy-minimal control plane: server `ServerDeviceRegistrationRecord`; protected local registration overlay plus activation/rotation/retirement operation/verifier-plan ledger; `ControlEpoch`, immutable `AckSnapshot`, `ControlAckIntent`/task and `ControlAcknowledgement`, exact ACK/retirement/not-required disposition, `ControlTransitionReceiptRecord`, erase coordinator lease/renewal, and deletion-batch/checkpoint receipt | The server record contains only random installation/account ID, monotonic generation, server `pendingAdmission`/`active`/`retired` lifecycle, immutable nonsecret verifier, server fences/times, and allowlisted acknowledgement fields. The protected local overlay alone owns `pendingLocal`, `active`, `retirementPending`, `retired`, and signing-blocked `activeRegistrationKeyLost`, verifier-plan revision, operation/receipt lineage, and an opaque reference to its nonexportable private key. Local states/handles are never serialized or uploaded; server state remains active during local key-loss/retirement-pending until authenticated retirement. Accepted activation/rotation receipts are queried before key creation/replacement and remain adoptable without an active content binding. Unaccepted verifier plans may be abandoned only after complete receipt absence; accepted missing-key state can only enter reviewed retirement/re-registration or resolved recovery, never same-generation replacement. Rotation acceptance verifies old/recovery authority plus possession of the exact new key. AckSnapshot binds exact namespace, proven zone, account/store/cloud/deletion scope, policy, target/fence, and active ID/generation/verifier set. ACK signs that full binding and stores separate server acceptance metadata; exact retirement can satisfy ACK without local key material. ControlEpoch/transition receipts own CAS admission/response-loss adoption. Erase lease owns random nonce/fencing token/server expiry and nonsecret verifier for an operation-held nonexportable key; establishment proves possession before atomic publication, while accepted lost-key state can only poll terminal outcome or enter a fresh takeover. No device name/list, title, history, profile, address, content, private proof, opaque key handle, local lifecycle state, or reusable credential enters the server payload. Receipt collision fails closed. Target/transition/lease/registration-operation receipts and key-cleanup lineage remain until every required reconciliation plus disclosed offline/recovery horizon; GC is fenced. All records/tasks/epochs/vectors/keys are excluded from adapters, canonical tombstones, portable/ordinary content backup/export, and replacement-store projection rebuild. |
| `DATA-BACKGROUND-TASK-001` | `BackgroundTask`; device-local resumable execution state | Kind, idempotency key, constraints, cursor, attempts, next run, and safe error. `protectedDataUnavailable` is a deferral state, not an attempt, empty-store result, or terminal error; it permits no canonical read, credential use, checkpoint, or success count until the protected store becomes available. Domain facts stay in their owning entities. |
| `DATA-RECOVERY-POINT-001` | `RecoveryPoint`; device-local verified external recovery ledger | Names an artifact digest and exactly one capability: `losslessRestorable`, `interoperableLossyImport`, or `diagnosticOnly`; also records format/protection declaration, privacy-preserving source account-namespace hash, source store-binding digest/generation, destination bookmark or safe availability receipt, full-source manifest/count digest, exact counts, verification time, retention/survival scope, and current availability/decryptability/compatibility/count-reconciliation status. It contains no unlock material or reusable secret and distinguishes a file inside an erase scope from one that survives it. Only a currently reopened, integrity-authenticated, decryptable, supported-schema, relationship-valid, full-count-reconciled `losslessRestorable` point covering the complete selected source can satisfy a strict erase recovery gate; portable lossy exports and diagnostic bundles never qualify. |
| `DATA-STORE-OPERATION-001` | `StoreOperationReservation`; protected device-level coordinator outside the replaceable app store | Binds export, backup, restore, and erase operation ID/digest to account/source/target bindings, preview, artifacts, checkpoints, exact terminal receipt, recovery-confirmation revision, and cleanup state. Initiator-owned erase variant adopts the source write-admission freeze, immutable local inventory/request receipt, exact cloud generation, complete local registration history/key handles, AckSnapshot, authoritative inventory/reconfirmation, manifest, recovery hold, and initial server lease. Its bounded-device-recovery child owns the immutable policy version/horizon, encrypted artifact ID/path bookmark/bytes/content and source-count digest, nonexportable quarantine-key handle, current verification receipt, recovery/export publication receipts, deterministic recovery target plan with every claimed/unclaimed target revision, revoked builder fence, prepared cleanup, current-absence verification and cleanup receipt, explicit purge authorization, missing/corrupt damage-and-absence disposition, and recovered-target provenance. It creates and re-verifies the artifact before reset, cleans ordinary children first, and closes the final child only by exact purge or truthful damage receipt. Takeover-owned variant intentionally has no lost initiator freeze/key/manifest; it owns the authenticated already-published barrier/transition, AckSnapshot/dispositions, current server lease and operation-held nonexportable lease key, adopted batch/checkpoint receipts, fresh authoritative remaining inventory/manifest, the durable no-change `PostTakeoverCASValidationReceipt` binding accepted takeover fence/owner/token/lease, bound preview/recovery choice, and progress/remaining/complete-target digests, any signed choice-specific reconfirmation receipt that becomes the new validation basis, atomically installed manifest/runnable continuation task, and terminal receipt. Restore variant owns the permanent source-genesis-proof disposition/consumption receipt, unadopted target registration reservation, binding-switch attachment, and rollback cleanup; rollback never reactivates a consumed proof and unbound targets never inherit or mint one. Device-local worker leases fence local mutation; server erase lease/fencing token plus key proof fences every cloud batch/checkpoint/terminal transition. Temporary registration/coordinator keys are scoped and verify deleted at their exact authority-terminal outcome. A bounded quarantine key instead survives `recoveredToLocalOnlyByExplicitChoice` and any composite terminal outcome with that device substate; only exact artifact purge or truthful damage/absence receipt deletes it. Composite substates distinguish pending, both-scopes verified, `deviceErasedCloudRetained`, `recoveredToLocalOnlyByExplicitChoice`, `cloudErasedDeviceRecoveredLocalOnly`, and recovery-plus-cloud-cancel; only exact selected-scope verification may be called committed. Terminal states are exclusive, preserve sibling-scope holds and retained recovery artifacts, and replay exact receipts. This reservation is excluded from CloudKit, portable export, ordinary content backup, and replacement-store projection rebuild. |
| `DATA-APP-SETTINGS-001` | `AppSettings`; canonical personal preferences | Category, tab, tracking, Player, Planner, notification, privacy, and system-index policies, including a conservative Spotlight persisted-field ceiling that is safe independent of whether the device later locks. Hiding a feature never deletes its data; tightening the ceiling invalidates and rebuilds persisted system-index entries before broader data can appear. |
| `DATA-THEME-PAIR-001` | `ThemePair`; canonical appearance preference | Selected light and dark themes; system appearance chooses the active member. No force-light or force-dark product mode. |

## Entity relationship model

```mermaid
erDiagram
  CONTENT_RECORD ||--o{ CONTENT_RELATION : source_of
  CONTENT_RECORD ||--o{ CONTENT_RELATION : destination_of
  CONTENT_RECORD ||--o{ EXTERNAL_IDENTIFIER : identifies
  CONTENT_RECORD ||--o{ PROVIDER_SNAPSHOT : proposes
  CONTENT_RECORD ||--o{ PROVIDER_SHADOW : compares
  CONTENT_RECORD ||--o{ USER_OVERRIDE : overrides
  CONTENT_RECORD ||--o{ CONTENT_CREDIT : credits
  CONTENT_RECORD ||--o{ LIBRARY_ITEM : represented_by
  CONTENT_RECORD ||--o| PODCAST_SHOW : may_specialize
  CONTENT_RECORD ||--o| PODCAST_EPISODE : may_specialize

  LIBRARY_ITEM ||--o| PILE_ENTRY : may_have
  LIBRARY_ITEM ||--o{ LIST_ENTRY : placed_in
  LIST_GROUP o|--o{ DOWNTIME_LIST : optionally_contains
  DOWNTIME_LIST ||--o{ LIST_ENTRY : owns
  DOWNTIME_LIST ||--o| SMART_LIST_RULE : evaluates
  LIBRARY_ITEM }o--o{ TAG : labeled_by
  CATEGORY_DEFINITION ||--o{ LIBRARY_ITEM : classifies
  CUSTOM_FIELD_DEFINITION ||--o{ CUSTOM_FIELD_VALUE : defines
  PERSON_REFERENCE ||--o{ PERSON_CONTEXT : participates_in
  PERSON_REFERENCE ||--o{ CONTACT_LINK : optionally_links_on_device

  LIBRARY_ITEM ||--o{ TRACKING_CONFIGURATION : versions
  TRACKING_CONFIGURATION ||--o{ TRACKING_SESSION : configures
  LIBRARY_ITEM ||--o{ TRACKING_SESSION : tracks
  TRACKING_SESSION ||--o{ PROGRESS_EVENT : records
  TRACKING_SESSION ||--o{ JOURNAL_ENTRY : journals
  LIBRARY_ITEM ||--o{ CHECKPOINT : defines
  CHECKPOINT ||--o{ CHECKPOINT_COMPLETION : completed_by
  TRACKING_SESSION o|--o{ CHECKPOINT_COMPLETION : optionally_scopes
  LIBRARY_ITEM o|--o{ LOG_EVENT : optionally_remembers
  TRACKING_SESSION o|--o{ LOG_EVENT : optionally_sources

  PODCAST_SHOW ||--o{ PODCAST_EPISODE : publishes
  PODCAST_SHOW ||--o| PODCAST_SUBSCRIPTION : followed_by
  PODCAST_EPISODE ||--o{ QUEUE_ENTRY : queued_as
  PODCAST_EPISODE ||--o| PLAYBACK_STATE : resumes
  PODCAST_EPISODE ||--o{ DOWNLOAD_ASSET : stored_on_device
  PODCAST_EPISODE o|--o{ LOG_EVENT : optionally_sources
  PLAYLIST o|--o{ QUEUE_ENTRY : optionally_orders

  PLANNER_ENTRY ||--o{ REMINDER : schedules
  PLANNER_ENTRY o|--o{ PLANNER_ENTRY : optionally_owns_tasks
  PLANNER_ENTRY ||--o| TRIP : may_specialize
  PLANNER_ENTRY o|--o{ LOG_EVENT : optionally_sources
  TRIP ||--o{ ITINERARY_ITEM : contains
  TRIP ||--o{ BUDGET_SCENARIO : compares
  TRIP ||--o{ EXPENSE : records
  BUDGET_SCENARIO o|--o{ EXPENSE : optionally_allocates
  LIBRARY_ITEM o|--o{ PLANNER_ENTRY : optionally_links

  IMPORT_ARTIFACT ||--o{ IMPORT_SESSION : parsed_by
  IMPORT_SESSION ||--o{ IMPORT_ROW : stages
  IMPORT_SESSION ||--o{ IMPORT_MUTATION : commits
  EXTERNAL_ACCOUNT ||--o{ SYNC_CURSOR : checkpoints
  EXTERNAL_ACCOUNT ||--o{ PROVIDER_SHADOW : verifies
  EXTERNAL_ACCOUNT ||--o{ SYNC_OPERATION : runs
  OUTBOX_ENTRY o|--o{ SYNC_OPERATION : may_be_attempted_by
  SYNC_OPERATION o|--o{ SYNC_CONFLICT : may_raise
  TARGET_REFERENCE ||--o{ TOMBSTONE : identifies
  TARGET_REFERENCE ||--o{ SYNC_CONFLICT : identifies
  TARGET_REFERENCE ||--o{ RATING_EVENT : rates
  TARGET_REFERENCE ||--o{ PRIVATE_NOTE : annotates
  TARGET_REFERENCE ||--o{ ATTACHMENT : owns
  TARGET_REFERENCE ||--o{ CUSTOM_FIELD_VALUE : targets
  TARGET_REFERENCE ||--o{ PERSON_CONTEXT : contextualizes
  DEVICE_STATE ||--o{ RECOVERY_POINT : verifies
  DEVICE_STATE ||--o{ STORE_OPERATION_RESERVATION : coordinates
  DEVICE_REGISTRATION ||--o{ CONTROL_ACKNOWLEDGEMENT : produces
```

Polymorphic targets such as ratings, private notes, attachments, field values,
tombstones, and conflict records use a closed domain `TargetReference` value
object rather than unchecked string target names. Each `RatingEvent`,
`PrivateNote`, and `Attachment` requires exactly one target reference whose
entity kind is valid for that owner; it cannot simultaneously belong to every
possible target type. The implementation may split this diagram into bounded
store models, but it must preserve these ownership boundaries.

## Domain invariants

1. A durable domain record has a stable local ID before network work begins.
2. No domain record is owned by a household, account role, synchronized
   participant, or shared space. Private PersonReferences remain contextual
   records, never identities or ownership principals.
3. Content metadata, LibraryItem state, placement, sessions, playback, Planner,
   and history have separate owners and cannot cascade across boundaries by
   implication.
4. One LibraryItem has at most one current TrackingSession—active or paused—and
   any number of ended sessions.
5. Repeats append sessions/events; they never overwrite a prior occurrence.
6. One semantic child occurrence emits at most one LogEvent for its stable child
   idempotency key. A parent range, season, or import operation may own many
   distinct child LogEvents without duplicating any child.
7. Partial completion preserves the current value unless the person explicitly
   chooses fill-and-finish.
8. Manual/user-authored values outrank replaceable provider snapshots.
9. Private notes, reviews, and companion contexts have no social or provider
   publication path; attachment delivery follows the same private ownership
   boundary.
10. Effective, recorded, and modified times remain distinct; date-only,
   floating, ranged, and timezone-bound values are not interchangeable.
11. Removing a placement, archive, Trash, event removal, download deletion,
    provider removal, and account-wide deletion are different operations.
12. Smart List membership and Logbook/Stats are rebuildable projections, not
    canonical membership or history stores. Per-window navigation, selection,
    search, scroll, inspector, and draft state is likewise scene-scoped and
    noncanonical; it can never fork the repository or recreate a stale entity.
13. Outbox intent commits atomically with its local mutation—including each
    import-rollback compensation/tombstone—and is safe to retry after
    termination. Local success and normal completion never depend on delivery
    or on every registered device acknowledging the mutation.
14. A pull cursor advances only after normalized remote facts, local semantic
    events/projections, and the pull-side ProviderShadow are durable together.
    A push-side ProviderShadow and outbox acknowledgement advance only after
    provider acceptance is independently verified; pull and push receipts are
    not conflated.
15. Remote/provider deletion cannot silently hard-delete canonical local data.
16. Tombstones and restore generations prevent older devices from resurrecting
    deleted records.
17. Import commit is staged, count-reconciled, resumable, and rollback-aware.
    A monotonic cancellation generation fences every prepublication worker and
    checkpoint. Rollback cannot overwrite later edits and uses per-owner
    compensating events/tombstones with destination intents, never a silent
    before-image rewrite.
18. ExternalAccount stores synced nonsecret connection intent while OAuth and
    private-feed credentials stay in per-device Keychain bindings. A device
    relinks an existing intent/subscription instead of duplicating it, and one
    credential-capable device-operational election lease runs a provider sync at
    a time. Device-local audio also stays outside CloudKit and portable export.
19. Unknown, corrupt, or relationship-incomplete data is quarantined with
    export/repair evidence; it is never silently discarded or plausibly filled.
    Purging a subject referenced by surviving LogEvents first seals the exact
    privacy-minimized tombstoned-subject snapshots needed to keep those events
    intelligible without retaining or resurrecting the live subject.
20. Session start, lifecycle, absolute progress, fill-and-finish, and terminal
    commands carry the aggregate/projection base they were confirmed against.
    Compatible raw deltas may commute; asserted values and incompatible
    lifecycle transitions conflict without losing either attempt.
21. Purge, erase, and only explicitly declared destructive control targets
    snapshot exactly the active random device registration generations at their
    authenticated publication fence. Only an authenticated exact-target ACK
    with a valid target-specific disposition, or policy-valid authenticated
    retirement of that same generation, disposes such an obligation; absence
    from a later query is not ACK. Its `ControlAckIntent` commits atomically with
    observation/token state. Ordinary session completion is not such a target:
    it commits locally, then uses an aggregate/control-epoch CAS so stale offline
    terminal publication becomes a conflict instead of a fleet-wide ACK wait.
22. Account erase atomically rechecks its signed revision/dependency/recovery
    base while installing a durable source write-admission freeze. A stale
    preview freezes nothing; after success every ordinary source writer is
    blocked and irreversible work uses only the operation-owned inventory or an
    explicitly reconfirmed authoritative post-barrier cloud inventory.
23. Every private-cloud content write conditionally commits against its captured
    account/aggregate/tombstone `ControlEpoch` in the same authenticated
    same-zone server transition. Unknown epochs block delivery pending complete
    hydration/review; terminal/purge/erase epoch advance defeats stale work from
    a pending, retired, restored, or long-offline device.
24. A reviewed relationship quarantine command is signed over the exact attempt,
    deterministic minimal invalid dependent set with every member's
    payload/revision/fence, quarantine revision, binding, and
    committed/provisional tokens. It either schedules retry without advancing,
    or atomically preserves that exact child as quarantine evidence, commits the
    remaining closed graph, and advances once. Stale review changes nothing;
    later server changes remain fetchable.
25. Protected-data-unavailable launch/background execution is a reversible
    deferred state, never empty-store, corruption, sign-out, attempt failure, or
    success. No protected canonical read, credential access, job checkpoint, or
    system-index widening occurs until data protection reports available.
    Private-cloud erase completion is a minimal authenticated control transition.
    Every remote device that installed the erase freeze also owns a durable
    device-global poll; observing completion clears the retired binding/work and
    restores writable local-only operation without restoring erased cloud data.

## Identity and deduplication contract

Identity is a hierarchy, not one `itemId`:

```mermaid
flowchart LR
  Work["Work or concept"] --> Release["Edition, platform release, regional cut"]
  Work --> Sequence["Season, episode, chapter, track"]
  Release --> Record["ContentRecord"]
  Sequence --> Record
  Record --> Library["LibraryItem"]
  Library --> Session["TrackingSession"]
  Session --> Event["Progress, completion, Log, Rating events"]
```

1. Local stable IDs are UUIDs generated before persistence or network work.
2. Exact external identity requires provider, namespace, entity kind, value,
   and relevant region/storefront.
3. Exact external-ID matches normally reuse a ContentRecord.
4. Fuzzy title/date/creator matches propose candidates and never auto-merge
   above an adapter-specific risk threshold without traceable evidence.
5. A person may intentionally keep separate editions, platforms, cuts,
   playthroughs, or custom duplicates. That choice creates separate LibraryItems
   and, where required, separate ContentRecords linked by `sameWork` or
   `editionOf`; it is not encoded as a household “instance.”
6. Provider reorder never changes checkpoint identity. Missing stable provider
   IDs use a versioned logical key and retain aliases after repair.
7. `DEC-IDENTITY-002` locks this generic hierarchy and matching contract. The
   remaining spike must prove representative book editions, game platforms, TV
   specials, feed redirects, and duplicate creation before schema freeze.

## Orthogonal lifecycle owners

```mermaid
stateDiagram-v2
  state LibraryItemVisibility {
    [*] --> Active
    Active --> Archived
    Archived --> Active
    Active --> Trashed
    Archived --> Trashed
    Trashed --> Active: restore
  }

  state TombstoneLifecycle {
    [*] --> SoftTrashRecoverable
    SoftTrashRecoverable --> PurgeRequestedBarrier: request permanent delete
    PurgeRequestedBarrier --> SoftTrashRecoverable: higher-generation restore before lock
    PurgeRequestedBarrier --> CompactAntiResurrectionBarrier: verified compaction
  }

  state TrackingSessionLifecycle {
    [*] --> Planned
    Planned --> SessionActive
    SessionActive --> Paused: Pause command; remains current
    Paused --> SessionActive: Resume command; remains current
    Paused --> Completed
    Paused --> Abandoned
    Paused --> Cancelled
    SessionActive --> Completed
    SessionActive --> Abandoned
    SessionActive --> Cancelled
  }

  state ListEntryLifecycle {
    [*] --> EntryActive
    EntryActive --> EntryCompleted
    EntryCompleted --> EntryActive
    EntryActive --> EntryHidden
    EntryHidden --> EntryActive
  }
```

These state machines do not transition one another implicitly. A use case may
commit coordinated events—for example Todo completion may complete a ListEntry
and create a LogEvent—but each change remains explicit and independently
recoverable. Logbook is a projection and is not a state in any lifecycle.

## Transaction and event contract

Every mutation follows one local atomic boundary:

```mermaid
flowchart LR
  Command["Validated command"] --> Load["Load aggregate and base revision"]
  Load --> Invariants["Check invariants and authorization-by-ownership"]
  Invariants --> Domain["Create domain mutation and semantic events"]
  Domain --> Projection["Update local query projections"]
  Domain --> Eligible{"Any eligible delivery adapter?"}
  Eligible -->|yes| Outbox["Append one idempotent intent per eligible destination"]
  Eligible -->|no| Commit
  Projection --> Commit["Atomic local commit"]
  Outbox --> Commit
  Commit --> UI["Acknowledge local success"]
  Commit --> Background["Deliver CloudKit, Trakt, indexing, notifications"]
```

- Command IDs and emitted event IDs are stable across retry.
- A SessionLifecycleEvent ID is a distinct typed identity whose raw UUID is the
  originating command UUID; this does not collapse command and event types into
  one namespace.
- Effective time records when the occurrence happened; recorded time records
  when DownTimed learned about it; modified time records correction.
- Projection failure aborts the transaction unless the projection is explicitly
  rebuildable and queued for repair.
- Background delivery never mutates canonical state without a new repository
  transaction and source-provenance event.
- Duplicate completion retry returns the original receipt and does not append a
  second LogEvent.
- Distinct lifecycle/terminal operations against the same base are not duplicate
  retries. They preserve both attempts, resolve through the declared conflict
  policy, and derive any completion LogEvent from the winning stable completion
  generation rather than from an arbitrary device operation ID.
- A delta ProgressEvent persists the signed input delta; it is never reduced to
  only the locally computed resulting value. An asserted/corrected value and an
  explicit fill persist the base projection revision/digest the person saw.
- Import and bulk operations have a parent operation ID plus stable child IDs so
  progress can resume after termination.
- Outbox creation is conditional. If no declared adapter is eligible for an
  event, the domain mutation, event, projection, and receipt commit without an
  empty, disabled, or placeholder outbox record.

Pause and Resume additionally validate in one fixed order after operation replay:
session-lifecycle revision, progress-projection revision, progress digest, then
the command-specific active/paused source state. Cancel Empty performs those
checks with an active-or-paused source state, then validates `.justEnjoying`
mode and the exact empty-v1 progress basis. App-issued commands persist source
`.app`. The UI supplies injected-now `occurredAt` and offers no lifecycle
backdating control; the repository preserves the supplied value without using
wall-clock order as a new transition-ordering rule.

Every event kind also has one closed, compile-time-declared scope:

| Scope | Meaning | Cloud/adapters | Backup/export/restore |
|---|---|---|---|
| `canonicalSyncable` | Personal domain fact eligible for the private account store, subject to field policy. | Allowed only through the destination policy. | Included when the manifest declares the type and field policy permits it. |
| `canonicalLocal` | Canonical personal fact intentionally retained only in the local store. | Never. | Included only when an explicit portable policy permits it; otherwise represented by a safe omission record. |
| `deviceOperational` | Download/timer state, Keychain-binding receipt, lease, cache, local notification/system receipt, or other device-bound work. | Never. | Never portable; rebuilt or reconciled on the destination device. |

The event ledger is logically partitioned by scope even if one physical local
database implements the atomic transaction. Projection rebuild selects only the
scopes owned by that projection. Private-cloud delivery accepts only
`canonicalSyncable`; portable backup/export rejects `deviceOperational`; and
cross-device restore cannot recreate download queues, sleep timers, local
notification receipts, or credential references. Operation receipts may name
an opaque device-ledger receipt ID and `claimRequired`, but never serialize a
Keychain reference, signed locator, bearer secret, or reusable credential.
An event/record kind absent from the compile-time scope registry, or carrying a
scope inconsistent with that registry, fails closed: it is quarantined with safe
evidence, is not projected or uploaded, and cannot advance an inbound change
token. `canonicalLocal` and `deviceOperational` records received from CloudKit
are likewise treated as scope corruption rather than hydrated.

## Provider-field precedence

Precedence is applied per field, not per whole record:

1. Active `UserOverride` or explicit user-authored value.
2. Canonical semantic events and user decisions, including history, rating,
   progress, list placement, and accepted identity match.
3. Accepted import value with source artifact, row, adapter version, and the
   person's review decision.
4. Category-specific preferred metadata provider selected under
   `DEC-META-001`.
5. Other current provider snapshots by configured field policy.
6. Existing nonexpired local snapshot or last-known display value.
7. Unknown; never substitute a plausible fabricated value.

```mermaid
flowchart TD
  Field["Request display field"] --> Override{"Active user override?"}
  Override -->|yes| User["Use override"]
  Override -->|no| Canonical{"Canonical authored or accepted import value?"}
  Canonical -->|yes| Owned["Use canonical value with provenance"]
  Canonical -->|no| Preferred{"Preferred current provider snapshot?"}
  Preferred -->|yes| Provider["Use snapshot and attribution"]
  Preferred -->|no| Fallback{"Valid fallback snapshot?"}
  Fallback -->|yes| Cached["Use last-known value"]
  Fallback -->|no| Unknown["Show unknown or missing"]
```

Provider refresh stores a new snapshot and recomputes the projection. It never
deletes prior snapshots needed for conflict/import evidence until retention
policy permits, and never removes an override because the provider now agrees.
Metadata country/storefront is part of provider policy and provenance.

## Import and restore model

### Import state

```mermaid
stateDiagram-v2
  [*] --> Selected
  Selected --> PreservedRaw
  PreservedRaw --> Parsing
  Parsing --> Staged
  Parsing --> Failed
  Staged --> Matching
  Matching --> Review
  Matching --> Failed
  Review --> ReadyToCommit
  PreservedRaw --> NeedsCredentialRepair: required device binding missing
  Parsing --> NeedsCredentialRepair: binding lost
  Matching --> NeedsCredentialRepair: binding lost
  Review --> NeedsCredentialRepair: binding lost
  NeedsCredentialRepair --> Parsing: exact session rebind and resume parser cursor
  NeedsCredentialRepair --> Review: exact session rebind after normalized rows exist
  ReadyToCommit --> Committing
  Committing --> Committed
  Committing --> Paused
  Committing --> Review: stale target revision
  Paused --> Committing: resume
  Committing --> Failed
  Committed --> RolledBack: eligible rollback
  Selected --> Cancelled: cancellation generation wins
  PreservedRaw --> Cancelled: cancellation generation wins
  Parsing --> Cancelled: fence before next page/checkpoint
  Staged --> Cancelled: cancellation generation wins
  Matching --> Cancelled: fence before next page/checkpoint
  Review --> Cancelled: explicit cancel
  ReadyToCommit --> Cancelled: cancel beats publication CAS
  Committing --> Cancelled: cancel beats atomic publication CAS
  Paused --> Cancelled: cancellation generation wins
  NeedsCredentialRepair --> Cancelled: cancel and credential cleanup
  Failed --> Cancelled: cancel retained prepublication work
```

- `DATA-IMPORT-ARTIFACT-001` is written and checksummed before parsing.
- Adapter version and source schema version are immutable session inputs.
- Each row is `new`, `exactMatch`, `ambiguous`, `duplicate`, `invalid`, or
  `skipped`, followed by an explicit decision and result.
- Source totals reconcile to created, updated, unchanged, skipped, failed, and
  pending-review totals before completion.
- Preparation is paged, bounded, resumable, and invisible to normal library
  projections. It writes an immutable staged write set with each target's
  expected base revision, exact counters, row events, and a prepared digest.
- Every prepublication state owns a monotonic cancellation generation. Workers
  capture it at lease acquisition and recheck it before each page read,
  checkpoint, credential claim, prepared-set handoff, and publication CAS. A
  cancellation that wins appends one terminal event, fences all stale workers,
  and schedules owner-conditional credential/staging cleanup; if atomic
  publication wins first, cancellation returns committed and the person may use
  rollback instead.
- Publication verifies every expected base revision, applies the complete
  prepared write set, records ImportMutations, reconciles totals, emits events,
  and exposes the imported state in one atomic local transaction. Termination
  rolls publication back; retry reuses the same prepared digest.
- If any base revision is stale, publication applies nothing and returns the
  affected rows/session to review for a new decision and prepared digest.
- Credential repair never starts a second canonical import. Newly supplied
  material is partitioned into attempt-owned Keychain staging, then claimed to
  the exact existing session/credential-dependent row set only after artifact,
  adapter/schema, account, store binding/generation, and row digests match.
  Cancellation or mismatch deletes only the new attempt-owned secret material;
  noncredential rows, prior decisions, source evidence, and counters remain.
- Rollback checks whether affected fields changed after import. Later user edits
  win; such rows become a repair report rather than being overwritten. Every
  still-attributable inverse is an owner-typed compensating event or
  generation-fenced tombstone with matching private-cloud and supported-provider
  intents committed atomically; no aggregate projection is rewritten silently.
- Reimport of the same artifact/adapter returns the prior session or stages only
  genuinely new source rows.

### Backup and restore

Every verified external artifact is classified, never merely called a
“backup”: `losslessRestorable` round-trips every required canonical owner/event,
relationship, tombstone, supported attachment, policy-required quarantine
evidence, and reconciled count; `interoperableLossyImport` is a documented
portable exchange whose omissions prevent exact restoration; `diagnosticOnly`
is evidence for inspection and is not import/restore authority. Capability is
immutable for an artifact digest and can only be downgraded when revalidation
finds missing coverage. A strict recovery gate for purge or account erase
requires reopening the exact external artifact, authenticating integrity,
proving current unlock/decryption without retaining unlock material, checking
supported schema/adapter compatibility, validating every relationship and full
source count/manifest digest, and proving the destination survives and is held
through the selected scope. Neither a portable export nor diagnostic archive
can satisfy that gate.

A backup contains a manifest, schema version, stable IDs, checksums, canonical
entities, policy-allowed `canonicalSyncable` and `canonicalLocal` semantic
events, settings, provenance, supported attachments, and tombstones required to
prevent resurrection. At its consistent snapshot boundary it also includes the
safe canonical intent needed to explain or resume pending private-cloud/Trakt
work: target, semantic event/payload reference, dependency, operation identity,
account/store/cloud generations, and durable OutboxEntry/SyncOperation state.
It never includes a live lease, attempt counter/credential, retry timer, raw
provider payload, or device coordinator. Consequently a same-account restore
treats every nonverified receipt as remote-unknown, validates the exact source
tuple/dependencies, and reads current remote state before deciding whether the
same semantic key still needs delivery. A reviewed cross-account seed strips
all prior destination intent instead of replaying it. The backup excludes every
`deviceOperational` entity/event,
Keychain credential/reference, transient provider cache, diagnostics not
declared in the manifest, local notification/system receipts, download jobs,
sleep timers, and device-local podcast audio. Restore rebuilds device work from
current canonical policy instead of replaying it.

`PendingSyncReceipt` is a portable canonical projection of delivery meaning, not
a serialized live `OutboxEntry`. Projection reads one consistent snapshot of the
live `OutboxEntry`, its destination-specific `SyncOperation` phase, the exact
acceptance-receipt ledger, and verified remote-shadow/base evidence. Its closed
mapping is:

| Consistent live source evidence | Portable backup state |
|---|---|
| Never-attempted `pending` with no `SyncOperation`, or `pending`, `leased`, `delivering`, or `retryableFailure` with an exact matching queued/submitting/retryable `SyncOperation`, and no exact authenticated acceptance receipt or verified shadow | `pending`; discard lease/attempt/timer and treat remote state as unknown after restore. |
| Any noncancelled outbox state whose matching `SyncOperation` is `acceptedAwaitingVerification` or `verifying`, with an exact authenticated acceptance receipt but no exact verified shadow | `acceptedVerificationPending`; acceptance evidence dominates a lagging live outbox state, but restore still verifies remote first. |
| `succeeded` / locally reconciled `SyncOperation.verified` with exact current remote verification/shadow evidence for the same target, semantic key, desired digest, account/store/cloud generation, and base | `verified`; retain only safe base evidence and enqueue no delivery. |
| `blockedConflict` | `blockedConflict`; preserve safe conflict/dependency evidence. |
| `cancelled` or `superseded` | Omit as runnable intent; retain any separately canonical audit/disposition event only. |

A phase label alone never proves external acceptance, and an acceptance receipt
alone never proves the desired remote value remains current. Missing,
cross-generation, digest-mismatched, or mutually contradictory evidence fails
backup validation instead of being guessed into a safer-looking portable state.

On same-account restore, the target transaction creates only target-store/cloud-
generation verify-first intents and atomically quarantines/supersedes every
source-store outbox owner before target work can become runnable. Verification
then has closed outcomes: exact remote semantic value records target-local
verified evidence and sends nothing; proven absence creates a newly authorized
target-bound delivery entry with the same semantic key and immutable desired
digest; a differing value becomes `blockedConflict`; unavailable/indeterminate
remote state remains non-runnable verification-pending; and a provider that
cannot verify requires explicit reconnect/review and cannot push. A source entry,
receipt, lease, registration tuple, or generation is never reactivated or used
to deliver after replacement.

The authenticated manifest also contains a stable privacy-preserving source
account-namespace hash, source store-binding digest/generation, and explicit
compatibility range. Ordinary merge/replace restore requires the current
private account namespace to match. A cross-account file is never silently
merged: `DEC-RESTORE-ACCOUNT-001` must either reject it or permit only a
separate, explicitly reviewed seed/import path that strips old cloud bindings
and outbox work.

`DEC-BACKUP-001` must be resolved before the format freezes. The manifest names
the selected portable protection mode and cryptographic parameters where
applicable; local temporary files always use the approved platform data
protection. Password/key failure is non-destructive, and no restore writes begin
until protection, integrity, and compatibility checks succeed.

Restore is a specialized import:

`select → verify checksum/signature → read manifest → migrate in staging →
preview counts and incompatibilities → choose merge or replace → commit →
rebuild projections/indexes → verify counts/relationships → retain rollback
point`.

“Replace” does not wipe first. It stages the incoming generation, commits a
recoverable store swap or equivalent transaction, and only then schedules old
data for retention-governed purge. Unknown future fields remain preserved when
the backup format permits round-tripping.

Export/backup/restore/erase use `DATA-STORE-OPERATION-001` outside the
replaceable content store. The reservation owns every temporary file and target
store, adopts an already-published final file after crash by operation/digest,
and records exact checkpoints. `DATA-RECOVERY-POINT-001` is created only after a
destination file is reopened and verified. Restore staging remains immutable;
commit forks it into a reservation-owned target so a crash after appending the
restore event but before switching the active binding resumes without modifying
the verified source or appending a second event.

Restore input limits are enforced while bytes are copied into reservation-owned
staging, before a full untrusted source is materialized. The bounded copy,
protection-header read, authentication, and every rejection path run inside the
same lease-aware cleanup scope; oversized input, malformed headers, or failure
before extraction leave no unclaimed sandbox file or falsely live reservation.

A restore target receives a deterministic new store binding ID and monotonically
new store generation. It cannot inherit the source archive's CloudKit binding,
opaque engine state, fetched-event staging, leases, or cloud write generation.
Before publication it is immutable
and nonactive. An atomic switch records `bindingSwitched`; post-switch canonical
verification either activates target-bound jobs plus a fresh allowed cloud write
generation and marks `committed`, or atomically rebinds the retained prior store,
marks `rolledBack`, and returns the rollback receipt. A replay of `rolledBack`
can never return the earlier success receipt, and old-generation jobs/outbox work
cannot checkpoint against the restored store.

Store-operation leases use compare-and-swap renewal plus a monotonically fenced
token. Expiry permits takeover, but a stale worker cannot checkpoint, publish,
switch/rebind, mark committed/rolledBack, or clean files after takeover. A
matching retry observes the exact terminal receipt; reuse of the idempotency key
for a different command digest is rejected.

## Durable outbox

Outbox states are `pending`, `leased`, `delivering`, `succeeded`,
`retryableFailure`, `blockedConflict`, `cancelled`, and `superseded`.

| Rule | Contract |
|---|---|
| Atomic creation | Domain mutation and OutboxEntry commit together. |
| Idempotency | Adapter receives a stable operation key; retries cannot duplicate semantic effects. |
| Dependencies | Child operations wait for required identity/parent delivery. |
| Leasing | Expired leases are reclaimable after crash; one device process owns a lease at a time. |
| Retry | `CKSyncEngine` owns CloudKit scheduling and transient retry. Other providers may use bounded backoff and documented retry hints. Every permanent failure becomes inspectable. |
| Coalescing | Safe projection updates may supersede older unsent values; semantic events and deletes are never dropped. |
| Cancellation | Only pending work may cancel directly; delivered work needs a compensating operation. |
| Privacy | Payload references local encrypted records; credentials and unnecessary raw provider payloads are excluded. |
| Observability | UI projects plain-language state from operation journal, never from transient task memory. |

CloudKit and Trakt have separate target entries. Successful private-iCloud
delivery does not mark a Trakt operation successful, and Trakt failure never
rolls back a valid local commit.

## Private CloudKit synchronization

### Selected explicit-sync topology

`DEC-SYNC-001` selects a transactional local canonical store plus an explicit
`CKSyncEngine` adapter. `DEC-STORE-001` selects Core Data as that local engine,
and the production app composes its generation-bound bootstrap. The local-only
SwiftData comparison adapter used `cloudKitDatabase: .none`, an actor-owned
model context, disabled autosave, and explicit transactions, but it failed the
mandatory migration and bounded-query evidence gates. Managed
SwiftData/CloudKit synchronization is not a production candidate. The current
Core Data V2 model remains candidate schema evidence rather than the frozen
release schema. Framework records and persistent identifiers remain private to
their adapter; domain, application, feature, and explicit-sync contracts do not
depend on them.

The SwiftData comparison fixture's current forward schema is
`TrackerSchemaV3`. Every
`TrackerSchemaV1` store first migrates to V2, and every V2 store then migrates
to V3, before normal reads or commands resume. The V1-to-V2 migration preserves
all stable IDs and revisions, adds the stored progress basis and lifecycle-event
representation, and backfills exactly one
deterministic Start lifecycle event for each valid existing successful
Start/session pair. That event uses the shared legacy command/session UUID in
the typed lifecycle-event namespace, `fromState = nil`, `toState = active`, no
base lifecycle revision, resulting lifecycle revision zero, empty-v1 progress
basis, the session start date as `occurredAt`, the legacy receipt commit time as
`recordedAt`, and source `.app`. It never fabricates Pause, Resume, progress,
LogEvent, or outbox records.

The V2-to-V3 migration replaces the tracker prototype's ambiguous
`occurredAt` storage with the closed `LogOccurrence` representation. Every
existing LogEvent and every reserved Quick Log command is migrated losslessly
to `instant(oldOccurredAt)`. It preserves command payload identity, operation
outcome, receipt, stable IDs, revisions, `recordedAt`, and replay behavior; it
backfills source `.app`, which was the only source supported by that tracker
schema. It does not guess a timezone, relabel an old timestamp as a calendar
day, create a new LogEvent, or enqueue delivery. Migration and repeat-open are
transactional and repeat-safe. Failure at either stage enters typed recovery
and cannot fall through to an empty V2 or V3 store.

The disclosure presents private iCloud as enabled by default, while effective
binding and replication remain blocked until acknowledgement and no opt-out.
Local use survives disabled, unavailable, signed-out, or restricted iCloud.
`DEC-SYNC-OPTOUT-001` selects a device-local preference: opting out on one
device never changes another device's choice. Re-enabling reconciles only that
device's local-only interval. Disabling sync and deleting private-cloud data use
separate authorization contracts.

The selected topology must pass, on two devices and after process termination:

- simultaneous offline duplicate creation;
- disjoint and same-field concurrent edits;
- two offline starts for one LibraryItem, compatible counter deltas, competing
  absolute assertions, and pause/resume/abandon/complete races without a second
  current active-or-paused session, lost intent, or duplicate completion LogEvent;
- list relationship and ordering races;
- progress/completion retry without duplicate LogEvents;
- delete/edit and delete/restore races;
- initial hydration with partial failures;
- iCloud unavailable, sign-out, same-account return, and account replacement;
- schema migration with queued local edits;
- 10,000-item query and 2,000-row import representative load;
- complete backup, restore, projection rebuild, and stable-ID verification.

Validation evidence records correctness, data-loss risk, conflict
expressiveness, observability, repairability, migration safety, backup
interoperability, performance, testing cost, and ongoing complexity. Until the
selected adapter passes this suite, no full native schema or CloudKit record
topology is frozen. A failed guarantee is removed from the release or repaired;
managed sync is not substituted silently.

### Selected data flow

```mermaid
sequenceDiagram
  participant UI as SwiftUI
  participant Repo as Local repository
  participant Outbox as Durable outbox
  participant Adapter as Cloud sync adapter
  participant Cloud as Private CloudKit

  UI->>Repo: submit command with operation ID
  Repo->>Repo: validate, mutate, append events and outbox atomically
  Repo-->>UI: local commit receipt
  Outbox->>Adapter: lease pending operation
  Adapter->>Cloud: idempotent save/delete batch
  Cloud-->>Adapter: save acknowledgements, conflicts, or partial errors
  Adapter->>Repo: merge receipt or conflict in local transaction
  Repo->>Outbox: succeed, retry, or block operation
  Repo-->>UI: projected sync state changes
```

### Inbound pull lifecycle

An inbound pull is not the reverse of an outbox upload in transient memory. Its
durable operation binds the account namespace, store binding ID/generation,
cloud binding/write generation, last persisted opaque `CKSyncEngine` state
serialization revision and digest, scope-registry version,
active privacy-minimal device registration ID/generation, and a bounded staging
owner. Before every fetch request, fetched-event checkpoint, merge, and opaque
state persistence, the worker revalidates those bindings against the active
store and rejects or isolates
records whose origin registration is unknown, older, or retired at the record's
server fence. Account replacement, restore, erase, or device retirement
quarantines stale work without letting it write into the new store.

```mermaid
stateDiagram-v2
  [*] --> PullReserved
  PullReserved --> Fetching: binding and generation verified
  Fetching --> EventStaged: bounded fetched event
  EventStaged --> Quarantined: unknown kind or illegal EventScope
  EventStaged --> Validated: type, scope, identity, and relationships allowed
  Validated --> Merging
  Merging --> ChangesCommitted: facts, projections, and conflicts commit locally
  ChangesCommitted --> PullCommitted: later opaque state update persists
  Fetching --> Retryable: engine reports retryable failure
  EventStaged --> Retryable: incomplete relationships; newer state not persisted
  Merging --> Retryable: transaction failure; newer state not persisted
  Retryable --> Fetching: same fenced operation retry
  Quarantined --> ReviewReady: signed exact-attempt review
  ReviewReady --> Fetching: retry repair; newer state not persisted
  ReviewReady --> ChangesCommitted: exact invalid set quarantined; remaining graph commits
  ReviewReady --> Quarantined: stale review; no state change
  PullCommitted --> [*]
```

Fetched-event records are device-operational staging only. They are deleted after the
matching durable merge/state receipt or retained under bounded quarantine for
repair; they never become a second canonical model. An unknown record/event kind,
an undeclared scope, or a remote `canonicalLocal`/`deviceOperational` value fails
closed and leaves the prior opaque engine serialization as the only restart
checkpoint. The running adapter fences further delivery and cancels operations
until the exact event is repaired or a new engine resumes from that checkpoint.

An end-of-stream missing parent does not retry the same fetched event forever.
The repair owner uses only the bounded relationship-repair mechanism proved by
the isolated development-container topology test; this contract assumes no
unverified direct-fetch or zone-snapshot API. The persisted engine serialization
stays fixed. Verified parents rejoin the same attempt; budget exhaustion checkpoints the
repair cursor; authoritative absence/corruption creates immutable evidence and
requires a reviewed retry-or-quarantine choice. Only that reviewed resolution
may disposition the invalid child event chain. It does not advance an app-owned
token. Its signed
preview and transaction compare-and-set the exact account/store/cloud/resource
binding, attempt and fetched-event-chain digest, deterministic invalid-set digest and
every member payload/revision/server fence/dependency edge,
quarantine revision, prior-active-state digest, and any deferred state-update
digest. Retry leaves the persisted state fixed. Quarantine preserves the minimal exact dependent set's bytes
and evidence—including shared-parent siblings or descendants—merges only the
remaining relationship-closed graph, and permits only a later matching state update;
a stale review writes nothing, while later records remain fetchable.

### Device registration and control acknowledgements

`DATA-DEVICE-REGISTRATION-001` is a privacy-minimal CloudKit control plane, not
a person/device directory and not a second content owner. Each installation
uses an account-scoped random registration ID plus monotonically retired
generation that survives replaceable store/cloud-content generations and an
unidentifying public control-proof verifier; its nonexportable private key stays
in Keychain. It stores no device name, title, profile, network address, content,
or reusable content/cloud credential. The technical and privacy policy remains
blocked on `DEC-DEVICE-REGISTRY-001`.

An offline command may create and bind work to one stable `pendingLocal`
generation without Keychain or network access. Online promotion generates or
adopts its proof key, makes the verifier immutable for that generation, and CASes
the account `ControlEpoch`; a concurrent erase barrier therefore includes the
generation before publication or rejects activation afterward. Content/control
writes carry the exact origin and signed immutable envelope, and atomically CAS
every captured account/aggregate/tombstone epoch. `unknownNeedsHydration` blocks
delivery until an authenticated complete query resolves it; it is never treated
as epoch zero or rebound to current state.

Purge and account-erase barriers take an immutable snapshot of exactly the
active registration generations at their authenticated publication server
fence. A device may acknowledge those destructive targets only after it has
durably dispositioned every local candidate for that exact target. A normal
session completion does **not** take or wait for a fleet-wide ACK snapshot: it
commits locally, and cloud publication conditionally advances the exact
aggregate `ControlEpoch`; an old offline candidate against the retired base is
rejected into inspectable conflict/repair instead of delaying completion. A
dominating purge/erase barrier may durably cancel or quarantine older target
writes after capturing the source. A fetched-change event that observes a
destructive target commits relationship closure, canonical/control merge, and
either a fenced exact-generation `ControlAckIntent`/task or authenticated
retirement/not-required disposition in one transaction, always with an
independent terminal-outcome poll. Only a later matching `CKSyncEngine` state
update may advance the opaque restart checkpoint.
The initiating erase device uses its
protected source-freeze/outbox-quarantine receipt because the frozen source
cannot merge its own barrier. Fetching or staging is not acknowledgement. A
later registration does not retroactively block the destructive snapshot; a
stale terminal candidate cannot supersede an already accepted aggregate epoch;
authenticated retirement removes
only the exact old generation under the resolved appeal/inactivity policy.
Writes from that retired generation are rejected or isolated from current
projections. Device-only erase must retire its exact active registration before
verification. A remote device that observes an erase barrier atomically installs
its source freeze, required ACK task or not-required/retirement disposition, and
a device-global terminal poll. Authenticated `eraseVerified` clears erased cloud
state; `eraseCancelledToLocalOnly` instead discloses retained quarantined cloud
payload. Both clear the retired binding/work/key and make preserved local data
writable local-only without conflating the outcomes.

### Merge policy

| Concurrent data | Automatic behavior | Conflict behavior |
|---|---|---|
| Append-only semantic events with distinct stable IDs | Set union and deduplicate by event ID/idempotency key. | Same event ID with different immutable payload is corruption and quarantined. |
| Compatible counter deltas with the same session/configuration/unit | Set union, deduplicate, then deterministically fold the persisted signed raw deltas from their common projection base. | A unit/configuration change or missing causal base blocks the fold and opens repair; a locally computed resulting value is never treated as the delta. |
| Absolute/corrected progress or explicit fill from the same base | Preserve both assertions and keep a deterministic temporary projection. | Create a `SyncConflict`; require a valid assertion choice/merge against the current projection before terminal completion uses it. |
| Concurrent session starts or incompatible lifecycle/terminal transitions | Project at most one provisional current active-or-paused/terminal generation by stable deterministic order while retaining every attempt. | Create an aggregate conflict; resolve to one current/terminal generation, preserve losing evidence, and emit at most one LogEvent for the resolved completion generation. |
| User edit and older provider snapshot | User/canonical value wins; retain snapshot. | None unless identity changed. |
| Different scalar fields from same base | Merge both. | None. |
| Same scalar field from same base | Keep a deterministic temporary projection and create `SyncConflict`. | Person chooses local, remote, or a valid merged value. |
| Tag/list membership operations | Merge add/remove operations by stable operation and base generation. | Concurrent remove/add with ambiguous intent is journaled, not silently guessed. |
| Ordered entry moved concurrently | Keep deterministic safe order and flag the specific move for repair. | Choose intended location; re-rank without changing entry identity. |
| Duplicate ContentRecord/LibraryItem creation | Detect exact identity; quarantine candidate merge. | Merge, keep separate with reason, or cancel one creation. |
| Tombstone and older edit | Tombstone wins. | None. |
| Tombstone and provably concurrent/newer edit | Preserve deleted snapshot and block resurrection. | Restore as new generation or keep deleted. |
| Relationship references missing parent | Quarantine child and retry parent/repair. | Never drop child silently. |

Session terminal events carry their lifecycle base revision and progress digest.
Completion/abandon Logbook publication and adapter delivery remain blocked
terminal intents only until the locally deterministic terminal generation is
finalized under the repository revision fence. That local result and at-most-one
LogEvent do not wait for CloudKit or other devices. With private-cloud sync, the
winner's external publication conditionally advances the exact aggregate
control epoch at the server; a stale offline base cannot publish another active
terminal occurrence and instead creates an inspectable conflict when observed.
When locally known candidates are incomparable, explicit resolution names every
candidate in that exact set. A later rejected remote candidate may require a
new reviewed compensation/reopen operation, but never retroactively manufactures
a second active LogEvent or blocks the original local completion on a device ACK.
Losing candidates remain audit evidence but never become provider occurrences.

For external adapters, the base is `DATA-PROVIDER-SHADOW-001`, the last
provider value/revision verified after a successful merge and delivery. For
private CloudKit it is the last common verified record/operation generation.
Neither is a device wall-clock guess. Device clocks provide display/effective
times but do not alone decide concurrent ownership.

### Cloud record state

```mermaid
stateDiagram-v2
  [*] --> LiveClean
  LiveClean --> LiveDirty: local commit
  LiveDirty --> LiveUploadPending
  LiveUploadPending --> LiveUploading
  LiveUploading --> LiveClean: verified save and outbox acknowledgement
  LiveUploading --> LiveRetryable: transient or partial failure
  LiveRetryable --> LiveUploadPending
  LiveUploading --> LiveConflicted: concurrent meaningful edit
  LiveConflicted --> LiveDirty: resolution transaction

  LiveClean --> SoftTrashPending: recoverable trash generation
  LiveDirty --> SoftTrashPending: recoverable trash generation
  SoftTrashPending --> SoftTrashUploading
  SoftTrashUploading --> SoftTrashSynced: marker and payload verified
  SoftTrashUploading --> SoftTrashRetryable: transient or partial failure
  SoftTrashRetryable --> SoftTrashPending
  SoftTrashUploading --> DeleteEditConflict: concurrent newer edit
  DeleteEditConflict --> SoftTrashPending: keep trashed
  DeleteEditConflict --> RestorePending: restore as new generation
  SoftTrashPending --> RestorePending: explicit restore
  SoftTrashSynced --> RestorePending: explicit restore
  SoftTrashSynced --> PurgeBarrierPending: permanent delete confirmed
  PurgeBarrierPending --> PurgeBarrierPublishing
  PurgeBarrierPublishing --> PurgeBarrierSynced: dominating generation verified
  PurgeBarrierPublishing --> PurgeBarrierPending: retry; payload retained
  PurgeBarrierSynced --> PurgeGuarded: payload retained behind purge epoch
  PurgeGuarded --> RestoreSupersessionPending: online restore requested before lock
  RestoreSupersessionPending --> LiveDirty: higher open recovery epoch CAS wins
  RestoreSupersessionPending --> ExternalRecoveryOnly: compaction lock already won
  PurgeGuarded --> CompactionLockPending: ACK, retention, and recovery hold satisfied
  CompactionLockPending --> PurgeGuarded: stale epoch or retry; delete nothing
  CompactionLockPending --> CompactionLocked: operation-keyed server CAS adopted
  CompactionLocked --> CompactBarrierPublishing: atomically delete payload and advance state
  CompactBarrierPublishing --> CompactBarrierSynced: compact barrier verified
  CompactBarrierPublishing --> CompactionLocked: retry from durable phase receipt
  RestorePending --> LiveDirty: create higher generation
```

### Account unavailable and account change

The app stores an opaque cloud-scope binding generation in DeviceState, not a
person profile or email.

1. On temporary unavailability or sign-out, pause cloud delivery and continue
   in the existing local store. Outbox entries remain bound to that cloud
   generation.
2. On same-account return, resume hydration/delivery after verifying the
   container scope; never replay as a new generation.
3. On account replacement, immediately pause all cloud writes, snapshot and
   quarantine the prior bound store, and do not upload its outbox to the new
   account.
4. Present explicit recovery choices: sign back into the prior account; export
   the prior local data; seed the new account with an explicitly reviewed copy;
   or start an empty new private store while retaining the prior quarantine
   according to policy.
5. Seeding a new account creates a new cloud binding and delivery generation;
   local stable domain IDs may be retained only after duplicate preview.
6. No automatic cross-account merge is allowed. A reviewed backup/import is the
   only merge path.
7. Private-iCloud erase retires the current cloud write generation before
   payload deletion. Every cloud request/outbox item is generation-bound. An
   enforceable minimal noncontent deletion barrier or equivalent must prevent
   an offline old device from making its retired payload current again; the
   unresolved privacy/implementation choice is `DEC-ERASE-BARRIER-001`.
8. After verified private-iCloud deletion, the initiating retained local store
   (when the device itself was not erased) is unbound, the retired binding's
   opaque engine serialization/projections and old outbox work are
   cleared/quarantined, and it is writable local-only.
   Every remotely frozen device independently polls the minimal authenticated
   `eraseVerified` control transition, performs the same old-binding/work/key
   cleanup, and then unfreezes to writable local-only. The completion contains
   no device list or content. Sync can resume only through an explicit reviewed
   seed into a fresh cloud generation.
9. “Erase this device” is verified only after store/files, policy-disallowed
   quarantine, Keychain bindings, integrations, downloads, notification/system
   projections, and caches reconcile to the planned empty counts, and any active
   account-scoped control registration is exactly retired. A reset or retirement
   still pending is not labeled verified. Under the recommended
   true-erase resolution, device-only erase leaves a fresh empty cloud-unbound
   store while the private-cloud payload remains explicitly restorable;
   rebind/rehydration requires a separate user action. An automatic rehydrate
   policy must instead rename the operation `clear local data and redownload`
   and cannot claim true device erasure.
10. Private-cloud erase uses system iCloud/CloudKit authentication, never an
    app-owned erase credential. For a combined device-and-private-iCloud erase,
    device cleanup may delete the exact ordinary integration/import/feed
    credentials in scope, but preserves the nonsecret StoreOperationReservation
    and phase receipts needed to resume/verify the cloud half. If system iCloud
    authentication is unavailable, cloud deletion remains `cleanupPending`.
    The combined reservation becomes `committed` only after device cleanup and
    private-cloud deletion are independently verified.
11. A privacy-minimal server-time coordinator lease prevents an erase barrier
    from freezing every other device forever if its initiating device vanishes.
    After authenticated expiry/handoff, another explicitly confirmed device may
    CAS a higher fencing token, reconstruct remaining work from the barrier,
    batch receipts, and fresh authoritative inventory, and finish the same
    deletion generation. Before any deletion batch, policy may alternatively
    allow `cancel-to-local-only`: it retires the old cloud generation, unfreezes
    devices local-only, and truthfully reports that cloud payload was retained.
    This option is unavailable after any deletion was accepted. The exact active
    registration or person/system-account recovery proof authorized to take over
    remains part of unresolved `DEC-DEVICE-REGISTRY-001`; without it, release is
    blocked rather than assuming authority. If takeover acceptance is later
    discovered but its matching nonexportable lease key is unavailable, that
    token is unusable: the command waits for authenticated server expiry or
    handoff and surfaces a fresh signed takeover under a new operation and higher
    token. It never rekeys the accepted lease or treats the public verifier as
    authority. Accepted completion/cancel receipts reconcile local binding,
    recovery holds, registration/coordinator keys, terminal state, and projection
    through the same idempotent path as an ordinary response.

```mermaid
stateDiagram-v2
  Bound --> Unavailable: offline or signed out
  Unavailable --> Bound: same account verified
  Bound --> ChangeDetected: different account scope
  ChangeDetected --> Quarantined: pause and snapshot
  Quarantined --> Bound: prior account restored
  Quarantined --> Exported: export prior data
  Quarantined --> SeedReview: choose reviewed copy to new account
  SeedReview --> NewBinding: confirm and seed
  Quarantined --> NewBinding: confirm empty store
```

## Tombstones, Trash, restore, and purge

`DEC-DELETE-001` controls the final retention duration. The recommended 30-day
Trash window is represented as a policy value, not hard-coded domain truth.

1. Archive changes visibility only and emits no tombstone.
2. Remove-placement deletes or tombstones the Pile/ListEntry only.
3. Trash creates a `softTrashRecoverable` Tombstone generation and synchronizes
   the marker with its policy-allowed recoverable payload; it does **not** issue
   a CloudKit record delete. History remains available during the recovery
   window according to aggregate policy.
4. Older remote edits cannot clear a Tombstone. A later purge request advances
   the deletion barrier; devices that have not acknowledged it cannot cause an
   earlier payload/edit to become current.
5. Restore before purge creates an explicit higher generation, reconnects valid
   parents, and returns an item whose former parent vanished to Pile with a
   repair notice.
6. Permanent delete previews dependent records and backup status, then executes
   two durable phases. Phase one locally commits and publishes the dominating
   `purgeRequestedBarrier` with an item control epoch; recoverable payload bytes
   remain intact while the required cloud/known-device acknowledgements and
   retention gates are pending. Before phase two, each retained LogEvent that
   references the target owns a sealed privacy-minimized
   `TombstonedSubjectSnapshot`; its exact event/snapshot/purge-generation digest
   is part of the compaction plan and cannot resolve as an active subject.
7. Only after the phase-one barrier receipt, exact ACK/retirement snapshot,
   independent retention gate, and any policy-required externally held recovery
   point are revalidated may phase two attempt an operation-keyed
   `compactionLocked` server CAS. A required recovery point must be a currently
   available, decryptable, compatible, full-count-reconciled
   `losslessRestorable` artifact whose held destination survives the scope;
   lossy/diagnostic artifacts never qualify.
   An online restore before that lock must first supersede the purge epoch with
   a higher open recovery generation, invalidating the old purge;
   offline restore remains blocked. Only a winning/adopted lock may delete
   payload bytes and atomically transition to
   `compactAntiResurrectionBarrier`. The compact barrier retains stable identity,
   deletion generation/time, privacy-minimized verified-safety state, and
   retention horizon until every supported device and backup policy can safely
   forget the generation. The full per-device vector remains only in the bounded
   control/job ledger and is excluded from canonical tombstones and portable
   files. A crash/retry resumes the recorded phase and never infers
   acknowledgement from attempted delivery.

These are three distinct remote states, never aliases:

| State | Payload | Restore | Remote effect |
|---|---|---|---|
| `softTrashRecoverable` | Policy-allowed recoverable payload retained. | Yes, as a higher recovery generation. | Upsert trash marker and payload; no record delete. |
| `purgeRequestedBarrier` | Recoverable payload retained throughout phase-one publication and acknowledgement/retention/recovery gates. | Only through an online higher-epoch restore supersession before `compactionLocked`; retry/receipt adoption is exact. | Publish and verify the dominating deletion generation; stop older outbox writes; do not delete payload yet. |
| `compactAntiResurrectionBarrier` | Live subject payload removed; minimum anti-resurrection barrier remains, plus only explicit privacy-minimized tombstoned-subject snapshots owned by surviving LogEvents. | No active-subject restore, except from a separately surviving full lossless external backup. | Delete live payload records while retaining the compact generation barrier and authenticated historical snapshots. |

**8. Trakt removal is a separate explicit operation.** A local Trash action
does not silently delete remote watch history, and remote deletion does not
hard-delete local canonical data.

```mermaid
flowchart LR
  Active["Active aggregate"] -->|archive| Archived["Archived"]
  Archived -->|restore visibility| Active
  Active -->|trash| Trash["Trash plus recovery snapshot"]
  Archived -->|trash| Trash
  Trash -->|restore| NewGeneration["Restored generation"]
  NewGeneration --> Active
  Trash -->|permanent delete confirmed| Purge["Phase 1: durable purge-request barrier"]
  Purge --> Guard["Publish epoch barrier; persist exact ACK, retention, and recovery evidence"]
  Guard -->|online restore before lock| RestoreCAS["CAS higher open recovery generation"]
  RestoreCAS --> NewGeneration
  Guard -->|gates satisfied| Lock{"Operation-keyed compactionLocked CAS wins?"}
  Lock -->|restore or newer epoch won| RestoreCAS
  Lock -->|lock adopted| Snapshot["Seal exact tombstoned-subject snapshots for retained LogEvents"]
  Snapshot --> Payload["Phase 2: delete live payload and persist safety receipt"]
  Payload --> Compact["Publish and verify compact anti-resurrection tombstone"]
```

## Trakt adapter

Trakt is optional two-way synchronization for supported movie/TV facts. It is
never the canonical database and has no authority over tags, custom fields,
Planner records, podcast state, or private authored notes unless a future
explicit mapping decision says otherwise.

### Connection and initial merge

1. Authenticate through the platform web-authentication session.
2. Derive the provider's verified nonsecret subject digest and first look up the
   existing synced ExternalAccount intent. Relink that exact intent on this
   device; create a new intent only when no provider/subject match exists.
3. Store tokens in a per-device Keychain `CredentialBinding`; ExternalAccount
   stores only synced nonsecret desired connection/scope/mapping state.
4. Disclose requested scope and choose supported resources.
5. Pull a read-only initial snapshot and match by stable external identity.
6. Preview create/update/conflict/unchanged/remote-only-removal counts.
7. Review ambiguous identity and destructive mappings.
8. Commit local merge and outbox intents transactionally.
9. Push only consented supported changes.
10. Verify remote response, then advance each resource cursor.
11. Persist the verified provider-side field/resource values as ProviderShadows
    for the next three-way comparison.

OAuth initial-pull bytes, normalization output, and the signed confirmation
preview use the single device-operational `ProviderStaging` owner declared under
`DATA-DEVICE-STATE-001`. Prepare, require, attach, claim, cancel, and launch
reconciliation address the same staging ID and attempt owner; no second
Trakt-specific staging namespace may observe a different lifetime or digest.
Before pull/push execution, a credential-capable registered device acquires or
renews the one fenced `ProviderSyncElection` lease for the ExternalAccount and
exact store/account generation. Only its current lease epoch may call the
provider or commit cursors/shadows/receipts. Another device may take over after
authenticated expiry/release, but a stale worker stops before its next request
or checkpoint. The election lease is device/control operational, contains no
token or person-facing device list, and never changes canonical connection
intent.

### Delta sync

```mermaid
stateDiagram-v2
  Disconnected --> Authorizing
  Authorizing --> Connected
  Connected --> InitialPreview
  InitialPreview --> InitialMerge: confirm
  InitialPreview --> Disconnected: cancel
  InitialMerge --> Idle
  Idle --> Pulling
  Pulling --> Reconciling
  Reconciling --> Pushing
  Pushing --> Verifying
  Verifying --> Idle: success
  Pulling --> RetryableFailure
  Pushing --> RetryableFailure
  Verifying --> PartialFailure
  RetryableFailure --> Pulling: retry
  PartialFailure --> Idle: retain repair queue
  Idle --> Disconnected: disconnect and delete credentials
```

- Pull, reconcile, push, and verification have independent counts and receipts.
- One current provider-sync election lease owns those phases across devices;
  losing/expired lease stops before another provider request, cursor advance,
  shadow update, outbox acknowledgement, or retry checkpoint.
- SyncCursor owns pagination/change position; ProviderShadow owns the verified
  comparison base. Advancing one never substitutes for advancing the other.
- Watch history and rewatches map to semantic events, not a single mutable done
  flag. Episode completion retains effective timestamp.
- Rating conflict stores raw Trakt value/scale and local value/base.
- Watchlist/Pile/list mapping must be explicitly selected and inspectable; no
  remote list is assumed equivalent to the Pile.
- Remote deletion records remote membership removal and may raise a conflict; it
  never immediately hard-deletes LibraryItem or LogEvents.
- Disconnect cancels future adapter work and deletes Keychain credentials while
  preserving canonical local data and sync journal. A connected synced intent
  observed on a device without credentials shows `relink on this device`; OAuth
  binds that existing account and never creates a duplicate ExternalAccount.
- Destructive remote push requires a preview and confirmation unless a narrowly
  scoped remembered policy was explicitly chosen.

## Sync conflict journal

Conflict kinds are `scalar`, `identity`, `membership`, `ordering`, `deleteEdit`,
`relationship`, `importLaterEdit`, `providerMapping`, and `corruption`.

Resolution states are `open`, `resolvedLocal`, `resolvedRemote`, `resolvedMerge`,
`resolvedKeepSeparate`, `ignored`, and `quarantined`. `keepBoth` is exposed only
for identity/aggregate conflicts where two records are semantically valid; it
is not offered for a rating or date scalar.

A conflict screen shows:

- affected item/field and plain-language consequence;
- local, base, and remote/import values;
- source, device/adapter, effective time, recorded time, and sync operation;
- valid choices only;
- whether a choice pushes externally, changes history, or is reversible;
- resulting operation status after resolution.

Resolution creates a new local transaction and outbox entry. It does not mutate
the original conflict evidence. Corruption and impossible relationships are
quarantined and require repair/export; the UI must not offer a misleading
last-write-wins choice.

## TV availability and remaining-time projection

An episode air date is a `LocalDate`, never an instant at UTC midnight. Release
eligibility compares it with an `asOfLocalDate` derived from the query instant
using the explicitly resolved provider/storefront release timezone and calendar.
The provider snapshot retains that provenance. If the release timezone/calendar
is absent or ambiguous, eligibility is `unknown` unless the user explicitly made
the episode available; the app does not substitute the current device timezone.

Remaining time is a structured projection, not a fabricated scalar:

```text
RemainingTime {
  knownDuration: Duration
  unknownDurationEpisodeCount: Int
  completeness: complete | partial | indeterminate
}
```

Known durations sum exactly. A missing episode duration increments the unknown
count and makes the result `partial` (or `indeterminate` when none are known);
zero is shown only when no eligible unwatched episodes remain or every included
duration is known to total zero. Caught-up state remains based on release and
completion evidence, not on whether durations happen to be available.

## Background and derived data

Background work includes private-cloud delivery, Trakt, provider refresh,
Spotlight indexing, release ingestion, reminders, podcast feeds/downloads,
storage cleanup, projection rebuild, and import resume. Every job is idempotent,
resumable, bounded, and safe after duplicate invocation. Any job that can read
canonical account data is bound to account namespace and exact store binding
ID/generation; cloud work also binds the cloud write generation. Missing binding
metadata fails closed, and a store switch quarantines the job before its next
read, checkpoint, publication, or acknowledgement.

Before opening the protected store, Keychain credential, any separately
approved App Group claimed payload, or job ledger, launch/background execution checks platform protected
data availability. Unavailable protection yields a privacy-safe deferred state
and schedules a retry/on-availability wake without incrementing attempts,
claiming work, inferring empty/corrupt data, or emitting a success/failure count.
If protection becomes unavailable mid-run, the worker stops before another read
or checkpoint and relies on its durable prior checkpoint/lease expiry.

Derived projections include Enjoying lanes, next episode, caught up, Logbook,
Stats, Smart Lists, search indexes, sync summaries, and storage totals. They may
be deleted and rebuilt from canonical records/events. A projection carries a
schema/version watermark so partial rebuilds never masquerade as complete data.
Persisted Spotlight entries use a separate conservative field ceiling that is
safe whether the device is unlocked now or locks later; an unlocked in-app view
may resolve richer fields only after opening DownTimed. Index construction never
uses transient current lock state to persist broader text, and a policy/account
change removes stale indexed domains before replacement.

Podcast audio, temporary transcoding/download fragments, image caches, weather
cache, provider response cache, and diagnostic bundles are device-local or
replaceable. Their loss never changes canonical played/completed/history state.

## Cross-document traceability

| Domain contract | Requirement owners | Primary flow | Next specification owner |
|---|---|---|---|
| Content identity and dedupe | `DT-LIB-003`, `DT-TV-001`, `DT-PLAYER-001` | `FLOW-DT-CAPTURE-001` | `PS-IDENTITY-001`, `PS-IDENTITY-002`, `PS-METADATA-001`, `PS-CAPTURE-001`; `TEST-LIB-001` through `TEST-LIB-004`, `TEST-LIB-009` |
| Pile and list placement | `DT-LIB-001`, `DT-LIB-005` through `DT-LIB-009` | `FLOW-DT-TRIAGE-001` | `PS-PILE-001`, `PS-LIST-001`, `PS-RANK-001`, `PS-SMART-001`, `PS-CUSTOMIZE-001`; `TEST-LIB-005` through `TEST-LIB-010` |
| Sessions/progress/completion | `DT-TRACK-001` through `DT-TRACK-008` | `FLOW-DT-TRACK-001`, `FLOW-DT-COMPLETE-001`, `FLOW-DT-REPEAT-001` | `PS-TRACK-001`, `PS-QUICKLOG-001`, `PS-PROGRESS-001`, `PS-TRACK-002`, `PS-COMPLETE-001`, `PS-REPEAT-001`, `PS-REOPEN-001`, `PS-MODE-001`; `TEST-TRACK-001` through `TEST-TRACK-008`, `TEST-TRACK-010` through `TEST-TRACK-017` |
| TV hierarchy/progress | `DT-TV-001` through `DT-TV-005` | `FLOW-DT-TV-001` | `PS-TV-001` through `PS-TV-003`; `TEST-TV-001` through `TEST-TV-010` |
| Ratings | `DT-RATING-001` through `DT-RATING-003` | `FLOW-DT-RATING-001` | `PS-RATING-001`; `TEST-RATING-001` through `TEST-RATING-004`, `TEST-TRACK-009`, `TEST-TRAKT-006` |
| Private notes/reviews | `DT-NOTE-001` | `FLOW-DT-NOTE-001` | `PS-NOTE-001`; `TEST-NOTE-001` through `TEST-NOTE-004`, `TEST-PRIVACY-003`, `TEST-PRIVACY-007`, `TEST-BACKUP-001` |
| Player | `DT-PLAYER-001` through `DT-PLAYER-008` | `FLOW-DT-PLAYER-001` | `PS-PLAYER-001`, `PS-PLAYER-002`, `PS-PLAYER-003`, `PS-PLAYER-POLICY-001`, `PS-PLAYER-RESUME-001`, `PS-PLAYER-REMOTE-001`, `PS-QUEUE-001`, `PS-DOWNLOAD-001`, `PS-PLAYBACK-001`, `PS-PLAYBACK-002`, `PS-AUDIO-001`; `TEST-PLAYER-001` through `TEST-PLAYER-016` |
| Planner | `DT-PLAN-001` through `DT-PLAN-007` | `FLOW-DT-PLAN-001` | `PS-PLAN-001`, `PS-PLAN-002`, `PS-ITINERARY-001`, `PS-PLAN-ENRICH-001`, `PS-EXPENSE-001`, `PS-PLAN-LIFECYCLE-001`, `PS-REMINDER-001`, `PS-RELEASE-001`, `PS-BUDGET-001`; `TEST-PLAN-001` through `TEST-PLAN-010` |
| Logbook | `DT-LOG-001` through `DT-LOG-005` | `FLOW-DT-LOG-001` | `PS-LOG-001`, `PS-STATS-001`; `TEST-LOG-001` through `TEST-LOG-007` |
| Import and restore | `DT-DATA-001` through `DT-DATA-007` | `FLOW-DT-IMPORT-TV-001`, `FLOW-DT-IMPORT-001`, `FLOW-DT-BACKUP-001` | `PS-IMPORT-001` through `PS-IMPORT-004`, `PS-JOB-001`, `PS-STORE-OP-001`, `PS-EXPORT-001`, `PS-BACKUP-001`, `PS-RESTORE-001`; `TEST-IMPORT-001` through `TEST-IMPORT-013`, `TEST-BACKUP-001` through `TEST-BACKUP-024`, `TEST-REPO-012` |
| Private iCloud | `DT-SYNC-002` through `DT-SYNC-006`, `DT-SYNC-010` | `FLOW-DT-CLOUD-001` | `PS-DEVICE-ACK-001`, `PS-CLOUD-001`, `PS-CLOUD-002`, `PS-CLOUD-PULL-001`, `PS-CONFLICT-001`, `PS-CLOUD-003`; `TEST-CLOUD-001` through `TEST-CLOUD-031`, `TEST-REPO-001` through `TEST-REPO-012` |
| Trakt | `DT-SYNC-007` through `DT-SYNC-010` | `FLOW-DT-TRAKT-001` | `PS-TRAKT-001` through `PS-TRAKT-003`; `TEST-TRAKT-001` through `TEST-TRAKT-012` |
| Delete/restore | `DT-LIB-010`, `DT-DATA-008`, `DT-SYNC-005` | `FLOW-DT-DELETE-001` | `PS-DELETE-001`, `PS-ERASE-001`, `PS-STORE-OP-001`, `PS-DEVICE-ACK-001`, `PS-CLOUD-002`, `PS-TRAKT-003`; `TEST-LIB-006`, `TEST-REPO-006`, `TEST-CLOUD-004`, `TEST-CLOUD-010`, `TEST-CLOUD-017` through `TEST-CLOUD-031`, `TEST-TRAKT-007`, `TEST-BACKUP-009`, `TEST-BACKUP-010`, `TEST-BACKUP-015`, `TEST-BACKUP-019`, `TEST-BACKUP-022`, `TEST-BACKUP-023`, `TEST-PRIVACY-009` through `TEST-PRIVACY-013` |

## Stable-ID ledger

| Group | IDs | Count |
|---|---|---:|
| Content and metadata | `DATA-CONTENT-001`, `DATA-RELATION-001`, `DATA-EXTERNAL-ID-001`, `DATA-PROVIDER-SNAPSHOT-001`, `DATA-PROVIDER-SHADOW-001`, `DATA-OVERRIDE-001` | 6 |
| Library and organization | `DATA-LIBRARY-ITEM-001`, `DATA-PILE-ENTRY-001`, `DATA-LIST-GROUP-001`, `DATA-LIST-001`, `DATA-LIST-ENTRY-001`, `DATA-SMART-RULE-001`, `DATA-TAG-001`, `DATA-CATEGORY-001`, `DATA-FIELD-DEF-001`, `DATA-FIELD-VALUE-001` | 10 |
| Tracking, rating, history | `DATA-TRACK-CONFIG-001`, `DATA-TRACK-SESSION-001`, `DATA-PROGRESS-EVENT-001`, `DATA-CHECKPOINT-001`, `DATA-CHECKPOINT-COMPLETION-001`, `DATA-JOURNAL-ENTRY-001`, `DATA-LOG-EVENT-001`, `DATA-RATING-EVENT-001`, `DATA-NOTE-001` | 9 |
| Podcast Player | `DATA-PODCAST-SHOW-001`, `DATA-PODCAST-EPISODE-001`, `DATA-PODCAST-SUBSCRIPTION-001`, `DATA-QUEUE-ENTRY-001`, `DATA-PLAYBACK-STATE-001`, `DATA-DOWNLOAD-ASSET-001`, `DATA-PLAYLIST-001` | 7 |
| Planner and attachments | `DATA-PLANNER-ENTRY-001`, `DATA-REMINDER-001`, `DATA-TRIP-001`, `DATA-ITINERARY-001`, `DATA-BUDGET-001`, `DATA-EXPENSE-001`, `DATA-ATTACHMENT-001` | 7 |
| Import, sync, settings | `DATA-IMPORT-ARTIFACT-001`, `DATA-IMPORT-SESSION-001`, `DATA-IMPORT-ROW-001`, `DATA-IMPORT-MUTATION-001`, `DATA-EXTERNAL-ACCOUNT-001`, `DATA-SYNC-CURSOR-001`, `DATA-CLOUD-PULL-STAGING-001`, `DATA-RELATIONSHIP-QUARANTINE-001`, `DATA-SYNC-OPERATION-001`, `DATA-SYNC-CONFLICT-001`, `DATA-OUTBOX-ENTRY-001`, `DATA-TOMBSTONE-001`, `DATA-DEVICE-STATE-001`, `DATA-DEVICE-REGISTRATION-001`, `DATA-BACKGROUND-TASK-001`, `DATA-RECOVERY-POINT-001`, `DATA-STORE-OPERATION-001`, `DATA-APP-SETTINGS-001`, `DATA-THEME-PAIR-001` | 19 |

Total durable data-owner IDs defined here: **58**. All use entity-specific
`DATA-*-001` names, matching the suite convention. New entity types receive a
new descriptive ID; existing IDs are never repurposed or renumbered.
