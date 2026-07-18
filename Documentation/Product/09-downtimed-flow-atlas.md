# DownTimed Flow Atlas

Status: normative destination-flow specification with a partial tracker
implementation
Reference date: 2026-07-12 (Asia/Dubai)
Platform: native SwiftUI for iPhone and iPad
Ownership: one person, one private library

Current runtime coverage includes the tracker/Pile fixture subset plus a
fixture-free production Core Data journey covering capture, start, Quick Log,
termination, relaunch, and persistence on iPhone and iPad, as recorded in the
canonical [agent handoff](../../docs/agent-handoff.md). A flow in this atlas is
not shipped merely because its specification or diagram exists.

## Purpose and authority

This document is the visual source of truth for every canonical `FLOW-DT-*`
journey defined by [03 DownTimed information
architecture](03-downtimed-information-architecture.md). It turns each compact
journey-map row into an executable product contract: trigger, preconditions,
success, alternate outcomes, failure, cancellation, retry or recovery, offline
behavior, interruption behavior, and durable ownership effects.

Read it with:

- [00 Scope and decisions](00-scope-and-decisions.md) for locked boundaries and
  `DEC-SCOPE-001`;
- [04 Domain and sync](04-downtimed-domain-and-sync.md) for entity ownership,
  tombstones, precedence, and conflict invariants;
- [05 Pseudocode](05-downtimed-pseudocode.md) for repository algorithms;
- [07 Accessibility and platform](07-accessibility-and-platform-matrix.md) for
  `AX-*` behavior; and
- [08 Test and release strategy](08-test-and-release-strategy.md) for
  executable `TEST-*` evidence.

If a diagram and an ownership invariant disagree, the invariant wins and the
diagram must be corrected. If a product surface is not represented here, it
cannot invent a second mutation path around the repository contract.

## Locked boundary

- The only application targets are iPhone and iPad.
- Every canonical fact belongs to one person in one account-scoped private
  library. There is no household, role, participant, family, shared workspace,
  shared CloudKit database, or `CKShare` path.
- There is no web or Mac flow in this atlas.
- Local commit is the user-visible success boundary. iCloud and Trakt are
  inspectable propagation adapters, not owners of the canonical library.
- Player and Planner are modeled at full depth but remain outside the
  user-approved tracker-first release-one milestone. Their deferral removes
  release entry points, never the data or flow contract.
- Cancel before commit is a no-op. Cancel after commit never pretends the commit
  vanished; it dismisses presentation while reporting queued consequences.
- An interruption before commit either preserves an explicit resumable draft or
  writes nothing. An interruption after commit resumes idempotent background
  work from its durable receipt.
- Offline use is a first-class path. Provider-only discovery may wait, but
  existing data, manual capture, tracking, history, export, and recovery remain
  usable locally.

## Diagram notation

| Notation | Meaning |
|---|---|
| Rounded or rectangular node | User-visible step, repository action, or durable state effect. |
| Diamond | Explicit decision with named branches; no hidden default is permitted. |
| `No-op` | No canonical entity, event, outbox entry, file, or provider cursor changes. |
| `Local commit` | One atomic account-scoped repository transaction with stable operation and child idempotency keys. |
| `Queued` | Local success is durable; network delivery remains pending and inspectable. |
| `Recovery` | A bounded retry, resume, repair, export, rollback, or conflict-review path that preserves evidence. |

Every canonical journey contract and primary diagram intentionally includes
failure and cancellation. Supporting ownership/projection diagrams inherit
those branches from their named parent journey rather than repeating them.

Every canonical journey additionally passes `PS-AX-001`, including `AX-TARGET-001`, `AX-TEXT-001`, `AX-SWITCH-001`, `AX-HAPTIC-001`,
`AX-ARTWORK-001`, and `AX-ASSIST-001`; it is not complete merely because its
visual happy path renders.

## Canonical flow index

| Area | Canonical flows |
|---|---|
| Launch and discovery | `FLOW-DT-ONBOARD-001`, `FLOW-DT-SEARCH-001`, `FLOW-DT-CAPTURE-001` |
| Organization and tracking | `FLOW-DT-TRIAGE-001`, `FLOW-DT-TRACK-001`, `FLOW-DT-TV-001`, `FLOW-DT-COMPLETE-001`, `FLOW-DT-REPEAT-001` |
| Authored history | `FLOW-DT-RATING-001`, `FLOW-DT-NOTE-001`, `FLOW-DT-LOG-001` |
| Advanced modules | `FLOW-DT-PLAYER-001`, `FLOW-DT-PLAN-001` |
| Data movement | `FLOW-DT-LIST-SEND-001`, `FLOW-DT-LIST-IMPORT-001`, `FLOW-DT-IMPORT-TV-001`, `FLOW-DT-IMPORT-001`, `FLOW-DT-TRAKT-001`, `FLOW-DT-CLOUD-001`, `FLOW-DT-BACKUP-001`, `FLOW-DT-DELETE-001` |
| Configuration and system entry | `FLOW-DT-SETTINGS-001`, `FLOW-DT-SYSTEM-001` |

## `FLOW-DT-ONBOARD-001` — Launch and private-library readiness

| Contract aspect | Normative behavior |
|---|---|
| Trigger | First launch, reset onboarding, or return after account/store state changed. |
| Preconditions | The dedicated protected onboarding-receipt location can be read, is confirmed absent, or reports typed protected/unreadable state. The canonical store root is untouched until a completed receipt is durable. |
| Happy path | Disclose ownership and the default-on private-iCloud intent, durably record the reviewed choice, then establish a usable local library and enter the shell. |
| Alternate path | Explicitly opt out and continue local-only, wait for hydration, restore a backup, or choose a reviewed account-binding action. |
| Failure and recovery | Before receipt publication, a failure leaves the canonical root untouched and offers bounded retry. After publication, preserve the source store, show a safe diagnostic, and offer the typed first-install, legacy-review, migration/recovery, protected-data, retry, export, or restore action. Never infer a missing receipt from unreadable protected data and never create or bind an empty replacement store. |
| Offline | Onboarding completes into a local library; iCloud is labeled unavailable or queued, never required. |
| Interruption | Before receipt publication, restart the required disclosure with no canonical mutation. After publication, resume first installation or store preparation without replaying the resolved sync choice. Optional category, migration-import, and first-capture setup begins only after the store is usable and may persist through canonical commands. |
| Cancel or no-op | Leaving disclosure before a choice writes nothing, touches no canonical-root artifact, and leaves replication blocked. Once enabled or opt-out is durably resolved, cancel affects only post-install optional setup and cannot reverse that choice. |
| Ownership effect | Resolve the private-iCloud preference through a device-local port under `DEC-SYNC-OPTOUT-001`. Another device retains its own preference. Disabling sync and deleting private-cloud data remain separate commands. Never create a product account, household, or shared-space record. |

```mermaid
flowchart TD
  %% FLOW-DT-ONBOARD-001
  OB0["First launch or reset"] --> OB1{"Protected onboarding receipt?"}
  OB1 -->|protected data unavailable| OB2L["Show temporary locked state; retry after unlock; do not touch canonical root"]
  OB2L --> OB1
  OB1 -->|unreadable or invalid| OB2["Explain receipt recovery; do not infer first launch"]
  OB2 --> OB3{"Retry or stop"}
  OB3 -->|retry| OB1
  OB3 -->|stop| OB6["No-op: close without mutation"]
  OB1 -->|absent| OB7D["Explain local ownership and disclose private iCloud is on by default"]
  OB1 -->|completed| OBP["Prepare canonical store through typed package factory"]
  OB7D --> OB7O{"Opt out explicitly?"}
  OB7O -->|yes| OB9C["Atomically publish protected opt-out receipt outside canonical root"]
  OB9C -->|success| OBP
  OB9C -->|failure| OB9F["Keep canonical root untouched; show retry; perform no cloud query"]
  OB9F -->|retry| OB9C
  OB7O -->|no| OB7C["Atomically publish protected enabled-default receipt outside canonical root"]
  OB7C -->|success| OBP
  OB7C -->|failure| OB7F["Keep canonical root untouched and replication blocked; show retry"]
  OB7F -->|retry| OB7C
  OBP -->|first install required| OBI["Publish first verified generation durably"]
  OBI --> OBP
  OBP -->|legacy, migration, recovery, or protected state| OBR["Show exact typed review/retry/recovery action"]
  OBR --> OBP
  OBP -->|ready| OB7{"Private iCloud state from completed receipt"}
  OB7 -->|ready| OB8["Hydrate or confirm empty"]
  OB7 -->|hydrating| OB8H["Show hydrating; prevent confirmed-empty or duplicate bulk import"]
  OB7 -->|opted out| OB9["Continue local-only and show opt-out status"]
  OB7 -->|unavailable or offline| OB9Q["Keep default-on intent queued; keep local app usable"]
  OB7 -->|restricted or signed out| OB9R["Keep local app usable; show exact account action and retained default-on intent"]
  OB7 -->|account changed| OB10["Quarantine prior binding and review choices"]
  OB8 --> OB11["Open usable local shell"]
  OB8H --> OB11
  OB9 --> OB11
  OB9Q --> OB11
  OB9R --> OB11
  OB10 --> OB11
  OB11 --> OB12{"Optional post-install setup?"}
  OB12 -->|categories| OB13["Choose categories through canonical command"]
  OB12 -->|migration import| OB14["Open staged import flow"]
  OB12 -->|first capture| OB15["Open capture flow"]
  OB12 -->|skip| OB16["Remain in usable shell"]
```

Trace links:

- Requirements: `DT-SHELL-003`, `DT-SYNC-002`, `DT-SYNC-006`, `DT-SYNC-011`
- Data: `DATA-DEVICE-STATE-001`, `DATA-APP-SETTINGS-001`
- Logic: `PS-BOOT-001`, `PS-CLOUD-PREFERENCE-001`, `PS-CLOUD-003`, `PS-RESTORE-001`
- Accessibility: `AX-NAV-001`, `AX-ERROR-001`, `AX-SYNC-001`, `AX-FOCUS-001`
- Tests: `TEST-SHELL-001`, `TEST-SHELL-002`, `TEST-CLOUD-005`, `TEST-CLOUD-011`, `TEST-CLOUD-032`, `TEST-AX-002`, `TEST-AX-006`

## `FLOW-DT-SEARCH-001` — Local and provider discovery

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Global search, scoped Library search, Spotlight handoff, or search from Add. |
| Preconditions | A local account namespace and readable local index exist; provider search is optional. |
| Happy path | Present stable local results first, distinguish provider candidates, and open the selected canonical item. |
| Alternate path | Start capture from a disclosed provider candidate, refine typed scope/filter, browse a category, or create a manual item; release one has no generic Trending lane under `DEC-SEARCH-001`. |
| Failure and recovery | Keep local results visible when a provider/index fails. Offer retry only for a classified retryable provider error; permanent authentication/policy/malformed-response failures retain continue-local/manual/cancel without retry. Index failure offers rebuild or manual capture. |
| Offline | Search local projections and cached provenance; provider-only discovery becomes a labeled unavailable section. |
| Interruption | Preserve query and scope per scene, but discard stale provider pages and restart them safely. |
| Cancel or no-op | Dismissal or an empty query writes nothing and returns focus to the invoking search control. |
| Ownership effect | Search reads projections and `ProviderSnapshot`; it creates no `LibraryItem` until capture commits. |

```mermaid
flowchart TD
  %% FLOW-DT-SEARCH-001
  SE0["Enter global or scoped query"] --> SE1{"Local index ready?"}
  SE1 -->|no| SE2["Keep query/draft; explain unavailable local index"]
  SE2 --> SE3{"Rebuild index, use manual capture, or cancel?"}
  SE3 -->|rebuild| SE2R["Start bounded index rebuild and preserve query"]
  SE2R --> SE1
  SE3 -->|manual capture| SE17
  SE3 -->|cancel| SE4["No-op: restore invoking focus"]
  SE1 -->|yes| SE5["Page account-scoped local results"]
  SE5 --> SE6{"Network available?"}
  SE6 -->|no| SE7["Show local and cached results; label provider offline"]
  SE6 -->|yes| SE8["Fetch provider candidates with provenance"]
  SE8 --> SE9{"Provider failure?"}
  SE9 -->|yes| SE9A{"Classified retryable?"}
  SE9A -->|yes| SE10{"Keep local results: bounded retry, continue locally, manual, or cancel?"}
  SE9A -->|no| SE10P{"Keep local results: continue locally, manual, or cancel; no retry"}
  SE10 -->|retry| SE8
  SE10 -->|continue locally| SE12
  SE10 -->|manual| SE17
  SE10 -->|cancel| SE4
  SE10P -->|continue locally| SE12
  SE10P -->|manual| SE17
  SE10P -->|cancel| SE4
  SE9 -->|no| SE11["Separate existing items from provider candidates"]
  SE7 --> SE12{"Interrupted or cancelled?"}
  SE11 --> SE12
  SE12 -->|cancel| SE4
  SE12 -->|interrupted| SE13["Keep query; discard stale provider page"]
  SE13 --> SE5
  SE12 -->|continue| SE14{"Open, capture, refine, or manual"}
  SE14 -->|open| SE15["Open canonical local item"]
  SE14 -->|capture| SE16["Hand candidate to capture; no write yet"]
  SE14 -->|refine| SE5
  SE14 -->|manual| SE17["Open manual capture draft"]
```

Trace links:

- Requirements: `DT-SHELL-002`, `DT-LIB-002`, `DT-LIB-003`, `DT-SYS-003`
- Data: `DATA-CONTENT-001`, `DATA-EXTERNAL-ID-001`, `DATA-PROVIDER-SNAPSHOT-001`, `DATA-LIBRARY-ITEM-001`
- Logic: `PS-QUERY-001`, `PS-IDENTITY-001`, `PS-CAPTURE-001`, `PS-SPOTLIGHT-001`
- Accessibility: `AX-BASE-001`, `AX-TEXT-002`, `AX-FOCUS-002`, `AX-VOICEOVER-001`, `AX-KEYBOARD-001`
- Tests: `TEST-LIB-001`, `TEST-LIB-002`, `TEST-LIB-003`, `TEST-LIB-014`, `TEST-PERF-003`, `TEST-AX-002`, `TEST-AX-005`

## `FLOW-DT-CAPTURE-001` — Resolve and commit one intentional capture

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Add, search candidate, main-app URL/ISBN/RSS entry, Files/Open In, App Intent, Shortcut, import handoff, or manual input. An inbound Share Extension is absent unless separately approved. |
| Preconditions | Input can be normalized into a draft and a destination/action can be chosen; network is optional for manual capture; identity and metadata policy follow `DEC-IDENTITY-002` and `DEC-META-001`. |
| Happy path | Resolve identity, commit one content/item graph, and apply exactly the chosen Pile/list/start/Quick Log action. |
| Alternate path | Open existing, merge after preview, keep separate with reason, save manually, or preserve an unresolved draft. |
| Failure and recovery | Field errors retain the draft; provider failure falls back to manual data; stale revision returns to duplicate review. |
| Offline | Manual/cached capture commits locally and queues enrichment; network-only lookup waits without creating a partial item. |
| Interruption | Security-scoped input and staged files are released; a declared safe draft may resume, otherwise nothing is written. |
| Cancel or no-op | Cancel before the atomic commit deletes temporary artifacts and creates no item, placement, session, event, or outbox work. |
| Ownership effect | `ContentRecord` owns identity/metadata; `LibraryItem`, placement, session, and LogEvent remain separate explicit owners. |

```mermaid
flowchart TD
  %% FLOW-DT-CAPTURE-001
  CA0["Receive capture input"] --> CA1{"Input usable?"}
  CA1 -->|no| CA2["Explain field or file error; retain safe draft"]
  CA2 --> CA3{"Retry, manual fallback, or cancel"}
  CA3 -->|retry| CA1
  CA3 -->|manual| CA4["Build manual draft"]
  CA3 -->|cancel| CA5["No-op: release temporary access and files"]
  CA1 -->|yes| CA6{"Online enrichment available?"}
  CA6 -->|no| CA4
  CA6 -->|yes| CA7["Normalize candidate and provenance"]
  CA4 --> CA8["Resolve exact and probable identity"]
  CA7 --> CA8
  CA8 --> CA9{"Identity decision"}
  CA9 -->|open existing| CA10["No-op: open canonical item"]
  CA9 -->|merge| CA11["Preview reversible merge"]
  CA9 -->|keep separate| CA12["Record distinct-instance reason"]
  CA9 -->|new| CA13["Choose destination and optional action"]
  CA11 --> CA13
  CA12 --> CA13
  CA13 --> CA14{"Cancel or interruption before commit?"}
  CA14 -->|cancel| CA5
  CA14 -->|interrupted| CA15["Persist declared draft or write nothing"]
  CA15 --> CA3
  CA14 -->|continue| CA16["Atomic local content, item, and chosen-child commit"]
  CA16 --> CA17{"Commit result"}
  CA17 -->|success| CA18["Show receipt; queue optional enrichment and sync"]
  CA17 -->|stale base| CA8
  CA17 -->|failure| CA2
```

Trace links:

- Requirements: `DT-SHELL-002`, `DT-LIB-002`, `DT-LIB-003`, `DT-LIB-004`
- Data: `DATA-CONTENT-001`, `DATA-EXTERNAL-ID-001`, `DATA-OVERRIDE-001`, `DATA-LIBRARY-ITEM-001`, `DATA-PILE-ENTRY-001`, `DATA-LIST-ENTRY-001`, `DATA-TRACK-SESSION-001`, `DATA-LOG-EVENT-001`
- Logic: `PS-CAPTURE-001`, `PS-IDENTITY-001`, `PS-IDENTITY-002`, `PS-METADATA-001`, `PS-TXN-001`
- Accessibility: `AX-FOCUS-001`, `AX-FOCUS-002`, `AX-IMPORT-001`, `AX-ERROR-001`, `AX-COGNITIVE-001`
- Tests: `TEST-LIB-001` through `TEST-LIB-004`, `TEST-REPO-001`, `TEST-REPO-008`, `TEST-SYSTEM-004`, `TEST-AX-002`

## `FLOW-DT-TRIAGE-001` — Move Pile and list placements

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Open Pile, select one or many entries, or invoke move/copy/file actions from item detail. |
| Preconditions | Selected placement and destination still exist at the loaded revisions. |
| Happy path | Add, move, copy, complete, hide, or remove only the intended `PileEntry` or `ListEntry`. |
| Alternate path | Create a list, keep in Pile while adding to a list, reorder, or leave selection unchanged. |
| Failure and recovery | Stale selection reloads affected entries; invalid destination remains selected for correction; rank conflict repairs deterministically. |
| Offline | Full triage works locally and queues resulting set/rank operations for private sync. |
| Interruption | Uncommitted multi-selection is scene-local; committed child operations retain stable IDs and resume propagation. |
| Cancel or no-op | Cancel, deselect, or choose the current placement only restores focus; it does not touch lifecycle, progress, or Logbook. |
| Ownership effect | Mutate placement entities only. `LibraryItem`, tracking sessions, history, and content metadata do not change implicitly. |

```mermaid
flowchart TD
  %% FLOW-DT-TRIAGE-001
  TR0["Pile or list selection"] --> TR1{"Placement revisions valid?"}
  TR1 -->|no| TR2["Reload affected placements and preserve selection where valid"]
  TR2 --> TR3{"Retry or cancel"}
  TR3 -->|retry| TR1
  TR3 -->|cancel| TR4["No-op: clear transient selection"]
  TR1 -->|yes| TR5{"Choose placement action"}
  TR5 -->|add| TR5A["Prepare add to exact Todo/Collection destination without implicit source removal"]
  TR5 -->|move| TR6["Prepare remove source plus add destination"]
  TR5 -->|copy| TR7["Prepare add destination only"]
  TR5 -->|file| TR8["Prepare explicit Pile removal"]
  TR5 -->|reorder| TR9["Prepare stable rank operation"]
  TR5 -->|complete or uncomplete| TR5C["Prepare exact manual ListEntry completion event; Smart result remains derived/read-only"]
  TR5 -->|hide or unhide| TR5H["Prepare exact entry-local visibility change"]
  TR5 -->|remove placement| TR5R["Prepare removal of only the selected PileEntry or ListEntry"]
  TR5 -->|cancel| TR4
  TR5A --> TR10
  TR6 --> TR10{"Offline or interrupted?"}
  TR7 --> TR10
  TR8 --> TR10
  TR9 --> TR10
  TR5C --> TR10
  TR5H --> TR10
  TR5R --> TR10
  TR10 -->|offline| TR11["Continue locally; queue sync"]
  TR10 -->|interrupted| TR12["Discard uncommitted selection command"]
  TR12 --> TR4
  TR10 -->|ready| TR13["Atomic placement or entry-state-only commit"]
  TR11 --> TR13
  TR13 --> TR14{"Conflict or failure?"}
  TR14 -->|rank conflict| TR15["Repair deterministic order and retry"]
  TR15 --> TR13
  TR14 -->|stale destination or entry base| TR2
  TR14 -->|validation or storage failure| TR15F["Keep valid selection; explain correction/retry without partial entry mutation"]
  TR15F --> TR5
  TR14 -->|no| TR16["Show changed placement; keep item history unchanged"]
```

Trace links:

- Requirements: `DT-LIB-001`, `DT-LIB-005`, `DT-LIB-006`, `DT-LIB-009`
- Data: `DATA-PILE-ENTRY-001`, `DATA-LIST-GROUP-001`, `DATA-LIST-001`, `DATA-LIST-ENTRY-001`, `DATA-TAG-001`, `DATA-LIBRARY-ITEM-001`
- Logic: `PS-PILE-001`, `PS-LIST-001`, `PS-RANK-001`, `PS-TXN-001`
- Accessibility: `AX-ACTION-001`, `AX-FOCUS-002`, `AX-KEYBOARD-001`, `AX-VOICECONTROL-001`
- Tests: `TEST-LIB-005`, `TEST-LIB-006`, `TEST-LIB-007`, `TEST-REPO-009`, `TEST-AX-004`, `TEST-AX-005`

## `FLOW-DT-TRACK-001` — Start, progress, and change tracking mode

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Start from item detail/Enjoying, Pause, Resume, or Cancel Empty from session detail, invoke Quick Log, record progress, or change the tracking mode. |
| Preconditions | The item is not purged; start/lifecycle/asserted-progress commands carry the item/session projection base; a Start command enforces at most one current active-or-paused session; Pause accepts only active, Resume accepts only paused, and Cancel Empty accepts active or paused only when mode is `.justEnjoying` and the canonical progress basis is exactly `.emptyV1`; mode units/options validate. |
| Happy path | Commit a new active session/configuration, one mode-specific event, one active-to-paused/paused-to-active lifecycle event, or one empty-session cancellation and rebuild the authoritative session and Enjoying projections. A paused session remains the item's exclusive current session; a cancelled session remains immutable history but releases that claim. |
| Alternate path | `Log Now` captures one clock/timezone observation and creates today's date-only occurrence. `Choose Date…` creates the selected date-only occurrence without a persistent session. Existing true-instant history remains an instant; mode change versions configuration without reinterpreting history. Pause, Resume, and Cancel Empty are separate commands and none creates Logbook history. |
| Failure and recovery | A same-store concurrent Start returns the existing current session. Distinct offline starts preserve both attempts, project at most one provisional current session, and open repair. A future Quick Log date returns a typed durable failure, writes no event, and preserves the exact command result for replay; the native editor retains the selected day for correction. Pause/Resume validate session lifecycle revision, then progress revision, then progress digest, then valid source state. Cancel Empty performs those same checks before mode and exact-emptiness eligibility; any mismatch reloads authoritative detail without a partial transition. Invalid units/checkpoints keep the editor open. |
| Offline | Every mode and lifecycle transition records locally. Compatible counter deltas retain signed raw input for deterministic merge, while absolute/correction values retain the confirmed base. Delivery intent is created only for an eligible adapter; with none eligible, Pause/Resume/Cancel Empty commit without an outbox entry. |
| Interruption | A committed event returns its prior receipt on retry; an uncommitted editor preserves a safe draft or writes nothing. |
| Cancel or no-op | Cancel Start, mode change, progress editor, or the Cancel Session confirmation leaves session, configuration, and history exactly unchanged. Pause/Resume have no backdating editor or intermediate confirmation state to persist. |
| Ownership effect | `TrackingSession` owns occurrence lifecycle; `SessionLifecycleEvent` records the transition. Configuration, progress, journal, checkpoint, and LogEvent facts remain distinct, and Pause/Resume/Cancel Empty never append a LogEvent. |

```mermaid
flowchart TD
  %% FLOW-DT-TRACK-001
  TK0["Start, Pause, Resume, Cancel Empty, Quick Log, progress, or mode change"] --> TK1{"Item and base revision valid?"}
  TK1 -->|no| TK2["Explain stale or unavailable item; reload"]
  TK2 --> TK3{"Retry or cancel"}
  TK3 -->|retry| TK1
  TK3 -->|cancel| TK4["No-op: restore invoking focus"]
  TK1 -->|yes| TK5{"Tracking command"}
  TK5 -->|start| TK6{"Current active-or-paused session exists?"}
  TK6 -->|yes| TK7["Open existing session; no duplicate start"]
  TK6 -->|no| TK8["Validate mode and prepare new session"]
  TK5 -->|Quick Log| TK9{"Log Now or Choose Date…?"}
  TK9 -->|Log Now| TK24["Capture one instant/timezone pair; derive today's LocalDate"]
  TK9 -->|Choose Date…| TK25["Present native date-only editor bounded through today"]
  TK24 --> TK26["Validate LocalDate and TimeZoneID; prepare date-only LogEvent"]
  TK25 -->|Log| TK26
  TK25 -->|cancel| TK4
  TK5 -->|progress| TK10["Validate mode-specific event"]
  TK5 -->|change mode| TK11["Prepare new configuration version"]
  TK5 -->|Pause or Resume| TK21["Validate session revision, then progress revision/digest, then source state"]
  TK5 -->|Cancel Empty| TK23["Validate session/progress bases, active-or-paused state, Just Enjoying mode, then exact empty basis"]
  TK5 -->|cancel| TK4
  TK8 --> TK12{"Offline or interrupted?"}
  TK26 --> TK12
  TK10 --> TK12
  TK11 --> TK12
  TK21 --> TK22["Prepare one typed lifecycle event; preserve occurredAt; no LogEvent"]
  TK23 --> TK22
  TK22 --> TK12
  TK12 -->|offline| TK13["Continue local-first; queue only eligible delivery"]
  TK12 -->|interrupted| TK14["Keep safe editor draft or write nothing"]
  TK14 --> TK3
  TK12 -->|ready| TK15["Atomic session, event, and projection commit"]
  TK13 --> TK15
  TK15 --> TK16{"Commit result"}
  TK16 -->|success| TK17["Show Enjoying state and operation receipt"]
  TK16 -->|same operation| TK18["Return prior receipt; append nothing"]
  TK16 -->|distinct concurrent start| TK19["Project one provisional current session; retain both attempts"]
  TK19 --> TK20["Expose aggregate repair; never keep two current sessions"]
  TK16 -->|stale assertion or failure| TK2
```

### Date-only Quick Log subflow

```mermaid
flowchart TD
  QL0["Visible Quick Log actions"] --> QL1{"Action"}
  QL1 -->|Log Now| QL2["Atomically capture recorded instant and selecting timezone"]
  QL2 --> QL3["Derive proleptic-Gregorian LocalDate in that timezone"]
  QL1 -->|Choose Date…| QL4["Open native date-only sheet or anchored adaptive popover"]
  QL4 -->|Cancel| QLN["Dismiss; restore invoking focus; write nothing"]
  QL4 -->|Log| QL5["Keep selected LocalDate plus selecting TimeZoneID"]
  QL3 --> QL6["Reserve command ID and exact payload digest"]
  QL5 --> QL6
  QL6 --> QL7{"Selected day is today or earlier in selecting timezone?"}
  QL7 -->|no| QLF["Persist typed failure; no LogEvent; keep editor draft"]
  QL7 -->|yes| QL8["Commit one LogEvent with date-only occurrence and exact recordedAt"]
  QL8 --> QL9["Group by stored year/month/day; never synthesize midnight or noon"]
  QL9 --> QL10["Strictly validate receipt; refresh Logbook"]
  QLF --> QL11["Exact retry replays failure even after the day changes"]
```

### Pause/Resume lifecycle subflow

```mermaid
flowchart TD
  PR0["Native Pause Session or Resume Session action"] --> PR1["Build its distinct command; source .app; occurredAt = injected now"]
  PR1 --> PR2["Replay matching command receipt or reject command-ID reuse"]
  PR2 --> PR3{"Session lifecycle revision matches?"}
  PR3 -->|no| PRF["Reload authoritative session; commit nothing"]
  PR3 -->|yes| PR4{"Progress revision matches?"}
  PR4 -->|no| PRF
  PR4 -->|yes| PR5{"Canonical progress digest matches?"}
  PR5 -->|no| PRF
  PR5 -->|yes| PR6{"Valid source state?"}
  PR6 -->|Pause from active| PR7["Set paused; keep exclusive current-session claim"]
  PR6 -->|Resume from paused| PR8["Set active; keep exclusive current-session claim"]
  PR6 -->|no| PRF
  PR7 --> PR9["Lifecycle event ID = command UUID in typed event namespace"]
  PR8 --> PR9
  PR9 --> PR10["Preserve occurredAt exactly; impose no wall-clock ordering rule"]
  PR10 --> PR11{"Any eligible delivery adapter?"}
  PR11 -->|yes| PR12["Append eligible destination intent"]
  PR11 -->|no| PR13["Create no outbox entry"]
  PR12 --> PR14["Atomic session + lifecycle event + immutable receipt commit"]
  PR13 --> PR14
  PR14 --> PR15["Patch direct detail from receipt; refresh Enjoying only; Logbook unchanged"]
```

### Cancel Empty Session lifecycle subflow

```mermaid
flowchart TD
  CE0["Cancel Session"] --> CE1["Show destructive confirmation; explain LibraryItem and cancelled occurrence are retained"]
  CE1 -->|dismiss| CEN["Restore focus; write nothing"]
  CE1 -->|confirm| CE2["Build distinct CancelEmptyTracking command; source .app; occurredAt = injected now"]
  CE2 --> CE3["Replay exact receipt or reject command-ID reuse"]
  CE3 --> CE4{"Session lifecycle revision matches?"}
  CE4 -->|no| CEF["Reload authoritative session; commit nothing"]
  CE4 -->|yes| CE5{"Progress revision matches?"}
  CE5 -->|no| CEF
  CE5 -->|yes| CE6{"Canonical progress digest matches?"}
  CE6 -->|no| CEF
  CE6 -->|yes| CE7{"State is active or paused?"}
  CE7 -->|no| CEF
  CE7 -->|yes| CE8{"Mode is Just Enjoying?"}
  CE8 -->|no| CEF
  CE8 -->|yes| CE9{"Progress basis is exactly empty v1?"}
  CE9 -->|no| CEF
  CE9 -->|yes| CE10["Append one TrackingSessionCancelled lifecycle event; checked revision increment"]
  CE10 --> CE11["Keep LibraryItem and cancelled session; release current-session claim"]
  CE11 --> CE12["No LogEvent; no placeholder outbox when no adapter is eligible"]
  CE12 --> CE13["Patch direct cancelled-session detail; clear item current session; refresh Enjoying"]
```

For an empty progress projection, PR5 hashes the exact UTF-8 bytes
`com.downtimed.progress-projection/v1\n{"events":[]}` and compares the locked
SHA-256 value
`b507ed3e2ff8baf0142fb25591bbfbefb92e0215b8d7904d31aa85862dc68ea9`.
The UI provides no lifecycle backdating control; preserving `occurredAt` is
provenance and does not introduce timestamp ordering.

### Five tracking-mode subflow

```mermaid
flowchart LR
  TM0["Validated tracking intent"] --> TM1{"Mode"}
  TM1 -->|Just Enjoying| TM2["Session lifecycle only; no invented quantity"]
  TM1 -->|Quick Log| TM3["One LocalDate LogEvent; no persistent session or fabricated time"]
  TM1 -->|Simple Counter| TM4["ProgressEvent with signed raw delta, or base-bound asserted/corrected value"]
  TM1 -->|Keep a Journal| TM5["Ordered JournalEntry with effective and recorded times"]
  TM1 -->|Check Things Off| TM6["CheckpointCompletion against versioned checkpoint identity"]
  TM2 --> TM7["Rebuild Enjoying projection"]
  TM3 --> TM8["Rebuild Logbook projection"]
  TM4 --> TM7
  TM5 --> TM7
  TM6 --> TM7
  TM7 --> TM9{"Configuration changed later?"}
  TM8 --> TM9
  TM9 -->|yes| TM10["Create new configuration version; preserve interpretation of old events"]
  TM9 -->|no| TM11["Keep current version"]
```

Trace links:

- Requirements: `DT-TRACK-001` through `DT-TRACK-006`, `DT-TRACK-008`
- Data: `DATA-TRACK-CONFIG-001`, `DATA-TRACK-SESSION-001`, `DATA-TRACK-LIFECYCLE-EVENT-001`, `DATA-PROGRESS-EVENT-001`, `DATA-JOURNAL-ENTRY-001`, `DATA-CHECKPOINT-001`, `DATA-CHECKPOINT-COMPLETION-001`, `DATA-LOG-EVENT-001`
- Logic: `PS-TRACK-001`, `PS-QUICKLOG-001`, `PS-PROGRESS-001`, `PS-TRACK-002`, `PS-MODE-001`
- Accessibility: `AX-PROGRESS-001`, `AX-ACTION-001`, `AX-VOICEOVER-001`, `AX-ERROR-001`
- Tests: `TEST-TRACK-001` through `TEST-TRACK-006`, `TEST-TRACK-011` through `TEST-TRACK-017`, `TEST-REPO-002`, `TEST-REPO-011`, `TEST-REPO-013`, `TEST-AX-002`

## `FLOW-DT-TV-001` — Episode, season, spoiler, and caught-up state

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Open a show/season/episode, mark one episode, mark watched through here, undo a range, or refresh releases. |
| Preconditions | Episode identity/order policy is explicit; affected range and specials/unaired policy can be previewed; air-date eligibility has a declared provider/storefront timezone and calendar or remains unknown. |
| Happy path | Commit explicit child events and derive season/show progress, next episode, and caught-up state. |
| Alternate path | Skip, backdate, repeat, exclude specials/unaired episodes, reveal a spoiler, or keep ambiguous provider ordering unchanged. |
| Failure and recovery | Ambiguous identity/order or release-zone provenance blocks a confident availability result; stale range rebuilds preview; provider refresh failure retains local hierarchy. Missing durations remain explicit partial/indeterminate estimates. |
| Offline | Existing hierarchy and completion events remain fully usable; release refresh waits without changing caught-up history. |
| Interruption | A range parent resumes by stable child IDs; already committed children are not duplicated. |
| Cancel or no-op | Cancel range preview or spoiler reveal writes no event and does not change stored metadata or privacy policy. |
| Ownership effect | Episode events own history; series/season progress and next/caught-up are rebuildable projections, not mutable flags. Remaining time owns known duration plus unknown-episode count/completeness, never an invented scalar. |

```mermaid
flowchart TD
  %% FLOW-DT-TV-001
  TV0["Episode, season, or show action"] --> TV1{"Identity and order policy valid?"}
  TV1 -->|no| TV2["Show ambiguity; preserve local hierarchy"]
  TV2 --> TV3{"Repair, refresh, or cancel"}
  TV3 -->|repair| TV1
  TV3 -->|refresh online| TV4["Fetch provider snapshot without overwriting history"]
  TV3 -->|cancel| TV5["No-op: leave events and spoiler state unchanged"]
  TV4 --> TV1
  TV1 -->|yes| TV6{"Action scope"}
  TV6 -->|episode| TV7["Prepare one completion, skip, correction, or repeat event"]
  TV6 -->|range| TV8["Preview affected episodes, specials, unaired, prior history"]
  TV6 -->|reveal| TV9["Reveal presentation only; no metadata mutation"]
  TV6 -->|cancel| TV5
  TV8 --> TV10{"Confirm range?"}
  TV10 -->|no| TV5
  TV10 -->|yes| TV11["Prepare stable child events under one parent operation"]
  TV7 --> TV12{"Offline or interrupted?"}
  TV11 --> TV12
  TV12 -->|offline| TV13["Commit locally and queue sync"]
  TV12 -->|interrupted| TV14["Resume remaining child IDs from durable ledger"]
  TV14 --> TV12
  TV12 -->|ready| TV15["Atomic child-event publication"]
  TV13 --> TV15
  TV15 --> TV16{"Conflict or failure?"}
  TV16 -->|stale preview| TV8
  TV16 -->|failure| TV2
  TV16 -->|success| TV17["Rebuild episode, season, show, next, and caught-up projections"]
```

### TV progress and spoiler projection subflow

```mermaid
flowchart LR
  TP0["Content hierarchy plus explicit episode events"] --> TP1["Compare air-date LocalDate with release-zone asOfLocalDate"]
  TPA0["Query Instant plus provider/storefront timezone and calendar"] --> TP1
  TP1 --> TP2["Derive episode disposition"]
  TP2 --> TP3["Aggregate season progress"]
  TP3 --> TP4["Aggregate show progress and caught-up state"]
  TP4 --> TPD0["Sum known remaining duration; expose unknown count and completeness"]
  TPD0 --> TP5["Select next eligible episode"]
  TP5 --> TP6{"Spoiler policy hides this field?"}
  TP6 -->|yes| TP7["Redact title, summary, artwork, spoken label, index, and notification"]
  TP6 -->|no| TP8["Present provider field with provenance"]
  TP7 --> TP9["Expose progress using neutral numbering and text"]
  TP8 --> TP9
  TP9 --> TP10{"New season arrives?"}
  TP10 -->|yes| TP11["Recompute current caught-up state; retain historical caught-up event"]
  TP10 -->|no| TP12["Keep projection watermark"]
```

Trace links:

- Requirements: `DT-TV-001` through `DT-TV-005`
- Data: `DATA-CONTENT-001`, `DATA-RELATION-001`, `DATA-EXTERNAL-ID-001`, `DATA-CHECKPOINT-001`, `DATA-CHECKPOINT-COMPLETION-001`, `DATA-LOG-EVENT-001`
- Logic: `PS-TV-001`, `PS-TV-002`, `PS-TV-003`, `PS-IDENTITY-001`
- Accessibility: `AX-TV-001`, `AX-ACTION-002`, `AX-PROGRESS-001`, `AX-PRIVACY-001`
- Tests: `TEST-TV-001` through `TEST-TV-010`, `TEST-REPO-011`, `TEST-AX-010`, `TEST-FAULT-006`, `TEST-FAULT-009`

## `FLOW-DT-COMPLETE-001` — Finish without destroying partial progress

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Finish action on an active or selected tracking occurrence. |
| Preconditions | Session lifecycle revision and exact progress projection revision/digest are the bases the person confirmed; the terminal candidate and optional Logbook intent have stable IDs. |
| Happy path | Commit end-at-current or explicit fill-and-finish as a provisional terminal candidate and acknowledge local completion immediately. Finalize one terminal generation and optionally append exactly one semantic LogEvent after the exact accepted candidate-set closure/resolution gate; local success never waits for every registered device ACK. |
| Alternate path | Backdate, finish without Logbook publication when policy allows, or correct an already-ended occurrence separately. |
| Failure and recovery | Stale progress reloads the decision dialog; distinct concurrent terminal transitions preserve both attempts and resolve to one terminal generation; duplicate retry returns the prior receipt; invalid date remains editable. |
| Offline | Completion commits locally with its lifecycle/progress base and reports saved/provisional without any all-device ACK. Private-cloud work queues; Logbook finalization and provider delivery remain deferred only until the exact accepted candidate set can close, rather than blocking the person's completion action. |
| Interruption | Before confirmation writes nothing; after the candidate commit, stable resolver/outbox work resumes without re-ending, finalizing two winners, or duplicating history. |
| Cancel or no-op | Cancel preserves active session and exact partial numerator/total snapshot. |
| Ownership effect | Session lifecycle and optional fill commit together as a terminal candidate; terminal resolution later owns the one active LogEvent and provider activation. No forced 100 percent. |

```mermaid
flowchart TD
  %% FLOW-DT-COMPLETE-001
  CP0["Finish action"] --> CP1{"Active or correctable session found?"}
  CP1 -->|no| CP2["Explain current state; offer reload or correction flow"]
  CP2 --> CP3{"Retry or cancel"}
  CP3 -->|retry| CP1
  CP3 -->|cancel| CP4["No-op: keep session and progress unchanged"]
  CP1 -->|yes| CP5{"Progress partial?"}
  CP5 -->|yes| CP6{"Finish at current, fill and finish, or cancel"}
  CP6 -->|cancel| CP4
  CP6 -->|current| CP7["Preserve numerator and total snapshot"]
  CP6 -->|fill| CP8["Append explicit base-bound fill ProgressEvent"]
  CP5 -->|no| CP9["Prepare ended-session event"]
  CP7 --> CP9
  CP8 --> CP9
  CP9 --> CP10{"Add Logbook occurrence?"}
  CP10 -->|no| CP11["Prepare session end only"]
  CP10 -->|yes| CP12["Prepare stable terminal Logbook intent; do not publish yet"]
  CP11 --> CP13{"Offline or interrupted?"}
  CP12 --> CP13
  CP13 -->|offline| CP14["Commit locally; queue cloud but block terminal provider intent"]
  CP13 -->|interrupted before commit| CP4
  CP13 -->|ready| CP15["Atomic terminal-candidate commit"]
  CP14 --> CP15
  CP15 --> CP16{"Result"}
  CP16 -->|duplicate retry| CP17["Return prior receipt; append nothing"]
  CP16 -->|stale| CP5
  CP16 -->|distinct concurrent terminal| CP19["Retain every attempt and open one aggregate resolution"]
  CP16 -->|candidate committed| CP20["Acknowledge local completion as saved/provisional; do not publish Logbook/provider winner"]
  CP19 --> CP20B["Publish or load exact candidate-set barrier through durable control-epoch transition"]
  CP20 --> CP20B
  CP20B --> CP20C{"Exact accepted candidate-set closure proven and epoch unsuperseded?"}
  CP20C -->|no| CP20D["Stay locally complete/provisional; retry closure or republish when a new candidate supersedes the barrier"]
  CP20D --> CP20B
  CP20C -->|yes| CP20A{"Exactly one candidate causally dominates every known attempt?"}
  CP20A -->|no| CP21
  CP20A -->|yes| CP22["Finalize one terminal generation and one optional LogEvent; activate winner provider intent"]
  CP21["Require explicit choice naming every incomparable candidate"] --> CP21A{"Candidate-set barrier and epoch still exact after choice?"}
  CP21A -->|no| CP20B
  CP21A -->|yes| CP22
  CP22 --> CP18["Show settled ended state and separate sync status"]
```

Required child paths keep local acknowledgement separate from settlement: no
other device, a second device offline, a retired/non-required device, a late
candidate before closure, a late candidate after closure, incomparable
candidates, and response loss. None may require an all-device ACK to preserve
the local completion, and none may publish two active Logbook occurrences.

Trace links:

- Requirements: `DT-TRACK-001`, `DT-TRACK-007`, `DT-LOG-001`
- Data: `DATA-TRACK-SESSION-001`, `DATA-PROGRESS-EVENT-001`, `DATA-LOG-EVENT-001`, `DATA-OUTBOX-ENTRY-001`
- Logic: `PS-COMPLETE-001`, `PS-PROGRESS-001`, `PS-TXN-001`
- Accessibility: `AX-FOCUS-001`, `AX-PROGRESS-001`, `AX-FOCUS-002`, `AX-VOICEOVER-002`
- Tests: `TEST-TRACK-007`, `TEST-TRACK-012`, `TEST-TRACK-013`, `TEST-LOG-003`, `TEST-REPO-002`, `TEST-REPO-011`, `TEST-AX-009`

## `FLOW-DT-REPEAT-001` — Repeat or correct an ended occurrence

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Rewatch, reread, replay, relisten, resume-after-end, or correct an accidental ending. |
| Preconditions | The original ended session/event exists and its identity can remain immutable. |
| Happy path | A genuine repeat creates one new linked session/event. Accidental-ending reopen atomically appends audited compensation and creates exactly one linked successor while preserving the ended session. |
| Alternate path | Open the old occurrence read-only. History-only metadata/event correction belongs to `FLOW-DT-LOG-001`; it is not an accidental-ending reopen. |
| Failure and recovery | Concurrent repeat resolves to the already-created successor by operation ID; stale source reloads; invalid link is repairable. |
| Offline | A genuine-repeat successor or the compensation-plus-successor reopen commits locally and queues adapter work without waiting. |
| Interruption | Retry uses the same operation and successor identity; it never creates another repeat/successor or reactivates the ended session. |
| Cancel or no-op | Cancel before commit leaves the ended occurrence and all projections unchanged. |
| Ownership effect | Ended sessions stay ended. Accidental-ending reopen changes effective history only through compensation and owns exactly one separate linked successor; progress, rating, and LogEvent histories remain distinct. |

```mermaid
flowchart TD
  %% FLOW-DT-REPEAT-001
  RP0["Repeat, resume after end, or correct ending"] --> RP1{"Ended source exists?"}
  RP1 -->|no| RP2["Explain missing source; offer reload"]
  RP2 --> RP3{"Retry or cancel"}
  RP3 -->|retry| RP1
  RP3 -->|cancel| RP4["No-op: preserve original history"]
  RP1 -->|yes| RP5{"Intent"}
  RP5 -->|new experience| RP6["Prepare successor session with new ID and source link"]
  RP5 -->|accidental ending| RP7["Prepare audited compensation plus one linked successor; keep ended session inactive"]
  RP5 -->|view only| RP8["Open original read-only; no-op"]
  RP5 -->|cancel| RP4
  RP6 --> RP9{"Offline or interrupted?"}
  RP7 --> RP9
  RP9 -->|offline| RP10["Continue local-first and queue delivery"]
  RP9 -->|interrupted| RP11["Retry the same operation and intended successor identity"]
  RP11 --> RP9
  RP9 -->|ready| RP12["Atomic repeat successor or compensation-plus-successor commit"]
  RP10 --> RP12
  RP12 --> RP13{"Commit result"}
  RP13 -->|duplicate operation| RP14["Return existing successor or compensation-plus-successor receipt"]
  RP13 -->|stale source| RP1
  RP13 -->|failure| RP2
  RP13 -->|success| RP16{"Committed intent"}
  RP16 -->|new experience| RP15["Show new active occurrence; retain old event unchanged"]
  RP16 -->|accidental-ending reopen| RP17["Show corrected effective history and new active successor; ended session stays immutable/inactive"]
```

Trace links:

- Requirements: `DT-TRACK-001`, `DT-LOG-001`, `DT-LOG-004`
- Data: `DATA-TRACK-SESSION-001`, `DATA-PROGRESS-EVENT-001`, `DATA-LOG-EVENT-001`, `DATA-RATING-EVENT-001`
- Logic: `PS-REPEAT-001`, `PS-REOPEN-001`, `PS-TRACK-001`, `PS-TXN-001`
- Accessibility: `AX-ACTION-002`, `AX-COGNITIVE-001`, `AX-FOCUS-002`
- Tests: `TEST-TRACK-008`, `TEST-TRACK-010`, `TEST-LOG-004`, `TEST-REPO-002`, `TEST-AX-003`

## `FLOW-DT-RATING-001` — Set, correct, or clear a private rating

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Rating editor from item detail, completion, Logbook, or provider-conflict review. |
| Preconditions | Target exists; scale/value or cleared state validates; base revision and effective date are explicit. |
| Happy path | Append an auditable `RatingEvent` retaining raw scale/value and update the normalized current projection. |
| Alternate path | Backdate, correct, clear, keep local/provider values separate, or accept an explicit conflict resolution under `DEC-RATING-001`. |
| Failure and recovery | Unsupported scale remains unresolved rather than fabricated; stale base returns a field conflict; retry deduplicates. |
| Offline | Local rating commits and provider/iCloud work queues; unchanged normalized values are not pushed synthetically. |
| Interruption | An uncommitted editor retains a safe draft; committed operation retries return the same event receipt. |
| Cancel or no-op | Cancel writes no event; clearing is an explicit auditable event and is not treated as cancel or numeric zero. |
| Ownership effect | Rating history belongs to `RatingEvent`; Trakt/provider shadow and display projection never overwrite source evidence. |

```mermaid
flowchart TD
  %% FLOW-DT-RATING-001
  RA0["Open private rating editor"] --> RA1{"Target, scale, and base valid?"}
  RA1 -->|no| RA2["Explain invalid value or stale base; preserve draft"]
  RA2 --> RA3{"Repair, reload, or cancel"}
  RA3 -->|repair| RA1
  RA3 -->|reload| RA4["Show local, base, and provider evidence"]
  RA3 -->|cancel| RA5["No-op: append no RatingEvent"]
  RA4 --> RA1
  RA1 -->|yes| RA6{"Action"}
  RA6 -->|set or correct| RA7["Preserve raw value, scale, date, and provenance"]
  RA6 -->|clear| RA8["Prepare explicit cleared RatingEvent"]
  RA6 -->|cancel| RA5
  RA7 --> RA9{"Offline or interrupted?"}
  RA8 --> RA9
  RA9 -->|offline| RA10["Commit locally; queue selected adapters"]
  RA9 -->|interrupted| RA11["Resume draft or retry stable operation"]
  RA11 --> RA9
  RA9 -->|ready| RA12["Atomic RatingEvent and projection commit"]
  RA10 --> RA12
  RA12 --> RA13{"Conflict or retry?"}
  RA13 -->|same operation| RA14["Return prior event receipt"]
  RA13 -->|concurrent field| RA4
  RA13 -->|failure| RA2
  RA13 -->|success| RA15["Show local rating and separate provider sync state"]
```

Trace links:

- Requirements: `DT-RATING-001` through `DT-RATING-003`
- Data: `DATA-RATING-EVENT-001`, `DATA-PROVIDER-SHADOW-001`, `DATA-SYNC-CONFLICT-001`, `DATA-OUTBOX-ENTRY-001`
- Logic: `PS-RATING-001`, `PS-CONFLICT-001`, `PS-TXN-001`
- Accessibility: `AX-FOCUS-001`, `AX-ERROR-001`, `AX-SYNC-001`, `AX-PRIVACY-001`
- Tests: `TEST-RATING-001` through `TEST-RATING-004`, `TEST-TRACK-009`, `TEST-TRAKT-006`, `TEST-REPO-003`

## `FLOW-DT-NOTE-001` — Author a private note or review

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Create/edit/remove from item, session, podcast episode, or LogEvent detail. |
| Preconditions | Target exists in the active account namespace; base revision is loaded; attachments pass file policy. |
| Happy path | Commit private text, target, correction lineage, and approved attachments with protected ownership. |
| Alternate path | Save text without failed attachment, correct/backdate, tombstone a note, or resolve concurrent fields. |
| Failure and recovery | Stale revision creates inspectable conflict; file failure preserves text draft; orphan bytes are compensated. |
| Offline | Note and local attachment commit under policy; private-cloud transfer queues; no provider publication exists. |
| Interruption | Draft autosave is scene/account scoped; a committed attachment operation resumes from checksum and receipt. |
| Cancel or no-op | Cancel discards only the uncommitted draft/temp files; it never removes an existing note or publishes text. |
| Ownership effect | `PrivateNote` owns authored text; `Attachment` owns protected bytes; tombstone/correction preserves history. |

```mermaid
flowchart TD
  %% FLOW-DT-NOTE-001
  NT0["Create, revise, or remove private note"] --> NT1{"Target and base revision valid?"}
  NT1 -->|no| NT2["Explain stale or missing target; preserve safe draft"]
  NT2 --> NT3{"Reload, retarget, or cancel"}
  NT3 -->|reload| NT1
  NT3 -->|retarget| NT4["Choose explicit item, session, episode, or LogEvent"]
  NT3 -->|cancel| NT5["No-op: delete temporary draft files only"]
  NT4 --> NT1
  NT1 -->|yes| NT6{"Action"}
  NT6 -->|save text| NT7["Prepare note revision"]
  NT6 -->|attach| NT8["Validate protected file, hash, and inclusion policy"]
  NT6 -->|remove| NT9["Prepare note tombstone or compensation"]
  NT6 -->|cancel| NT5
  NT8 --> NT10{"File valid?"}
  NT10 -->|no| NT11["Keep text draft; explain attachment recovery"]
  NT11 --> NT6
  NT10 -->|yes| NT7
  NT7 --> NT12{"Offline or interrupted?"}
  NT9 --> NT12
  NT12 -->|offline| NT13["Commit locally; queue private iCloud only"]
  NT12 -->|interrupted| NT14["Resume draft or attachment by checksum"]
  NT14 --> NT12
  NT12 -->|ready| NT15["Atomic note, attachment metadata, and outbox commit"]
  NT13 --> NT15
  NT15 --> NT16{"Conflict or failure?"}
  NT16 -->|stale field| NT2
  NT16 -->|file failure| NT11
  NT16 -->|no| NT17["Show private note; send nothing to Trakt or providers"]
```

Trace links:

- Requirements: `DT-NOTE-001`, `DT-DATA-007`
- Data: `DATA-NOTE-001`, `DATA-ATTACHMENT-001`, `DATA-TOMBSTONE-001`, `DATA-SYNC-CONFLICT-001`
- Logic: `PS-NOTE-001`, `PS-CONFLICT-001`, `PS-TXN-001`
- Accessibility: `AX-PRIVACY-001`, `AX-FOCUS-002`, `AX-ERROR-001`, `AX-TEXT-002`
- Tests: `TEST-NOTE-001` through `TEST-NOTE-004`, `TEST-PRIVACY-003`, `TEST-PRIVACY-006`, `TEST-REPO-007`

## `FLOW-DT-LOG-001` — Browse, correct, and summarize canonical history

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Open Logbook/Stats, follow an event link, backdate/correct/remove an occurrence, or receive a committed event. |
| Preconditions | Account-scoped event projection has a known watermark; mutations target a stable event ID and base revision; every event carries a minimum immutable subject snapshot and stable subject/tombstone reference. |
| Happy path | Page deterministic history, commit an audited correction/tombstone, retain an intelligible event subject across item lifecycle changes, and rebuild affected projections/statistics. |
| Alternate path | Filter/group, inspect a present source item/session, show a retained subject snapshot while its owner is archived/trashed/unavailable, restore/relink an exact higher generation, export a range, or keep same-time events distinct. |
| Failure and recovery | Projection divergence queues rebuild; stale correction shows current evidence; a bad page cursor restarts from a stable boundary. Missing subject material never deletes the event: exact alias/restore relinks it, while ambiguous replacement remains visibly unlinked for review. |
| Offline | Full local history, correction, and statistics work without network; propagation remains queued. |
| Interruption | Pagination resumes from a stable cursor; committed correction retry returns the original receipt. |
| Cancel or no-op | Dismissed filters/editors or cancelled correction change no event, item state, session, or projection watermark. |
| Ownership effect | `LogEvent` is canonical semantic history and owns its minimum immutable subject snapshot; the current item/session owns live metadata. Logbook and Stats are disposable projections. Subject trash/purge does not silently erase an occurrence, and exact restore never rewrites its recorded snapshot. |

```mermaid
flowchart TD
  %% FLOW-DT-LOG-001
  LG0["Open Logbook, Stats, or event editor"] --> LG1{"Projection watermark valid?"}
  LG1 -->|no| LG2["Show partial state and queue deterministic rebuild"]
  LG2 --> LG3{"Retry, inspect raw events, or cancel"}
  LG3 -->|retry| LG1
  LG3 -->|inspect| LG4["Page canonical events directly"]
  LG3 -->|cancel| LG5["No-op: keep history unchanged"]
  LG1 -->|yes| LG6["Page events by stable cursor and ID"]
  LG4 --> LG7{"Browse or mutate?"}
  LG6 --> LG7
  LG7 -->|browse| LG8["Filter, group, open present source, show retained subject snapshot, or read textual stats"]
  LG8 --> LG8S{"Subject owner state"}
  LG8S -->|present| LG8P["Open canonical subject by stable ID"]
  LG8S -->|archived, trashed, or unavailable| LG8R["Keep occurrence visible; show recorded subject and restore/relink state"]
  LG8R --> LG8V{"Exact higher-generation restore or alias proven?"}
  LG8V -->|yes| LG8P
  LG8V -->|no or ambiguous| LG8U["Remain explicitly unlinked; never substitute by title"]
  LG7 -->|correct| LG9["Prepare correction or backdate with provenance"]
  LG7 -->|remove| LG10["Prepare event tombstone or compensation"]
  LG7 -->|cancel| LG5
  LG9 --> LG11{"Offline or interrupted?"}
  LG10 --> LG11
  LG11 -->|offline| LG12["Commit locally and queue delivery"]
  LG11 -->|interrupted| LG13["Keep safe edit draft or retry stable operation"]
  LG13 --> LG11
  LG11 -->|ready| LG14["Atomic history mutation commit"]
  LG12 --> LG14
  LG14 --> LG15{"Conflict or failure?"}
  LG15 -->|stale| LG6
  LG15 -->|projection failure| LG2
  LG15 -->|no| LG16["Rebuild affected Logbook and Stats slices"]
```

Required subject-lifecycle child paths are present, archived, soft-trashed,
permanently unavailable with the minimum retained snapshot, exact
higher-generation restore, ambiguous replacement, and separately verified
account erase. Only account erase removes the in-scope private history.

### Logbook-to-Stats projection subflow

```mermaid
flowchart LR
  LS0["Canonical LogEvents with effective and recorded times"] --> LS1["Deduplicate by event ID and child idempotency key"]
  LS1 --> LS2["Apply correction and tombstone lineage"]
  LS2 --> LS3["Group by explicit timezone and calendar policy"]
  LS3 --> LS4["Build Logbook rows"]
  LS3 --> LS5["Build counts, duration, streaks, and habits"]
  LS5 --> LS6["Attach textual summary and navigable data table"]
  LS4 --> LS7{"Watermark matches event store?"}
  LS6 --> LS7
  LS7 -->|yes| LS8["Publish complete projection"]
  LS7 -->|no| LS9["Keep prior complete view; rebuild again"]
```

Trace links:

- Requirements: `DT-LOG-001` through `DT-LOG-005`
- Data: `DATA-LOG-EVENT-001`, `DATA-RATING-EVENT-001`, `DATA-NOTE-001`, `DATA-TOMBSTONE-001`
- Logic: `PS-LOG-001`, `PS-STATS-001`, `PS-QUERY-001`, `PS-TXN-001`
- Accessibility: `AX-CHART-001`, `AX-FOCUS-002`, `AX-ERROR-001`, `AX-TEXT-002`
- Tests: `TEST-LOG-001` through `TEST-LOG-007`, `TEST-TRACK-010`, `TEST-PERF-005`, `TEST-FAULT-006`

## `FLOW-DT-PLAYER-001` — Follow, queue, download, play, and archive podcasts

Release entry points follow `DEC-SCOPE-001`; played-to-Logbook defaults follow `DEC-PLAYER-LOG-001`. If Player is deferred, its tab,
system controls, and background jobs are absent from that release; owned data
remains readable/exportable and its domain meaning does not change.

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Catalog/RSS discovery, show follow, queue action, play control, download request, archive, remote command, or interruption. |
| Preconditions | Episode identity resolves within feed scope; requested playback has a reachable stream or verified local asset. |
| Happy path | Commit independent subscription/queue/playback/download/disposition state and maintain one coherent Now Playing session. |
| Alternate path | Add by RSS, bind or rebind a private-feed credential to an existing sanitized subscription, stream, play downloaded audio, skip/archive, reorder, apply series/auto-next policy, change speed, Smart Resume, intro/outro skip, sleep timer, supported Voice Boost/Trim Silence, remote controls, feed-provided chapters/transcript, or remove only the file. |
| Failure and recovery | Feed ambiguity requires review; a missing/expired/restored private-feed credential pauses only network work and offers exact rebind. Rebind verifies feed identity before attaching a new device-only Keychain reference; mismatch offers keep separate or cancel and never overwrites subscription/history. Download verifies before ready; missing/evicted file falls back to stream or retry; unavailable transcripts are labeled rather than invented; unsupported/failed audio processing bypasses safely without corrupting position. |
| Offline | Queue and history remain editable; verified downloads play; unavailable streams stay queued with a clear recovery action. |
| Interruption | Calls, Siri, route loss, suspension, termination, and media reset checkpoint position once and never infer completion. |
| Cancel or no-op | Cancel follow/download/reorder before commit writes nothing. Cancelled credential rebind deletes only attempt-owned secret material and retains the existing subscription, queue, position, notes, and history. Stopping playback changes transport state, not queue/history unless explicitly chosen. |
| Ownership effect | Show, episode, sanitized subscription/feed identity, device-only credential binding, queue, playback, download asset, audio policy, and LogEvent are separate owners; processing or credential rebind never rewrites source bytes, canonical duration, or history. |

```mermaid
flowchart TD
  %% FLOW-DT-PLAYER-001
  PL0["Player discovery, queue, playback, or file action"] --> PL1{"Player included by release scope?"}
  PL1 -->|no| PL2["Explain deferred module; preserve and allow export of owned data"]
  PL2 --> PL3["No-op: do not create partial Player state"]
  PL1 -->|yes| PL4{"Episode identity valid?"}
  PL4 -->|no| PL5["Review feed, GUID, enclosure, and duplicate evidence"]
  PL5 --> PL6{"Repair, keep separate, or cancel"}
  PL6 -->|repair| PL4
  PL6 -->|keep separate| PL7["Record explicit episode identity decision"]
  PL6 -->|cancel| PL3
  PL4 -->|yes| PL8{"Action"}
  PL7 --> PL8
  PL8 -->|follow or queue| PL9["Prepare subscription or stable queue operation"]
  PL8 -->|download| PL10["Prepare device-local background asset job"]
  PL8 -->|play| PL11{"Verified file or reachable stream?"}
  PL8 -->|private feed rebind| PL27["Create attempt-owned Keychain credential; retain sanitized subscription identity"]
  PL8 -->|archive or skip| PL12["Prepare explicit disposition"]
  PL8 -->|show notes or transcript| PL24{"Feed provides transcript?"}
  PL8 -->|cancel| PL3
  PL24 -->|no| PL25["Show transcript unavailable; do not synthesize or claim one"]
  PL24 -->|yes| PL26["Present structured transcript and cache only by policy"]
  PL27 --> PL28{"Credential resolves exact existing feed identity?"}
  PL28 -->|yes| PL29["Atomically claim binding for existing subscription; resume network work"]
  PL28 -->|no| PL30["Offer keep separate or cancel; delete attempt secret on cancel"]
  PL29 --> PL23
  PL30 --> PL23
  PL25 --> PL23
  PL26 --> PL23
  PL11 -->|no| PL13["Keep queued; offer download or retry network"]
  PL11 -->|yes| PL14["Resolve series, resume, skip, timer, processing, and remote policy; start from source position"]
  PL9 --> PL15{"Offline or interrupted?"}
  PL10 --> PL15
  PL12 --> PL15
  PL14 --> PL16{"Audio interruption or route loss?"}
  PL15 -->|offline| PL17["Commit local state; queue allowed work"]
  PL15 -->|interrupted| PL18["Resume job from durable receipt"]
  PL18 --> PL15
  PL15 -->|ready| PL19["Atomic domain commit"]
  PL17 --> PL19
  PL16 -->|yes| PL20["Checkpoint once and pause according to policy"]
  PL16 -->|no| PL21["Continue playback and remote controls"]
  PL19 --> PL22{"Failure?"}
  PL22 -->|download or feed| PL13
  PL22 -->|no| PL23["Refresh queue, storage, and Now Playing projections"]
```

Required private-feed child paths cover same-device expiry, restored subscription
on a second device, wrong credential or feed, cancellation before/after Keychain
write, response loss after claim, and exact successful rebind. No portable file,
App Group payload, log, or provider request may expose the credential or signed
capability URL.

### Player ownership and interruption subflow

```mermaid
flowchart LR
  PO0["PodcastEpisode"] --> PO1["QueueEntry: order and disposition"]
  PO0 --> PO2["PlaybackState: position, speed, played marker"]
  PO0 --> PO3["DownloadAsset: device file, checksum, retry"]
  PO0 --> PO4["LogEvent: semantic play or completion history"]
  PO3 -->|evicted or removed| PO5["Delete file receipt only"]
  PO5 --> PO1
  PO5 --> PO2
  PO5 --> PO4
  PO2 --> PO6{"Call, route loss, Siri, suspension, or termination"}
  PO6 --> PO7["Persist one bounded position checkpoint"]
  PO7 --> PO8["Pause or resume according to explicit policy"]
  PO8 --> PO9["Never mark complete from interruption alone"]
```

### Voice Boost, Trim Silence, and transcript subflow

```mermaid
flowchart TD
  PA0["Global Player policy plus per-show overrides"] --> PA1["Resolve effective speed, Voice Boost, and Trim Silence policy"]
  PA1 --> PA2{"Requested processing supported for this route and content?"}
  PA2 -->|no| PA3["Bypass unsupported effect; explain availability; keep source audio and position"]
  PA2 -->|yes| PA4["Apply device-local non-destructive processing"]
  PA4 --> PA5{"Thermal, CPU, route, decoder, or analysis failure?"}
  PA5 -->|yes| PA6["Disable failed effect; resume raw when safe; no played, chapter, or Logbook advance; announce once"]
  PA5 -->|no| PA7["Store source-media time; keep canonical duration"]
  PA6 --> PA7
  PA7 --> PA13["Map elapsed, chapters, transcript cues, remote commands, timers, and completion thresholds"]
  PA8["Episode presentation"] --> PA9{"Feed provides transcript payload or URL?"}
  PA9 -->|no| PA10["Expose unavailable state; never fabricate availability"]
  PA9 -->|yes| PA11["Validate, structure, and cache according to offline/privacy policy"]
  PA11 --> PA12["Expose navigable transcript independently from playback state"]
```

Trace links:

- Requirements: `DT-PLAYER-001` through `DT-PLAYER-008`, `DT-SYS-008`
- Data: `DATA-PODCAST-SHOW-001`, `DATA-PODCAST-EPISODE-001`, `DATA-PODCAST-SUBSCRIPTION-001`, `DATA-QUEUE-ENTRY-001`, `DATA-PLAYBACK-STATE-001`, `DATA-DOWNLOAD-ASSET-001`, `DATA-PLAYLIST-001`, `DATA-LOG-EVENT-001`, `DATA-APP-SETTINGS-001`
- Logic: `PS-PLAYER-001`, `PS-PLAYER-002`, `PS-PLAYER-003`, `PS-PLAYER-POLICY-001`, `PS-PLAYER-RESUME-001`, `PS-PLAYER-REMOTE-001`, `PS-QUEUE-001`, `PS-DOWNLOAD-001`, `PS-PLAYBACK-001`, `PS-PLAYBACK-002`, `PS-AUDIO-001`, `PS-PURCHASE-001`
- Accessibility: `AX-PLAYER-001`, `AX-PLAYER-002`, `AX-ACTION-001`, `AX-PRIVACY-001`, `AX-MOTION-001`
- Tests: `TEST-PLAYER-001` through `TEST-PLAYER-016`, `TEST-FAULT-005`, `TEST-FAULT-008`, `TEST-SYSTEM-008`, `TEST-SYSTEM-009`

## `FLOW-DT-PLAN-001` — Plan tasks, events, reminders, trips, and releases

Release entry points follow `DEC-SCOPE-001`. Deferral hides Planner creation and
delivery surfaces for that release, but retained Planner data remains owned,
exportable, and semantically stable.

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Planner Add, linked-item action, provider release arrival, reminder action, recurrence edit, trip/itinerary/budget/expense edit, enrichment, or lifecycle action. |
| Preconditions | Entry kind, tagged time semantics, recurrence scope, currency, and target link validate independently. |
| Happy path | Commit a typed entry and optional recurrence/reminder/release/attachment children, then reconcile notification delivery. |
| Alternate path | Create task/note/event/trip/deadline, reorder itinerary, add bounded map/weather evidence, edit an expense, pin a derived release, edit one/future/all occurrences, or complete/reopen/cancel/archive with an optional explicit LogEvent. |
| Failure and recovery | Permission denial preserves reminder intent; invalid DST/time/currency remains editable; attachment/provider failure leaves the plan intact. |
| Offline | All authored planning commits locally; weather/map/release refresh and cloud delivery wait without blocking edits. |
| Interruption | Draft resumes by scene; recurrence expansion and notification reconciliation resume by stable occurrence IDs. |
| Cancel or no-op | Cancel draft/scope chooser writes nothing; dismissing notification permission does not delete reminder intent. |
| Ownership effect | PlannerEntry owns closed recurrence definition/generation/override/carryover children; an expanded occurrence is a lineage-stable derived identity, not an unmodeled owner. Reminder, Trip/Budget/Expense, Attachment, and optional LogEvent remain separate owners. |

```mermaid
flowchart TD
  %% FLOW-DT-PLAN-001
  PN0["Planner Add, release, reminder, or edit"] --> PN1{"Planner included by release scope?"}
  PN1 -->|no| PN2["Explain deferred module; preserve and export owned data"]
  PN2 --> PN3["No-op: create no partial Planner entity"]
  PN1 -->|yes| PN4{"Kind, time, scope, and target valid?"}
  PN4 -->|no| PN5["Focus first field error and preserve draft"]
  PN5 --> PN6{"Repair or cancel"}
  PN6 -->|repair| PN4
  PN6 -->|cancel| PN3
  PN4 -->|yes| PN7{"Entry path"}
  PN7 -->|task note or event| PN8["Prepare typed PlannerEntry"]
  PN7 -->|recurring| PN9["Choose this, future, or entire-series scope"]
  PN7 -->|trip| PN10["Prepare trip, itinerary, budget, expense, and attachment children"]
  PN7 -->|provider release| PN11["Prepare derived release with provenance"]
  PN7 -->|lifecycle| PN26["Prepare complete, reopen, cancel, archive, or explicit LogEvent action"]
  PN7 -->|cancel| PN3
  PN8 --> PN12{"Reminder requested?"}
  PN9 --> PN12
  PN10 --> PN23{"Map or weather enrichment available?"}
  PN23 -->|yes| PN24["Attach bounded provider snapshot with units and attribution"]
  PN23 -->|no| PN25["Keep authored trip and mark enrichment unavailable"]
  PN24 --> PN12
  PN25 --> PN12
  PN11 --> PN12
  PN26 --> PN12
  PN12 -->|denied| PN13["Keep Reminder intent; explain permission recovery"]
  PN12 -->|allowed| PN14["Prepare scheduling reconciliation"]
  PN12 -->|none| PN15["No delivery child"]
  PN13 --> PN16{"Offline or interrupted?"}
  PN14 --> PN16
  PN15 --> PN16
  PN16 -->|offline| PN17["Commit authored plan; queue external refresh and sync"]
  PN16 -->|interrupted| PN18["Resume draft or occurrence ledger"]
  PN18 --> PN16
  PN16 -->|ready| PN19["Atomic Planner and child-intent commit"]
  PN17 --> PN19
  PN19 --> PN20{"Failure?"}
  PN20 -->|provider or file| PN21["Keep plan; mark child recoverable"]
  PN20 -->|stale recurrence| PN9
  PN20 -->|no| PN22["Publish timeline and reconcile notifications"]
```

### Recurrence, reminder, and release subflow

```mermaid
flowchart LR
  PR0["Tagged time: date, floating time, zoned instant, or range"] --> PR1{"Recurring?"}
  PR1 -->|yes| PR2["Expand stable occurrence IDs across DST and timezone rules"]
  PR1 -->|no| PR3["One stable occurrence"]
  PR2 --> PR4{"Edit scope"}
  PR4 -->|this| PR5["Occurrence override"]
  PR4 -->|future| PR6["Split series with linked generations"]
  PR4 -->|all| PR7["Version recurrence definition"]
  PR3 --> PR8{"Reminder intent?"}
  PR5 --> PR8
  PR6 --> PR8
  PR7 --> PR8
  PR8 -->|permission unavailable| PR9["Retain intent; schedule nothing; expose recovery"]
  PR8 -->|permission allowed| PR10["Reconcile bounded notification horizon"]
  PR10 --> PR11{"Derived provider release moved?"}
  PR11 -->|user pinned| PR12["Keep user time; show new provider evidence"]
  PR11 -->|unmodified| PR13["Update derived occurrence with provenance"]
```

Trace links:

- Requirements: `DT-PLAN-001` through `DT-PLAN-007`, `DT-SYS-008`
- Data: `DATA-PLANNER-ENTRY-001`, `DATA-REMINDER-001`, `DATA-TRIP-001`, `DATA-ITINERARY-001`, `DATA-BUDGET-001`, `DATA-EXPENSE-001`, `DATA-ATTACHMENT-001`, `DATA-LOG-EVENT-001`
- Logic: `PS-PLAN-001`, `PS-PLAN-002`, `PS-REMINDER-001`, `PS-RELEASE-001`, `PS-ITINERARY-001`, `PS-PLAN-ENRICH-001`, `PS-BUDGET-001`, `PS-EXPENSE-001`, `PS-PLAN-LIFECYCLE-001`, `PS-PURCHASE-001`
- Accessibility: `AX-PLAN-001`, `AX-ERROR-001`, `AX-FOCUS-001`, `AX-ACTION-002`, `AX-COGNITIVE-001`
- Tests: `TEST-PLAN-001` through `TEST-PLAN-010`, `TEST-FAULT-006`, `TEST-FAULT-007`, `TEST-SYSTEM-005`, `TEST-SYSTEM-009`

## `FLOW-DT-IMPORT-TV-001` — Rescue and reconcile a TV Time export

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Select or share a TV Time export into Data Management. |
| Preconditions | Artifact passes security bounds and checksum capture; parser version is known; target account/store revision is recorded. |
| Happy path | Preserve raw bytes, parse/stage every row, review ambiguous matches, atomically publish a prepared write set, and reconcile totals. |
| Alternate path | Skip a row, keep separate, merge, correct mapping/rating/date, or retain unresolved rows for later review. |
| Failure and recovery | Row-safe errors remain scoped; unsafe archive fails closed; stale publication applies nothing and returns affected rows to review. A post-publication problem uses the same fenced, resumable compensating rollback ledger as the generic import flow and preserves later edits as conflicts. |
| Offline | Parse, match against local identity, review, and commit work offline; optional metadata enrichment waits. |
| Interruption | Every phase resumes from artifact/session/row ledger; repeated source bytes and child operation IDs do not duplicate writes. |
| Cancel or no-op | A cancellation request is accepted from every durable state. Before publication it fences parser/enrichment/review/prepare workers and late provider responses, creates no canonical library/history mutations, and cleans only attempt-owned credentials/pages/temp files; the immutable source follows the disclosed choice. At the atomic publication boundary it aborts before commit or adopts the committed receipt. After commit it reports exact committed scope and requires the separately confirmed audited compensating rollback; stopping rollback pauses that same reservation and never falsely claims undo. |
| Ownership effect | Import entities own evidence/work; published content, item, session, LogEvent, and RatingEvent facts move to their normal owners. |

```mermaid
flowchart TD
  %% FLOW-DT-IMPORT-TV-001
  IT0["Select TV Time export"] --> IT1{"Archive and source safe?"}
  IT1 -->|no| IT2["Reject unsafe input; write no staging or canonical data"]
  IT2 --> IT3{"Choose another file or cancel"}
  IT3 -->|retry| IT0
  IT3 -->|cancel| IT4["No-op: release temporary file access"]
  IT1 -->|yes| IT5["Preserve immutable bytes, checksum, parser version"]
  IT5 --> IT6{"Same artifact and adapter already processed?"}
  IT6 -->|yes| IT7["Show prior receipt; import nothing again"]
  IT6 -->|no| IT8["Parse and normalize durable row ledger"]
  IT8 --> IT8I{"Parse interrupted?"}
  IT8I -->|yes| IT8R["Resume same parser version at last durable row cursor"]
  IT8R --> IT8
  IT8I -->|no| IT9{"Offline?"}
  IT9 -->|yes| IT10["Match local identity; defer provider enrichment"]
  IT9 -->|no| IT11["Enrich candidates without replacing source evidence"]
  IT10 --> IT10I{"Local matching interrupted?"}
  IT10I -->|yes| IT10R["Resume from row match cursor and preserved decisions"]
  IT10R --> IT10
  IT10I -->|no| IT12["Review source, proposal, confidence, warning, decision"]
  IT11 --> IT11I{"Enrichment interrupted?"}
  IT11I -->|yes| IT11R["Resume bounded candidate cursor; source rows stay immutable"]
  IT11R --> IT11
  IT11I -->|no| IT12
  IT12 --> IT12I{"Review interrupted?"}
  IT12I -->|yes| IT12R["Persist row decisions/draft focus; resume same session"]
  IT12R --> IT12
  IT12I -->|no| IT13{"Cancel, unresolved, or prepare?"}
  IT13 -->|cancel| IT4
  IT13 -->|unresolved| IT14["Retain rows for later review; no canonical write"]
  IT13 -->|prepare| IT15["Build bounded resumable invisible write set"]
  IT15 --> IT16{"Interrupted?"}
  IT16 -->|yes| IT17["Resume from prepared pages and stable child IDs"]
  IT17 --> IT15
  IT16 -->|no| IT18{"Target base revision still current?"}
  IT18 -->|no| IT19["Apply nothing; return affected rows to review"]
  IT19 --> IT12
  IT18 -->|yes| IT20["One atomic publication and reconciliation transaction"]
  IT20 --> IT21{"Counts and checksums reconcile?"}
  IT21 -->|no| IT22["Keep evidence; start/resume fenced compensating rollback or enter repair"]
  IT22 --> IT22R["Reverse only exact unchanged ImportMutation children; retain later edits as conflicts; reconcile totals"]
  IT22R --> IT12
  IT21 -->|yes| IT23["Publish receipt: created, updated, skipped, unresolved, failed"]
  IT23 --> IT24{"Later cancellation request?"}
  IT24 -->|no| IT25["Keep completed import receipt"]
  IT24 -->|yes; confirm compensation| IT22
```

Cancellation child paths cover selected source, preserved artifact, parsing,
local/provider matching, review, credential repair, prepared pages, publication
before commit, response-lost committed publication, completed publication, and
rollback pause. Compensating-rollback child paths cover before the first reversal,
after every child/asset effect, after receipt persistence, later user edits,
shared owners, response loss, and terminal count reconciliation.

Trace links:

- Requirements: `DT-DATA-001`, `DT-DATA-003`, `DT-DATA-007`
- Data: `DATA-IMPORT-ARTIFACT-001`, `DATA-IMPORT-SESSION-001`, `DATA-IMPORT-ROW-001`, `DATA-IMPORT-MUTATION-001`, `DATA-EXTERNAL-ID-001`, `DATA-TRACK-SESSION-001`, `DATA-LOG-EVENT-001`, `DATA-RATING-EVENT-001`
- Logic: `PS-IMPORT-001`, `PS-IMPORT-002`, `PS-IMPORT-003`, `PS-IMPORT-004`, `PS-JOB-001`
- Accessibility: `AX-IMPORT-001`, `AX-TEXT-002`, `AX-ERROR-001`, `AX-FOCUS-002`
- Tests: `TEST-IMPORT-001` through `TEST-IMPORT-009`, `TEST-IMPORT-011`, `TEST-IMPORT-012`, `TEST-PERF-004`, `TEST-SEC-002`

## `FLOW-DT-IMPORT-001` — Run any supported versioned import adapter

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Select Goodreads, generic CSV/JSON, OPML, pasted text, or another explicitly enabled adapter artifact. |
| Preconditions | Format is recognized or manually mapped; archive/text limits, parser version, checksum, target account/store generation, and any device-only credential partition are fixed. |
| Happy path | Stage, normalize, match, review, publish exactly once, and reconcile source rows to outcomes. |
| Alternate path | Map columns, preserve unknown fields, keep separate, skip, retain unresolved rows, repair an exact session's missing credential binding, cancel from any prepublication state, or run a compensating rollback over attributable published changes. |
| Failure and recovery | Unsafe files fail closed; row errors remain reviewable; stale publication applies nothing. Rollback is fenced/resumable, processes exact `ImportMutation` children in dependency order, preserves later edits/shared owners as conflicts, and reconciles reversed/retained/conflicted/failed totals. Credential mismatch/cancel deletes only new attempt-owned secret material and leaves the original session/evidence/counts intact. |
| Offline | Local adapters, review, and publication work offline; provider match enrichment waits. |
| Interruption | Resume from durable phase/row/prepared-page cursors; never expose a partially published graph. |
| Cancel or no-op | A cancellation request from selected, preserved, parsing, matching/enrichment, review, credential-repair, prepared, publishing, published, or rollback states always has a defined terminal or paused outcome. Before commit it fences all workers/late responses, writes no canonical graph, and cleans only attempt-owned resources under the disclosed source-retention choice. At publication it aborts before the atomic commit or adopts success after response loss. After commit it reports exact scope and requires separately confirmed audited compensation; during rollback it pauses the same reservation without claiming rollback. |
| Ownership effect | Adapter staging never becomes a second canonical model; published facts transfer to their declared domain owners with provenance. |

```mermaid
flowchart TD
  %% FLOW-DT-IMPORT-001
  IM0["Choose supported import input"] --> IM1{"Recognized and safe?"}
  IM1 -->|no| IM2["Reject unsafe input or open explicit mapping editor"]
  IM2 --> IM3{"Remap, choose another, or cancel"}
  IM3 -->|remap| IM1
  IM3 -->|another| IM0
  IM3 -->|cancel| IM4["Fence workers/responses; release only attempt-owned resources; no canonical write"]
  IM1 -->|yes| IM5["Preserve checksum, parser version, and source evidence"]
  IM5 --> IM6["Stage rows with stable source identities"]
  IM6 --> IM6I{"Parse/staging interrupted?"}
  IM6I -->|yes| IM6R["Resume same adapter/parser at durable row cursor"]
  IM6R --> IM6
  IM6I -->|no| IM6A{"Required device credential binding usable?"}
  IM6A -->|yes or not required| IM7{"Offline?"}
  IM6A -->|no| IM6B["Pause only credential-dependent rows; retain all other work"]
  IM6B --> IM6C{"Repair exact session or retain paused?"}
  IM6C -->|repair| IM6D["Verify artifact, adapter/schema, account/store generation, session, and row digests; claim new receipt"]
  IM6D --> IM6DI{"Credential verification/claim interrupted?"}
  IM6DI -->|yes| IM6DR["Resume same attempt-owned credential claim; never start a second import"]
  IM6DR --> IM6D
  IM6DI -->|no| IM7
  IM6C -->|retain paused| IM12["Keep unresolved staging; no canonical writes"]
  IM7 -->|yes| IM8["Local match and labeled deferred enrichment"]
  IM7 -->|no| IM9["Optional provider match with provenance"]
  IM8 --> IM8I{"Local matching interrupted?"}
  IM8I -->|yes| IM8R["Resume row match cursor and preserved source evidence"]
  IM8R --> IM8
  IM8I -->|no| IM10["Review proposals, warnings, unknown fields, and decisions"]
  IM9 --> IM9I{"Provider enrichment interrupted?"}
  IM9I -->|yes| IM9R["Resume bounded candidate cursor; reload the complete persisted candidate set with provenance before ranking"]
  IM9R --> IM9
  IM9I -->|no| IM10
  IM10 --> IM10I{"Review interrupted?"}
  IM10I -->|yes| IM10R["Persist row decisions/draft focus; resume same session"]
  IM10R --> IM10
  IM10I -->|no| IM11{"Cancel, retain, prepare, or rollback prior run"}
  IM11 -->|cancel| IM4
  IM11 -->|retain| IM12["Keep unresolved staging; no canonical writes"]
  IM11 -->|rollback| IM13["Acquire fenced rollback; reverse exact attributable unchanged mutations in dependency order"]
  IM13 --> IM13A["Checkpoint each child; reconcile reversed, retained, conflicted, and failed totals; publish one receipt"]
  IM11 -->|prepare| IM14["Build resumable invisible write set"]
  IM14 --> IM15{"Interrupted or stale base?"}
  IM15 -->|interrupted| IM16["Resume same prepared digest and child IDs"]
  IM16 --> IM14
  IM15 -->|stale| IM17["Apply nothing and return affected rows to review"]
  IM17 --> IM10
  IM15 -->|ready| IM18["Atomic publication and reconciliation"]
  IM18 --> IM19{"Failure or mismatch?"}
  IM19 -->|yes| IM20["Preserve evidence; stop publication and resume compensating rollback or repair"]
  IM20 --> IM20R["Checkpoint reversed, retained-later-edit, shared-owner, conflict, and failed totals"]
  IM20R --> IM10
  IM19 -->|no| IM21["Publish idempotent receipt and counts"]
  IM21 --> IM21C{"Later cancellation request?"}
  IM21C -->|no| IM21D["Keep completed import receipt"]
  IM21C -->|yes; confirm compensation| IM13
```

The same required cancellation and compensating-rollback child paths listed in
the TV Time flow apply to every adapter. Cancellation generation fences any
late provider or credential response; rollback retry adopts each child receipt
and never compensates a later edit twice.

Trace links:

- Requirements: `DT-DATA-002`, `DT-DATA-003`, `DT-DATA-007`
- Data: `DATA-IMPORT-ARTIFACT-001`, `DATA-IMPORT-SESSION-001`, `DATA-IMPORT-ROW-001`, `DATA-IMPORT-MUTATION-001`, `DATA-ATTACHMENT-001`
- Logic: `PS-IMPORT-001`, `PS-IMPORT-002`, `PS-IMPORT-003`, `PS-IMPORT-004`, `PS-JOB-001`
- Accessibility: `AX-IMPORT-001`, `AX-TEXT-002`, `AX-ERROR-001`, `AX-KEYBOARD-001`
- Tests: `TEST-IMPORT-003` through `TEST-IMPORT-013`, `TEST-REPO-008`, `TEST-PERF-004`, `TEST-SEC-002`

## `FLOW-DT-TRAKT-001` — Optional Trakt connect and two-way sync

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Connect Trakt, confirm initial merge preview, Sync Now, retry, disconnect, or review a provider conflict. |
| Preconditions | OAuth state/scope validates, credentials are per-device and Keychain-only, mapping and last verified provider shadow/cursor are available, and provider network work holds the current elected-device lease generation/fenced token. |
| Happy path | The eligible elected device pulls, normalizes, reconciles, pushes consented deltas, verifies provider state, then advances cursor/shadow durably. Other devices commit local facts through private iCloud and show which device owns provider delivery without copying its token. |
| Alternate path | Relink the exact Trakt account on a second device, elect or hand off provider sync, keep local/provider values separate, resolve a conflict, defer push, disconnect while preserving local history, or reject remote deletion. |
| Failure and recovery | Missing per-device credential shows relink required; wrong-account relink fails before claim. Token/rate/server/payload failure leaves operation inspectable and cursor unchanged; bounded retry honors provider limits. Election expiry/handoff fences the old device, which must adopt/hand off an accepted response by semantic operation key and cannot refresh, push, ACK, or advance afterward. |
| Offline | Local work remains canonical and queues eligible provider operations; Connect/Sync reports waiting, not failed data ownership. |
| Interruption | Crash after provider acceptance retries/adopts the same logical operation and verifies before advancing shadow/cursor. Election handoff resumes from durable provider receipts; it never repeats a verified mutation. |
| Cancel or no-op | OAuth/relink cancel or initial-preview cancel stores no connection/push and deletes only attempt-owned secret/staging. Disconnect never deletes local history. Declining election leaves local capture available and provider work pending. |
| Ownership effect | Trakt owns no canonical entity; account, elected-device lease generation, cursor, operation, shadow, conflict, and outbox records describe adapter state. Credentials remain per-device. OAuth/initial-pull bytes, normalization, signed preview, claim, and cleanup share one attempt-owned device-operational `ProviderStaging` owner. |

```mermaid
flowchart TD
  %% FLOW-DT-TRAKT-001
  KT0["Connect, Sync Now, retry, or disconnect"] --> KT1{"Connection intent"}
  KT1 -->|connect| KT2["Begin OAuth with state and approved scope"]
  KT1 -->|sync| KT3{"This device linked, elected with current fence, and verified cursor available?"}
  KT1 -->|disconnect| KT4["Preview token removal and pending-operation policy"]
  KT1 -->|cancel| KT5["No-op: preserve local data and adapter state"]
  KT2 --> KT6{"OAuth result"}
  KT6 -->|cancel or denied| KT22["Delete temporary credential and staging; connection remains absent"]
  KT6 -->|failure| KT7["Explain safe retry; store no token in domain data"]
  KT7 --> KT2
  KT6 -->|success| KT8["Use one ProviderStaging ID for initial pull, normalization, and signed preview; push nothing"]
  KT8 --> KT9{"Confirm preview?"}
  KT9 -->|no| KT22
  KT9 -->|yes| KT3
  KT4 --> KT10{"Confirm disconnect?"}
  KT10 -->|no| KT5
  KT10 -->|yes| KT11["Remove credentials; retain local history and audit state"]
  KT3 -->|no credential| KT23["Offer exact-account relink on this device; copy no token"]
  KT23 --> KT24{"Relink identity and claim exact?"}
  KT24 -->|no or cancel| KT22
  KT24 -->|yes| KT25["Claim per-device binding; enter election/handoff"]
  KT25 --> KT3
  KT3 -->|linked but not elected| KT26["Show elected device/provider pending; keep local work canonical"]
  KT26 --> KT5
  KT3 -->|yes| KT12{"Offline?"}
  KT12 -->|yes| KT13["Keep local operations queued and cursor fixed"]
  KT12 -->|no| KT14["Pull and normalize remote pages"]
  KT14 --> KT15["Three-way compare local, verified shadow, remote"]
  KT15 --> KT16{"Conflict or destructive remote change?"}
  KT16 -->|yes| KT17["Journal evidence and require policy or person choice"]
  KT16 -->|no| KT18["Commit normalized local effects and consented pushes"]
  KT17 --> KT18
  KT18 --> KT19{"Interrupted, rate-limited, malformed, or election changed?"}
  KT19 -->|yes| KT20["Keep receipt and cursor; current elected device adopts/verifies; stale device is fenced"]
  KT20 --> KT14
  KT19 -->|no| KT21["Verify provider, then advance shadow and cursor"]
```

Required multi-device child paths are first election, second-device relink,
wrong-account relink, simultaneous election, explicit handoff, elected-device
offline/lease expiry, old-device late response, disconnect during handoff, and
no eligible linked device. All devices retain local data; exactly one fenced
device may perform provider network mutation or cursor advancement.

### Trakt three-way comparison subflow

```mermaid
flowchart LR
  KS0["Local canonical value"] --> KS3["Three-way field comparison"]
  KS1["Last verified ProviderShadow"] --> KS3
  KS2["Current Trakt value"] --> KS3
  KS3 -->|local only changed| KS4["Queue consented push"]
  KS3 -->|remote only changed| KS5["Commit provider-sourced local event or shadow"]
  KS3 -->|both changed compatibly| KS6["Merge with provenance"]
  KS3 -->|both changed incompatibly| KS7["Create SyncConflict with immutable evidence"]
  KS4 --> KS8["Verify accepted provider state"]
  KS5 --> KS8
  KS6 --> KS8
  KS7 --> KS9["Resolve, keep separate, or defer; never flatten evidence"]
  KS8 --> KS10["Advance ProviderShadow and cursor only after durable commit"]
```

Trace links:

- Requirements: `DT-SHELL-005`, `DT-SYNC-001`, `DT-SYNC-007`, `DT-SYNC-008`, `DT-SYNC-009`, `DT-SYNC-010`
- Data: `DATA-EXTERNAL-ACCOUNT-001`, `DATA-SYNC-CURSOR-001`, `DATA-SYNC-OPERATION-001`, `DATA-PROVIDER-SHADOW-001`, `DATA-SYNC-CONFLICT-001`, `DATA-OUTBOX-ENTRY-001`
- Logic: `PS-TRAKT-001`, `PS-TRAKT-002`, `PS-TRAKT-003`, `PS-CONFLICT-001`
- Accessibility: `AX-SYNC-001`, `AX-ERROR-001`, `AX-FOCUS-002`, `AX-PRIVACY-001`
- Tests: `TEST-TRAKT-001` through `TEST-TRAKT-012`, `TEST-FAULT-004`, `TEST-PRIVACY-001`, `TEST-SEC-001`

## `FLOW-DT-CLOUD-001` — Private iCloud outbox, merge, and account change

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Local commit, remote private-database change, retry, repair, hydration, explicit re-enable, sign-out, sign-in, or account replacement. |
| Preconditions | The effective private-iCloud preference is acknowledged enabled and a matching permission-fence generation remains held before any replication network boundary. Active account namespace, proven zone topology, store binding ID/generation, cloud write generation, compile-time scope registry, stable local pending-or-active privacy-minimal device registration ID/generation, outbox/fetched-event identity, prior active opaque `CKSyncEngine.State.Serialization` digest, and captured account/aggregate/tombstone control epochs are explicit. Delivery requires the exact registration to be authenticated active and every unknown epoch to be completely hydrated. `DEC-DEVICE-REGISTRY-001` is resolved and selected-topology validation for `DEC-SYNC-001` has proved the required same-zone or equivalent atomic CAS. Missing or stale preference/binding/scope/origin/epoch metadata fails closed without aborting an otherwise valid offline local command. |
| Happy path | After acknowledged enabled intent, a command can bind queued work to a stable local pending registration without network. Every bound account first runs read-only device-global control bootstrap, so pending/retired/absent registrations can still discover an erase barrier, verified deletion, or cancel-to-local-only. Push leases the exact outbox and looks up/adopts its store/cloud-generation-scoped server receipt before payload, key, registration, or epoch checks; only confirmed absence enters activation/hydration/sign/CAS. A `fetchedRecordZoneChanges` event stages its bounded records and validates type/scope/bindings/origin, then atomically commits facts/projections/conflicts, epoch mirrors, a fetched-event receipt, and exact snapshot-generation ACK/retirement/not-required plus completion tasks. Only a later ordered `stateUpdate` event may persist the opaque engine serialization after every preceding fetched event is durable. A remotely observed erase freezes that binding with independent ACK and terminal-outcome poll; verified deletion or truthful cancellation returns the device writable local-only with different outcome labels. |
| Alternate path | Pending disclosure performs no replication lookup. Explicit opt-out continues local-only, pauses prior work without receipt lookup or deletion, and creates no new cloud outbox. Explicit re-enable atomically installs a reconciliation-required barrier; commands committed during it create nonrunnable barrier-paused intents. A restricted worker reconciles paused, response-unknown, remote, local-only, and barrier-period state through a durable event high-water. Each candidate becomes verified, reviewed-excluded, unresolved, or deterministically promoted to an exact-binding outbox that remains blocked. The exclusive command-fence completion transaction alone releases promoted/paused entries and clears the barrier when no later candidate, unknown, conflict, or missing review remains. Enabled sync can then auto-merge disjoint fields/events, journal same-field/delete conflicts, or quarantine an old binding. |
| Failure and recovery | Partial/auth/quota/network errors preserve the durable outbox and prior active opaque engine serialization; `CKSyncEngine` owns documented transient retry. Protected-data-unavailable before first unlock or during a locked background task pauses without opening/replacing the store, persisting a newer engine serialization, leasing outbox work, or reporting confirmed empty/synced. Unknown kinds, illegal scopes, unknown/retired origin registrations, epoch mismatch, or generation changes quarantine/disposition the operation and keep the prior opaque serialization active. An advanced terminal epoch republishes the complete candidate set; a pre-compaction online restore must win an operation-keyed purge-epoch supersession. Missing parents use only the topology-proved bounded repair path; verified absence/corruption requires a signed exact-attempt retry/quarantine command before the merge closes. Only a later matching `stateUpdate` event may persist the newer opaque serialization. Conflict/repair evidence remains immutable. |
| Offline | Every valid local command commits. It queues cloud work only under acknowledged enabled intent; pending disclosure or opt-out remains local-only. Hydration stays unknown/partial rather than falsely empty. |
| Interruption | The durable preference receipt survives relaunch. Opt-out freezes scheduling and preserves response-unknown evidence without network adoption. When enabled, durable outbox, control-transition reservation, ACK/completion task, and fetched-event-chain leases expire safely; fenced retry preserves causal IDs and staged-event ownership, and a server-accepted transition is adopted by stable operation key and reconciled locally once. |
| Cancel or no-op | Cancel conflict/account choice changes no binding or canonical data; local edit cancel before commit creates no outbox entry. |
| Ownership effect | Under selected `DEC-SYNC-001`, only the person's private database is addressed. Bounded inbound fetched-event records are device-operational staging; `DeviceState`, outbox, control epochs/transitions, tombstone, conflict, fetched-event receipts, and the content-free registration/ACK/completion control plane describe propagation, not shared ownership. |

```mermaid
flowchart TD
  %% FLOW-DT-CLOUD-001
  CL0["Local commit, CKSyncEngine event, retry, or account event"] --> CLP{"Effective private-iCloud preference and re-enable barrier"}
  CLP -->|awaiting disclosure| CLPD["Keep local usable; no CKContainer or engine creation, account query, binding, hydration, receipt lookup, or send"]
  CLP -->|opted out| CLPO["Commit local-only; pause prior work/evidence; create no new cloud outbox; perform no network action"]
  CLPD -->|durable enabled receipt| CL1
  CLPO -->|explicit reviewed re-enable receipt| CLR["Install durable barrier; reconcile receipt-first binding, remote, local, and barrier-paused intents through event high-water"]
  CLP -->|enabled; reconciliation required| CLR
  CLR --> CLRC{"Exact reconciliation completion receipt?"}
  CLRC -->|pending or retryable failure| CLR
  CLRC -->|exclusive-fence completion committed; no later candidate| CL1
  CLP -->|acknowledged enabled; no barrier| CL1{"Account binding state"}
  CL1 -->|protected data unavailable| CL2P["Pause before store, outbox, or opaque engine-state access; report temporary locked state; retry after unlock"]
  CL2P --> CL1
  CL1 -->|offline or cloud unavailable| CL2["Keep local success; queue outbox; label hydration truthfully"]
  CL1 -->|different account| CL3["Stop workers and quarantine prior namespace"]
  CL1 -->|ready| CL0B["Run read-only device-global control bootstrap before registration or content work"]
  CL0B --> CL0C{"Exact old binding control state"}
  CL0C -->|erase barrier| CL17E
  CL0C -->|eraseVerified or cancelled-to-local-only| CL17K["Bootstrap terminal cleanup against active old binding or matching freeze; validate exact disposition"]
  CL17K --> CL17L{"Authenticated terminal outcome"}
  CL17L -->|eraseVerified| CL17H
  CL17L -->|cancelled-to-local-only| CL17Q
  CL0C -->|open| CL4{"Work source"}
  CL3 --> CL5{"Sign back in, export, reviewed seed, empty store, or cancel"}
  CL5 -->|cancel| CL6["No-op: keep quarantine and local evidence"]
  CL5 -->|chosen recovery| CL7["Create reviewed binding generation; never auto-merge accounts"]
  CL7 --> CL0B
  CL4 -->|local outbox| CL8["Lease exact outbox and durable control-transition reservation"]
  CL4 -->|fetched-record event| CL9["Reserve event chain bound to account, store, cloud generation, and prior opaque engine-state digest"]
  CL4 -->|terminal erase task| CL17F["Poll exact frozen binding for authenticated terminal erase outcome"]
  CL8 --> CL8R{"Scoped deterministic server receipt already accepted?"}
  CL8R -->|authenticated exact receipt| CL8S["Adopt receipt and reconcile old owning binding once; no payload, key, registry, or epoch needed"]
  CL8R -->|authenticated not found| CL1A{"Exact pending or active registration can deliver?"}
  CL8R -->|query, auth, or network unavailable| CL16
  CL1A -->|no| CL1B["Adopt activation/retirement receipt or open reviewed re-registration; preserve local event"]
  CL1B --> CL1C{"Registration delivery authority verified?"}
  CL1C -->|no; erase epoch closed| CL0B
  CL1C -->|no; retryable| CL16
  CL8S --> CL17P
  CL1A -->|yes| CL8A{"All captured account, aggregate, and tombstone epochs known?"}
  CL8A -->|no| CL8B["Hydrate complete authenticated control state; never guess zero/current"]
  CL8B --> CL8C{"Captured base is still admissible?"}
  CL8A -->|yes| CL8E["Sign full immutable origin/write envelope"]
  CL8C -->|yes| CL8E
  CL8C -->|no| CL8D["Adopt conflict/barrier: republish terminal candidates or require online restore supersession"]
  CL8D --> CL16
  CL8E --> CL10["Atomically CAS every exact epoch with same-zone content/control mutation and stable operation key"]
  CL10 --> CL15P{"Exact authenticated server receipt returned or adoptable by operation key?"}
  CL15P -->|no| CL16["Release fenced lease; preserve outbox and active opaque engine state; retry or repair"]
  CL15P -->|yes| CL17P["Reconcile local epoch mirror and acknowledge only this outbox entry once"]
  CL9 --> CL9A["Stage exact bounded fetched-event records under attempt owner"]
  CL9A --> CL9VA{"Account, store, and cloud generations still exact?"}
  CL9VA -->|no| CL9VAQ["Retain old-binding staging/quarantine; never transplant engine state"]
  CL9VA -->|yes| CL9VB{"Known type, event scope, identity, and origin proof valid?"}
  CL9VB -->|no| CL9S["Corruption quarantine; keep prior engine state active; never offer parent repair"]
  CL9VB -->|yes| CL9VC{"Control epoch and target records valid?"}
  CL9VC -->|no| CL9X["Run exact control reconciliation; keep prior engine state active"]
  CL9VC -->|yes| CL9B{"Required relationship closure complete?"}
  CL9B -->|no| CL9C["Run only topology-proved bounded relationship repair; keep prior engine state active"]
  CL9C --> CL9D{"Signed exact-attempt review"}
  CL9D -->|retry repair| CL9T["Hand attempt to stable repair-task owner; checkpoint under replaceable worker lease"]
  CL9T --> CL9U{"Repair task result"}
  CL9U -->|partial or worker takeover| CL9T
  CL9U -->|parent found and closure valid| CL14A
  CL9U -->|absence persists| CL9D
  CL9U -->|old binding| CL9V["Retain/export old-binding quarantine; do not transplant event chain or engine state"]
  CL9D -->|stale same-binding review| CL9W["Refresh full invalid-set snapshot and review revision; replace no active engine state"]
  CL9W --> CL9D
  CL9D -->|quarantine exact invalid set| CL9E["CAS every set member/fence plus state/event digests; preserve set and merge closed remainder"]
  CL9E --> CL17R
  CL9B -->|yes| CL11["Normalize and merge append-only events and disjoint fields"]
  CL11 --> CL12{"Same-field or delete conflict?"}
  CL12 -->|yes| CL13["Prepare conflict with base, local, remote, and provenance"]
  CL12 -->|no| CL14["Prepare normalized remote facts"]
  CL13 --> CL14A["Atomic facts, projections, epoch mirrors, conflict, ACK/completion tasks, and fetched-event receipt"]
  CL14 --> CL14A
  CL14A --> CL15R{"Fetched-event transaction committed and relationship counts reconcile?"}
  CL15R -->|no| CL16
  CL15R -->|yes| CL17R["Persist later matching opaque state update only after every preceding fetched event is durable"]
  CL17R --> CL17A{"Terminal, purge, or erase target observed?"}
  CL17A -->|yes| CL17B{"Erase barrier?"}
  CL17B -->|no| CL17D["Install terminal/purge fence; deliver persisted exact-target ACK only after disposition"]
  CL17B -->|yes| CL17E["Atomically freeze exact binding plus persist independent ACK and device-global poll tasks"]
  CL17E --> CL17I["Deliver each exact required-generation ACK, or persist retirement/not-required disposition"]
  CL17I --> CL17J{"ACK accepted or exact retirement disposition durable?"}
  CL17J -->|no| CL17I
  CL17J -->|yes| CL17F
  CL17E --> CL17F
  CL17F --> CL17G{"Authenticated terminal outcome and own disposition"}
  CL17G -->|pending| CL17F
  CL17G -->|eraseVerified| CL17H["Clear retired engine state/outbox/key; local-only; report cloud payload erased"]
  CL17G -->|cancelled-to-local-only| CL17Q["Clear retired binding and unfreeze local-only; report cloud payload retained"]
  CL17A -->|no| CL17C["Finish fetched event without control ACK"]
  CL16 --> CL1
  CL2 --> CL18["While enabled, let CKSyncEngine schedule recovery; use explicit manual fetch/send only for foreground action or tests"]
  CL18 --> CL1
```

### Private-cloud account lifecycle subflow

```mermaid
stateDiagram-v2
  [*] --> AwaitingDisclosure
  AwaitingDisclosure --> Unknown: acknowledge enabled default
  AwaitingDisclosure --> OptedOut: explicit opt-out
  OptedOut --> Unknown: explicit re-enable and reviewed reconciliation
  Unknown --> Ready: same private account verified
  Unknown --> LocalOnly: unavailable before a binding exists
  Ready --> OptedOut: durable opt-out pauses replication
  Ready --> Unavailable: offline or temporary sign-out
  Unavailable --> OptedOut: durable opt-out
  Unavailable --> Ready: same account verified
  Unavailable --> Quarantined: different account scope detected
  Ready --> Partial: hydration in progress
  Partial --> OptedOut: durable opt-out
  Partial --> Ready: verified complete
  Partial --> Degraded: repairable delivery gap
  Degraded --> OptedOut: durable opt-out
  Degraded --> Partial: retry or refetch
  Ready --> Quarantined: different account scope detected
  LocalOnly --> Ready: reviewed binding choice
  Quarantined --> Ready: same-account return
  Quarantined --> LocalOnly: keep local
  Quarantined --> ReviewedSeed: explicit export and seed/import choice
  Quarantined --> EmptyBinding: explicit new empty store
  ReviewedSeed --> Ready: seed committed and verified
  EmptyBinding --> Ready: binding verified
  Quarantined --> Quarantined: cancel is no-op
```

Trace links:

- Requirements: `DT-SHELL-005`, `DT-SYNC-001`, `DT-SYNC-002`, `DT-SYNC-003`, `DT-SYNC-004`, `DT-SYNC-005`, `DT-SYNC-006`, `DT-SYNC-010`, `DT-SYNC-011`
- Data: `DATA-DEVICE-STATE-001`, `DATA-DEVICE-REGISTRATION-001`, `DATA-CLOUD-PULL-STAGING-001`, `DATA-RELATIONSHIP-QUARANTINE-001`, `DATA-BACKGROUND-TASK-001`, `DATA-OUTBOX-ENTRY-001`, `DATA-TOMBSTONE-001`, `DATA-SYNC-CONFLICT-001`, `DATA-SYNC-OPERATION-001`
- Logic: `PS-DEVICE-ACK-001`, `PS-CLOUD-PREFERENCE-001`, `PS-CLOUD-001`, `PS-CLOUD-002`, `PS-CLOUD-PULL-001`, `PS-CLOUD-003`, `PS-CONFLICT-001`, `PS-JOB-001`
- Accessibility: `AX-SYNC-001`, `AX-VOICEOVER-002`, `AX-ERROR-001`, `AX-FOCUS-002`
- Tests: `TEST-CLOUD-001` through `TEST-CLOUD-032`, `TEST-REPO-005`, `TEST-REPO-011`, `TEST-FAULT-003`, `TEST-PRIVACY-004`, `TEST-PRIVACY-012`

## `FLOW-DT-BACKUP-001` — Export, protected backup, and verified restore

`DEC-BACKUP-001` governs portable-file protection and key recovery;
`DEC-BACKUP-SCHEDULE-001` governs destinations, cadence, retention, and
best-effort automation and is fixed by the approved release-one policy. This
atlas does not preselect the still-open protection/key-recovery mechanism or
cross-account restore policy.

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Manual export/backup, approved best-effort scheduled attempt, restore selection, verification, or retention cleanup. |
| Preconditions | Account/store binding, command digest, fenced device-level reservation lease, snapshot boundary, manifest/source-account hash/schema/event scopes, inclusion/exclusion, destination survival scope, protection mode, bounded-copy limits, available space, and the device-local destination capability generation are explicit. A bookmark/path is not proof of availability: the file and sidecar must verify before `RecoveryPoint` becomes ready. Restore preallocates a deterministic new target store binding/generation with no inherited cloud authority. Before any target registration reservation or binding switch it receipt-first adopts prior source-genesis-proof disposition or atomically consumes/revokes the exact active source proof under complete protected lineage; unknown lineage fails closed. An unadopted target account-scoped registration reservation exists only when same-account cloud delivery will exist. Every restored target control epoch starts `unknownNeedsHydration`. |
| Happy path | Move through explicit creating and verifying states, then atomically publish a verified archive/sidecar and ready `RecoveryPoint`, or dry-run/commit a restore with a rollback point and target-bound generation. After canonical target verification, the binding transaction atomically adopts/verifies the target registration reservation in `DeviceState`, advances the fresh allowed cloud generation, and activates verify-remote-first work; no source/archive registration, token, epoch, receipt authority, security-scoped bookmark, or capability locator is copied. |
| Alternate path | Human-readable export, lossless backup, same-account merge/replace, policy-permitted separately reviewed cross-account seed/import, wrong-key recovery explanation, reselect/rebind a moved/restored recovery file and verify it as exact or new, or preserve the last ready point. |
| Failure and recovery | Copy-time bound/header/checksum/schema/key/space/security/capability failure writes no target graph and cleans unclaimed temp files. Protected-data-unavailable pauses rather than fabricating empty/corrupt bytes. Relaunch adopts or fails an abandoned Creating/Verifying reservation within a bounded interval; it never calls it a recovery point. A restored portable point whose device capability is absent remains unavailable until explicit selection and exact bytes/sidecar verification. Unknown/corrupt source genesis-proof lineage blocks before target registration/switch. A post-switch canonical-open failure atomically rebinds the original store, releases only an unadopted target registration reservation, retains the permanent source-proof disposition/consumption receipt without reactivation, marks terminal `rolledBack`, and returns/replays only the rollback receipt. Restore retry returns to restore staging/validation, never the export destination branch. |
| Offline | Manual local backup/export/restore works without network when destination/key material is available; cloud destinations wait. |
| Interruption | Operation-owned temporary files and final sidecars are adopted/cleaned by reservation. Lease expiry permits a higher fenced-token takeover; the stale worker cannot checkpoint, publish, switch/rebind, mark terminal, or clean files. Verified staging stays immutable and target append/switch resume exactly once. |
| Cancel or no-op | Cancel before handoff/restore commit deletes protected temp files, releases only the operation's destination capability, and changes no canonical data; cancelled rebind leaves the prior point unavailable. Scheduled skip and an unresolved Creating state are not called success. |
| Ownership effect | `RecoveryPoint` records a verified external file plus current availability, but its security-scoped bookmark/capability is device-operational and nonportable. `StoreOperationReservation` coordinates crash recovery outside the replaceable store, including permanent source-genesis-proof disposition. The archive includes safe canonical pending intent/receipts but is not a live owner; leases, credentials, capability locators, raw payloads, device-operational events, caches, timers, notification receipts, downloaded audio, and the genesis proof are excluded. A restored/local-only/reviewed-seed target never inherits or mints that proof from source absence. |

```mermaid
flowchart TD
  %% FLOW-DT-BACKUP-001
  BK0["Export, backup, scheduled attempt, restore, or retention cleanup"] --> BK1{"Operation"}
  BK1 -->|export or backup| BK2["Enter Creating under exact reservation/capability; freeze consistent snapshot plus safe pending canonical sync intent"]
  BK1 -->|restore| BK3["Under fenced lease, enforce limits while copying bounded input to isolated staging"]
  BK1 -->|retention cleanup| BKR0["Open deterministic bounded retention-cleanup subflow"]
  BK1 -->|cancel| BK4["No-op: remove temporary protected files"]
  BK2 --> BK5{"Protection, destination, space, and policy valid?"}
  BK5 -->|no| BK6["Explain capability/protection recovery; preserve last verified point"]
  BK6 --> BK7{"Retry, choose destination, or cancel"}
  BK7 -->|retry| BK5
  BK7 -->|cancel| BK4
  BK5 -->|yes| BK8["Write versioned manifest, entries, checksums, and declared protection"]
  BK8 --> BK9{"Offline destination or interrupted?"}
  BK9 -->|offline| BK10["Keep resumable local artifact; label destination pending"]
  BK9 -->|interrupted| BK11["Resume or restart from manifest and checksum"]
  BK11 --> BK8
  BK9 -->|ready| BK12["Verify archive before declaring success"]
  BK10 --> BK12
  BK12 --> BK13{"Exact bytes, sidecar, destination capability, and verification pass?"}
  BK13 -->|no| BK6
  BK13 -->|yes| BK14["Atomically publish verified file, sidecar, and RecoveryPoint receipt"]
  BK14 --> BK14R{"Approved retention cleanup due?"}
  BK14R -->|yes| BKR0
  BK14R -->|no| BK14D["Report verified recovery point; scheduling was best-effort"]
  BK3 --> BK15{"Security, key, compatibility, and checksum valid?"}
  BK15 -->|no| BK16["Reject with report; clean unclaimed staging; original store unchanged"]
  BK16 --> BK16A{"Retry restore input or cancel"}
  BK16A -->|retry| BK3
  BK16A -->|cancel| BK4
  BK15 -->|yes| BK17["Dry-run identity, source-account, schema, scope, and content conflicts"]
  BK17 --> BK18{"Cancel, same-account merge/replace, or policy-reviewed seed"}
  BK18 -->|cancel| BK4
  BK18 -->|approved commit| BK19["Create rollback point and deterministic target binding/generation plan"]
  BK19 --> BK19G{"Exact source genesis-proof lineage"}
  BK19G -->|active exact proof| BK19GC["Atomically consume/revoke for this restore; persist permanent operation-bound receipt"]
  BK19G -->|prior consumption or proven ineligible| BK19GA["Receipt-first adopt exact protected lineage as permanent restore disposition"]
  BK19G -->|unknown, absent-only, or corrupt| BK19GB["Fail closed before target registration or switch; require lineage recovery"]
  BK19GB --> BK16
  BK19GC --> BK19F["Fork immutable staging into deterministic target; never inherit or mint a genesis proof"]
  BK19GA --> BK19F
  BK19F --> BK19R["Same-account cloud only: reserve usable pending/active target registration using proof-disposition receipt; retired stays recovery-blocked. Otherwise keep unbound. Set target epochs unknown"]
  BK19R --> BK19A["Append once; require and attach proof-disposition receipt while atomically switching binding as verification-pending"]
  BK19A --> BK20{"Canonical target store opens and verifies after switch?"}
  BK20 -->|no| BK21["Rebind original; retain permanent consumed-proof receipt without reactivation; release unadopted registration reservation; return exact rollback receipt"]
  BK20 -->|yes| BK21A["One binding transaction: conditionally adopt usable registration, advance generation or keep recovery-blocked, activate allowed jobs, set ready, and mark restore committed"]
  BK21A --> BK22["Post-commit jobs hydrate unknown epochs and reconcile target receipts before any push; failures do not undo restore"]
  BK22 --> BK23{"Spotlight, widget, reminder, or projection job fails?"}
  BK23 -->|yes| BK24["Keep restored store active; expose idempotent repair and retry"]
  BK23 -->|no| BK25["Report verified restore and rebuilt projections"]
```

Required RecoveryPoint child paths are usable capability, stale/revoked
bookmark, moved/replaced file, protected data unavailable, crash/response loss
while Creating, crash while Verifying, verified-ready, restore on a second
device with no capability, cancelled rebind, exact successful rebind, and
selection of different bytes that creates a new point rather than retargeting
an old receipt.

### Verified recovery-point retention cleanup subflow

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Manual cleanup or the verified-success continuation of the approved `DEC-BACKUP-SCHEDULE-001` policy. |
| Preconditions | One fenced `StoreOperationReservation` owns an exact account/source-generation/destination/policy snapshot; deterministic age/count rules, minimum survivors, and maximum files/bytes are fixed. |
| Happy path | Sign the exact eligible set, revalidate it, then delete only each matching file/sidecar in bounded order and persist an absence receipt plus checkpoint. |
| Alternate path | An empty eligible set persists and returns a terminal verified no-op receipt; a partial prior run adopts exact child receipts or reconciles a prepared child from its present/absent file-and-sidecar states before resuming the same order. |
| Failure and recovery | Current/latest points, survival holds, pre-restore/erase dependencies, live reservations, unresolved previews, and explicit pins are excluded. A stale set writes nothing; crash after either unlink, after both unlinks, after fsync, or after absence verification adopts only the exact prepared intent and verified absence; a replacement, moved, unowned, or indeterminate path fails closed. |
| Offline | Local destination cleanup can proceed; unavailable cloud/security-scoped destinations remain pending without changing the ledger. |
| Interruption | The lease/fencing token and deterministic child IDs prevent stale workers from deleting or checkpointing. After expiry/takeover, the higher-token owner validates and CAS-attaches an adoption receipt to the immutable lower-token prepared child before reconciling paths; it never rewrites the prepared intent. Progress then resumes by receipt. |
| Cancel or no-op | Cancel before the first prepared deletion writes nothing. After any deletion, stop pauses this same operation and reports partial cleanup; it never claims rollback. |
| Ownership effect | Cleanup removes only selected external backup bytes and their exact `RecoveryPoint` availability, never canonical library data or a protected recovery dependency. |

```mermaid
flowchart TD
  BRC0["Retention cleanup requested"] --> BRC1["Acquire fenced reservation; read one consistent point/protection snapshot"]
  BRC1 --> BRC2["Exclude current/latest, minimum survivors, holds, restore/erase dependencies, live reservations, previews, and pins"]
  BRC2 --> BRC3["Select deterministic bounded file/byte set; sign preview"]
  BRC3 --> BRC4{"Confirmed and snapshot still exact?"}
  BRC4 -->|no or stale| BRC5["No new deletion; cancel or require fresh preview"]
  BRC4 -->|yes; empty set| BRC6["Persist terminal verified no-op receipt"]
  BRC4 -->|yes; candidates| BRC7["Load next child terminal receipt or exact prepared intent"]
  BRC7 --> BRC7A{"Terminal receipt already exists and absence reverified?"}
  BRC7A -->|yes| BRC10
  BRC7A -->|no| BRC7B{"Prepared by current token or valid expired lower token?"}
  BRC7B -->|expired lower token| BRC7C["CAS-attach higher-token adoption receipt; stale worker remains fenced"]
  BRC7B -->|current token| BRC8
  BRC7B -->|none; exact bytes| BRC8
  BRC7B -->|invalid or live other owner| BRC5
  BRC7C --> BRC8{"Prepared state exact and still unprotected?"}
  BRC8 -->|no, replacement, or indeterminate| BRC5
  BRC8 -->|no prepared state; exact bytes| BRC9["Persist prepared child intent"]
  BRC8 -->|prepared present/absent paths verified| BRC9A["Delete only remaining exact path(s); fsync; verify both absent"]
  BRC9 --> BRC9A
  BRC9A --> BRC9B["Persist deterministic absence receipt and checkpoint"]
  BRC9B --> BRC10{"More bounded candidates or stop/interruption?"}
  BRC10 -->|more| BRC7
  BRC10 -->|stop or interruption| BRC11["Pause same reservation; resume from child receipts"]
  BRC11 --> BRC7
  BRC10 -->|complete| BRC12["Verify protected points/minimum remain; commit immutable cleanup receipt"]
```

Trace links:

- Requirements: `DT-DATA-004` through `DT-DATA-007`
- Data: `DATA-ATTACHMENT-001`, `DATA-IMPORT-ARTIFACT-001`, `DATA-OUTBOX-ENTRY-001`, `DATA-SYNC-OPERATION-001`, `DATA-TOMBSTONE-001`, `DATA-DEVICE-REGISTRATION-001`, `DATA-RELATIONSHIP-QUARANTINE-001`, `DATA-RECOVERY-POINT-001`, `DATA-STORE-OPERATION-001`
- Logic: `PS-STORE-OP-001`, `PS-EXPORT-001`, `PS-BACKUP-001`, `PS-BACKUP-SCHEDULE-001`, `PS-RESTORE-001`, `PS-JOB-001`
- Accessibility: `AX-ACTION-002`, `AX-ERROR-001`, `AX-FOCUS-002`, `AX-PRIVACY-001`
- Tests: `TEST-BACKUP-001` through `TEST-BACKUP-024`, `TEST-REPO-012`, `TEST-CLOUD-016`, `TEST-FAULT-001`, `TEST-FAULT-005`, `TEST-PRIVACY-006`, `TEST-SEC-002`

## `FLOW-DT-DELETE-001` — Remove, trash, restore, purge, or erase

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Remove from Pile/list, clear progress, remove LogEvent/download, unfollow, disconnect, trash, restore, purge, device erase, or iCloud erase. |
| Preconditions | Under `DEC-DELETE-001`, exact ownership scope, noncascading dependent choices (including Planner event tasks), affected count, recovery window, propagation targets, control epoch, and recovery-point survival are known. Account erase also resolves the recovery, local-quarantine, offline-device barrier, privacy-minimal active-device registry/retirement, and remote-completion decisions. Permanent cloud mutation requires the architecture-proven same-zone or equivalent epoch CAS. |
| Happy path | Change only confirmed owners. Trash syncs recoverably. Purge publishes its epoch while retaining payload; exact dispositions, retention, current recovery hold, and an operation-keyed `compactionLocked` CAS precede deletion, while pre-lock online restore supersedes the epoch. Account erase atomically freezes/binds inventory and registration-operation state, then advances device and cloud selected scopes independently. Device reset installs the fresh unbound store before asynchronous cleanup while preserving frozen source/control evidence. Barrier publication atomically creates the initial server coordinator lease, fencing token, and public verifier for an operation-held nonexportable key. Every batch/checkpoint and minimal `eraseVerified` transition adopts/renews that lease and proves the current token. Remote devices persist exact required-generation ACK or retirement/not-required disposition plus an independent terminal poll. Device-only erase retires active registration; combined device cleanup instead waits for the cloud disposition. |
| Alternate path | Archive, restore generation, keep provider data, or export first. Bounded device recovery creates/reverifies its artifact before reset, then supports wait, restore-compatible protected export, explicit local-only recovery, purge, or truthful damage reconciliation. Before any cloud deletion batch, an expired/handoff coordinator may be taken over after fresh signed inventory/recovery review; policy may instead transition to truthfully named cancel-to-local-only, retaining quarantined cloud payload. After deletion begins, only finish is allowed. Under true device erase, later private-cloud restore is separate; automatic rehydrate must be named clear-local-and-redownload. |
| Failure and recovery | A stale preview freezes nothing. After freeze, ordinary source writes remain blocked and retry adopts exact receipts before current key/state gates. Accepted activation/rotation/lease key loss becomes signing-blocked recovery or fresh takeover; it never mints same-generation authority. Initiator loss before barrier has no server effect; after barrier, only authenticated server-time lease expiry/handoff permits one higher-token takeover, which must disposition its own required generation and every true orphan or remain blocked. Under-lease evidence changes force choice-specific finish, cancel-disclosure, or recovery reconfirmation. Recovery destination loss pauses before the next destructive child. Stale lease/key proof cannot batch, checkpoint, complete, or cancel. Device/cloud verified, cancel-to-local-only, recovered-device, and composite retained outcomes remain distinct. |
| Offline | Local remove/trash commits and queues a recoverable soft-trash upsert, not a remote hard delete. Purge may commit phase one locally but cannot delete payload before required barrier acknowledgements and the online compaction-lock CAS; restore after an installed purge fence also waits online to supersede that epoch. Permanent account/provider verification waits. |
| Interruption | Stable deletion generation and explicit purge/erase phase resume acknowledgements; retry never widens scope, infers an ACK, repeats child destruction, or removes nonsecret coordinator/phase evidence needed by a combined erase. Unavailable system iCloud authentication leaves the cloud half cleanup-pending. |
| Cancel or no-op | Cancel at preview/typed confirmation changes nothing; closing after local commit cannot cancel already-committed ownership effects. |
| Ownership effect | Placement/file/history/item/account deletion are separate commands; no implicit cascade crosses these boundaries. |

```mermaid
flowchart TD
  %% FLOW-DT-DELETE-001
  DL0["Invoke remove, trash, restore, purge, or erase"] --> DL1{"Exact ownership scope resolved?"}
  DL1 -->|no| DL2["Name scope, count, recovery, and destinations"]
  DL2 --> DL3{"Choose explicit scope or cancel"}
  DL3 -->|choose| DL1
  DL3 -->|cancel| DL4["No-op: write no tombstone or child mutation"]
  DL1 -->|yes| DL5{"Scope"}
  DL5 -->|placement| DL6["Remove PileEntry or ListEntry only"]
  DL5 -->|device file| DL7["Remove DownloadAsset bytes only"]
  DL5 -->|history or progress| DL8["Prepare targeted compensation or tombstone"]
  DL5 -->|item trash| DL9["Preview dependent choices; prepare recoverable soft-trash"]
  DL5 -->|item restore| DR0{"Current tombstone control state"}
  DR0 -->|no purge barrier| DL9R["Prepare higher restore generation against exact current base"]
  DL9R --> DL13
  DR0 -->|purge barrier before lock| DPR0
  DR0 -->|compaction locked or compacted| DR1["Block ordinary restore; open verified recovery-point or conflict flow"]
  DL5 -->|purge| DP0["Preview graph/recovery; resolve policy gates; type-confirm"]
  DL5 -->|account erase| DL10["Partition surviving recovery points; resolve policy gates; type-confirm"]
  DL5 -->|cancel| DL4
  DP0 --> DP1{"Confirmed?"}
  DP1 -->|no| DL4
  DP1 -->|yes| DP2["Phase 1: operation-keyed publish of purge barrier plus epoch; retain payload"]
  DP2 --> DPRX{"Restore requested before compaction lock?"}
  DPRX -->|no| DP3{"Exact dispositions, retention, and current recovery hold durable?"}
  DPRX -->|yes| DPR0{"Online and exact purge epoch still current?"}
  DPR0 -->|offline| DPR1["Block restore; keep payload and purge fence until online"]
  DPR1 --> DPR0
  DPR0 -->|yes| DPR2["CAS purge epoch to higher restore generation with durable transition"]
  DPR0 -->|no; locked or newer| DR1
  DPR2 --> DPR3["Invalidate old purge target; publish restored payload; require a new purge to delete"]
  DP3 -->|no| DP3F{"Current recovery requirement invalid?"}
  DP3F -->|yes| DP3R["Signed preview selects verified replacement; CAS current requirement revision; retain payload"]
  DP3R --> DP3
  DP3F -->|no| DP4["Keep recoverable payload and phase-one receipt; retry acknowledgement or retention"]
  DP4 --> DP3
  DP3 -->|yes| DP4A{"Operation-keyed compactionLocked CAS still matches purge epoch?"}
  DP4A -->|no; restore or newer epoch won| DPR3
  DP4A -->|yes| DP5["Phase 2: atomically delete payload, advance compact barrier, and persist safety receipt"]
  DP5 --> DP6{"Compact barrier verified?"}
  DP6 -->|no| DP7["Resume phase two from durable checkpoint; never repeat unrelated deletion"]
  DP7 --> DP5
  DP6 -->|yes| DL19["Report requested, cleanup-pending, or verified exact scope truthfully"]
  DL10 --> DL11{"Confirmed?"}
  DL11 -->|no| DL4
  DL11 -->|yes| DL11A{"Atomically recheck preview and install operation-owned source write freeze?"}
  DL11A -->|no; stale or mismatched| DL11B["Freeze nothing; require a fresh preview and confirmation"]
  DL11B --> DL2
  DL11A -->|yes| DL12["Bind immutable frozen inventory; prepare bounded child operations and deletion-generation fence"]
  DL6 --> DL13{"Offline or interrupted?"}
  DL7 --> DL13
  DL8 --> DL13
  DL9 --> DL13
  DL12 --> DA0{"Erase scope"}
  DA0 -->|this device| DA2Q{"Bound device-erasure quarantine policy"}
  DA0 -->|private iCloud| DA4
  DA0 -->|both| DAB0["Fork independent device and private-iCloud selected-scope phases"]
  DAB0 --> DA2Q
  DAB0 --> DA4
  DA2Q -->|true erase; retain no quarantine| DA3R["Atomically request device reset: invalidate old binding/projections and install fresh empty unbound store; preserve frozen source/control key"]
  DA2Q -->|bounded encrypted recovery| DA3Q["Create, fsync, decrypt-recount, and CAS-bind exact quarantine artifact/key before reset"]
  DA3Q --> DA3R
  DA3R -->|device-only| DA1{"Authenticated account registration and protected lineage state"}
  DA3R -->|combined| DABC{"Cloud barrier ACK/effective-retirement/not-required disposition durable for preserved generation?"}
  DABC -->|no| DABW["Keep device cleanup-pending; preserve exact control key and frozen source while cloud phase/poll advances"]
  DABW -. disposition receipt .-> DABC
  DABC -->|yes| DA2R
  DA1 -->|active| DA1K{"Exact private key resolves and matches verifier?"}
  DA1K -->|yes| DA2["Retire exact ID, generation, verifier, state, and policy tuple"]
  DA1K -->|no| DA1KR{"Typed resolved retirement/recovery authority available?"}
  DA1KR -->|yes| DA2
  DA1KR -->|no| DA2B["Keep cleanup-pending; preserve signing-blocked lineage/key evidence; require reviewed recovery"]
  DA1 -->|active key lost| DA1KR
  DA1 -->|pendingLocal| DA1P{"Complete authenticated logical activation receipt and registry query"}
  DA1P -->|activation accepted| DA1A{"Receipt-first adopt exact activation and current disposition"}
  DA1A -->|active; key available| DA2
  DA1A -->|active; key lost| DA1KR
  DA1A -->|already effectively retired| DA1AR["Attach authenticated existing retirement disposition; never claim a new retirement"]
  DA1AR --> DA2R
  DA1P -->|proved never active| DA2R
  DA1P -->|unknown or unavailable| DA2B
  DA2B -. authenticated requery or reviewed recovery .-> DA1
  DA1 -->|retirementPending| DA1RP{"Own retirement receipt or exact server history now available?"}
  DA1RP -->|own or existing effective retirement| DA2R
  DA1RP -->|server still active and attempt resumable| DA2
  DA1RP -->|unknown or blocked| DA2B
  DA1 -->|retired| DA1R["Require exact authenticated effective retirement receipt; never reuse generation"]
  DA1R --> DA2R
  DA1 -->|no local tuple| DA1N{"Protected genesis proof or complete authenticated history?"}
  DA1N -->|exact never-cloud-bound genesis proof| DA2R
  DA1N -->|no active or all exactly retired| DA2R
  DA1N -->|active or keyless generation found| DA1KR
  DA1N -->|unknown or unavailable| DA2B
  DA2 --> DA2A{"Retirement authenticated and effective?"}
  DA2A -->|no| DA2B
  DA2A -->|yes| DA2R{"Selected recovery hold valid, or exact explicit no-recovery receipt bound?"}
  DA2R -->|no| DA2C["Signed recovery reconfirmation; after partial deletion require complete pre-erase recovery evidence"]
  DA2C --> DA2R
  DA2R -->|yes| DA3C["Delete and verify deterministic ordinary device children; reconcile counts, credentials, projections, and disposed registration key"]
  DA3C --> DA3CP{"Bound quarantine policy has retained artifact?"}
  DA3CP -->|no| DA3V["Device scope verified; report exact cleanup truthfully"]
  DA3CP -->|yes| DA3S{"Retained quarantine disposition"}
  DA3S -->|wait| DA3P["Device scope remains recovery-pending; elapsed time is not completion"]
  DA3P --> DA3S
  DA3S -->|export| DA3E["Receipt-first publish restore-compatible protected archive and RecoveryPoint"]
  DA3E --> DA3S
  DA3S -->|recover| DA3RT0["Adopt deterministic target plan/progress; inspect every claimed and unclaimed owner revision"]
  DA3RT0 --> DA3RT1{"Unowned, conflicting plan, or replacement bytes?"}
  DA3RT1 -->|yes| DA3RTB["Fail closed; require a fresh signed cleanup/target decision"]
  DA3RTB --> DA3S
  DA3RT1 -->|no| DA3RT2["For every preview cleanup: persist intent, revoke builder fence, exact-delete or prove current absence, attach receipt"]
  DA3RT2 --> DA3RT3{"Current deterministic target revision"}
  DA3RT3 -->|complete and exact| DA3RTV["Receipt-first adopt and reverify source digest, counts, relationships, and no extra owner targets"]
  DA3RT3 -->|incomplete and resumable| DA3RTR["Resume same revision/checkpoint from intact quarantine; never allocate a competing target"]
  DA3RTR --> DA3RTV
  DA3RT3 -->|absent| DA3RTBLD["Build and verify the current deterministic revision from intact quarantine"]
  DA3RTBLD --> DA3RTV
  DA3RT3 -->|corrupt or nonresumable| DA3RTX["Crash-reconcilable CAS: fenced exact cleanup disposition plus current-absence receipt and deterministic revision advance"]
  DA3RTX --> DA3RTN["Select the next deterministic current revision; never resume the cleaned revision"]
  DA3RTN --> DA3RTBLD
  DA3RTV --> DA3RC["Atomic receipt-first switch verified target to local-only; never auto-merge cloud"]
  DA3RC --> DAJR["Device scope terminal recovered-to-local-only; preserve artifact until purge or damage disposition"]
  DAJR -->|later purge or damage reconciliation| DAJRP["Close only retained artifact/key by exact receipt; recovered data and terminal outcome stay unchanged"]
  DAJRP --> DAJ
  DA3S -->|purge authorized| DA3PU["Delete and verify exact artifact/key; adopt purge/absence receipt"]
  DA3PU --> DA3V
  DA3S -->|missing or corrupt| DA3D["Signed damage acknowledgement; remove owner fragments/key; record not-recovered absence receipt"]
  DA3D --> DA3V
  DA3V --> DAJ
  DAJR --> DAJ
  DA4["Receipt-first publish/adopt erase barrier plus initial server lease/token/verifier and key-possession proof"] --> DA4K{"Accepted lease key still matches verifier?"}
  DA4K -->|no| DATW["Stop stale command; durable terminal poll; wait authenticated expiry/handoff for fresh takeover"]
  DA4K -->|yes| DA4R["Other or late device bootstrap: freeze old binding; persist exact ACK, retirement/not-required/recovery path and independent terminal poll"]
  DA4K -->|yes| DA4L{"Current authenticated coordinator lease"}
  DA4L -->|live owner| DA5
  DA4L -->|expired by server time or handoff| DAT0["Signed takeover preview: current inventory, receipts, recovery, own and orphan generations"]
  DAT0 --> DAT1{"Required takeover authority and every orphan disposition available?"}
  DAT1 -->|no| DATB["Remain cleanup-pending; never invent authority or delete"]
  DAT1 -->|yes| DAT2["Receipt-first CAS higher token/new verifier with possession proof; freeze every matching local old binding"]
  DAT2 --> DAT2T{"Deterministic cancel or eraseVerified terminal receipt already accepted?"}
  DAT2T -->|yes| DA9
  DAT2T -->|no| DAT2K{"Matching nonexportable lease key available after acceptance?"}
  DAT2K -->|yes| DAT2V{"Current post-CAS validation basis receipt exists?"}
  DAT2K -->|no| DATW
  DAT2V -->|yes| DAT2B["Adopt effective choice from basis; atomically ensure exact manifest plus fenced durable task for finish"]
  DAT2V -->|no| DAT2O{"Signed under-lease progress, retained inventory, and complete target still match preview?"}
  DAT2O -->|yes| DAT2N["Persist immutable no-change PostTakeoverCASValidationReceipt"]
  DAT2N --> DAT2B
  DAT2B --> DAT2E{"Effective terminal choice from current validation basis"}
  DAT2E -->|finish| DA5
  DAT2E -->|cancel with zero accepted batches| DAT5
  DAT2O -->|changed; cancel and batch now accepted| DATF["Fresh signed finish-only and partial-deletion recovery confirmation; cancel never reappears"]
  DATF --> DATFC["CAS finish reconfirmation as new validation basis plus manifest and durable runnable task atomically"]
  DATFC --> DA5
  DAT2O -->|changed; cancel and still zero batches| DATC["Fresh retained-inventory disclosure and typed cancel; recovery remains not-applicable"]
  DATC --> DATCC["CAS cancel reconfirmation as new validation basis; deterministic cancel remains receipt-first"]
  DATCC --> DAT5
  DAT2O -->|changed; finish| DATR["Fresh signed inventory/recovery confirmation; preserve accepted receipts"]
  DATR --> DATFR["CAS finish reconfirmation as new validation basis plus manifest and durable runnable task atomically"]
  DATFR --> DA5
  DAT5["Publish cancel terminal transition; retire old registrations; retain quarantined cloud payload"]
  DA5{"Exact ACK/retirement/not-required, retention, typed recovery, lease, and authoritative inventory gates satisfied?"}
  DA5 -->|no| DA6["Keep cleanup-pending; signed inventory, recovery, or snapshot-disposition reconfirmation"]
  DA6 --> DA5
  DA5 -->|yes| DA7B["Before each batch adopt/renew lease, prove key+token, revalidate recovery, delete only remaining manifest, CAS checkpoint"]
  DA7B -->|lease or key lost| DATW
  DATW -->|expired or handed off| DAT0
  DATW -. terminal outcome by current or higher owner .-> DA9
  DA7B --> DA7["Verify empty inventory; receipt-first publish eraseVerified with lease authority; delete lease key"]
  DA7 --> DA8["Cloud selected scope verified; device selected scope remains independent"]
  DA4R --> DA4A["Deliver each exact required-generation ACK, or persist retirement/not-required disposition"]
  DA4A --> DA4B{"Own disposition durable?"}
  DA4B -->|no| DA4A
  DA4B -->|yes| DA9{"Independent poll or late bootstrap terminal outcome"}
  DA4R --> DA9
  DA7 -. verified outcome .-> DA9
  DAT5 -. cancelled outcome .-> DA9
  DA9 -->|pending| DA9
  DA9 -->|eraseVerified| DA10["Cloud scope verified: clear retired binding/work/keys; report cloud erased"]
  DA9 -->|cancelled-to-local-only| DA10C["Cloud scope cancelled: clear retired binding/work/keys; report cloud payload retained"]
  DA8 --> DAJ{"Composite selected-scope join"}
  DA10 --> DAJ
  DA10C --> DAJ
  DAJ -->|device-only verified| DL19
  DAJ -->|device-only recovered| DAJ1["Terminal: device erase reversed by explicit local recovery; never eraseVerified"]
  DAJ -->|cloud-only verified| DL19
  DAJ -->|cloud-only cancelled| DAJ2["Terminal: cancelled-to-local-only; cloud payload retained"]
  DAJ -->|both verified| DL19
  DAJ -->|cloud cancelled and device verified| DAJ3["Terminal: device erased, cloud retained; combined command not eraseVerified"]
  DAJ -->|cloud verified and device recovered| DAJ4["Terminal: cloud erased, device recovered local-only"]
  DAJ -->|cloud cancelled and device recovered| DAJ5["Terminal: device and cloud retained after recovery plus cancel"]
  DAJ -->|selected sibling pending| DAJP["Preserve sibling freeze, recovery hold, exact receipts, and scoped keys"]
  DAJP -. next selected-scope terminal receipt .-> DAJ
  DAJ1 --> DL19
  DAJ2 --> DL19
  DAJ3 --> DL19
  DAJ4 --> DL19
  DAJ5 --> DL19
  DL13 -->|offline| DL14["Commit allowed local effect; queue acknowledgements"]
  DL13 -->|interrupted| DL15["Resume same deletion generation and child IDs"]
  DL15 --> DL13
  DL13 -->|ready| DL16["Atomic scoped commit"]
  DL14 --> DL16
  DL16 --> DL17{"Propagation or conflict failure?"}
  DL17 -->|yes| DL18["Keep tombstone and recovery evidence; retry or repair"]
  DL18 --> DL13
  DL17 -->|no| DL19["Report requested, cleanup-pending, or verified exact scope truthfully"]
```

### Deletion ownership subflow

```mermaid
flowchart LR
  DO0["Remove from list"] --> DO1["ListEntry only"]
  DO2["Clear Pile"] --> DO3["PileEntry only"]
  DO4["Remove download"] --> DO5["Device-local DownloadAsset only"]
  DO6["Remove log/progress"] --> DO7["Target semantic event plus audited correction"]
  DO8["Unfollow"] --> DO9["PodcastSubscription only"]
  DO10["Disconnect Trakt"] --> DO11["Credentials and adapter state; local history retained"]
  DO12["Trash item"] --> DO13["Recoverable soft marker/payload plus explicit dependent choices"]
  DO14["Purge"] --> DO15["Phase-one acknowledged purge barrier, then phase-two payload deletion and compact barrier"]
  DO16["Account erase"] --> DO17["Previewed graph, atomic source write freeze, surviving recovery decision, generation/ACK fence, independently verified scopes"]
```

Trace links:

- Requirements: `DT-LIB-010`, `DT-DATA-008`, `DT-SYNC-005`
- Data: `DATA-LIST-ENTRY-001`, `DATA-PILE-ENTRY-001`, `DATA-DOWNLOAD-ASSET-001`, `DATA-LOG-EVENT-001`, `DATA-LIBRARY-ITEM-001`, `DATA-TOMBSTONE-001`, `DATA-DEVICE-REGISTRATION-001`, `DATA-RECOVERY-POINT-001`, `DATA-STORE-OPERATION-001`
- Logic: `PS-DELETE-001`, `PS-ERASE-001`, `PS-STORE-OP-001`, `PS-DEVICE-ACK-001`, `PS-CLOUD-002`, `PS-TRAKT-003`, `PS-TXN-001`
- Accessibility: `AX-DELETE-001`, `AX-ACTION-002`, `AX-FOCUS-002`, `AX-ERROR-001`
- Tests: `TEST-LIB-006`, `TEST-REPO-006`, `TEST-CLOUD-004`, `TEST-CLOUD-010`, `TEST-CLOUD-017` through `TEST-CLOUD-031`, `TEST-BACKUP-009`, `TEST-BACKUP-010`, `TEST-BACKUP-015`, `TEST-BACKUP-019`, `TEST-BACKUP-022`, `TEST-BACKUP-023`, `TEST-PRIVACY-009` through `TEST-PRIVACY-013`

## `FLOW-DT-SETTINGS-001` — Preferences, private iCloud, permissions, and localization

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Open Settings, change private-iCloud intent, category/tab/default/layout/theme/privacy policy, or return from a system permission result. |
| Preconditions | Preference value validates independently of feature data; current system appearance, locale, permission, effective sync intent, binding, and paused/response-unknown work summaries are readable. |
| Happy path | Commit a local presentation preference, or preview and durably commit a private-iCloud opt-out/re-enable transition through `PS-CLOUD-PREFERENCE-001`; then rebuild only affected projections or scheduling. |
| Alternate path | Hide a module/category, reset to default, keep denied permission intent, select a supported light/dark theme pair, opt out while keeping the local library usable, or explicitly re-enable after reviewing reconciliation. |
| Failure and recovery | Invalid custom setting remains editable; denied/revoked permission preserves intent; pre-commit sync-transition failure preserves the prior effective intent. A committed re-enable whose reconciliation fails remains enabled-but-blocked behind its durable barrier. Retryable failure exposes a separate idempotent retry; conflict or missing review exposes a signed, generation-fenced plan-revision flow with cancel. No unapproved ordinary replication runs. Projection/job failure exposes retry. |
| Offline | Local preferences, themes, locale formatting, privacy controls, and opt-out work. Re-enable may commit intent but remains truthfully pending until account/binding/reconciliation checks can run. |
| Interruption | Each committed setting is independent; an uncommitted editor restores its prior value. A committed sync-choice receipt and any reconciliation-required barrier survive relaunch; response-unknown cloud work remains paused without receipt lookup while opted out, and ordinary replication remains blocked until re-enable reconciliation completes. |
| Cancel or no-op | Cancel writes no setting, changes no effective sync intent, and does not delete hidden data or paused cloud evidence; unchanged value produces no operation. |
| Ownership effect | `AppSettings` and `ThemePair` own presentation preferences only. The private-cloud opt-out preference is device-local under `DEC-SYNC-OPTOUT-001`; cloud-data deletion has its own authorization. Feature entities and language-neutral identity keys never change from presentation settings. |

```mermaid
flowchart TD
  %% FLOW-DT-SETTINGS-001
  ST0["Open setting or receive permission result"] --> ST1{"Setting and current state valid?"}
  ST1 -->|no| ST2["Explain invalid value; preserve prior committed setting"]
  ST2 --> ST3{"Repair, reset, or cancel"}
  ST3 -->|repair| ST1
  ST3 -->|reset| ST4["Prepare documented default"]
  ST3 -->|cancel| ST5["No-op: restore prior value and focus"]
  ST1 -->|yes| ST6{"Preference kind"}
  ST6 -->|theme| ST7["Resolve light/dark pair from system appearance"]
  ST6 -->|feature visibility| ST8["Prepare entry-point visibility only"]
  ST6 -->|permission intent| ST9{"System permission"}
  ST6 -->|privacy or behavior| ST10["Prepare scoped policy value"]
  ST6 -->|locale presentation| ST11["Preview externalized copy and locale-aware formatting"]
  ST6 -->|private iCloud intent| ST20A{"Requested intent already effective?"}
  ST6 -->|cancel| ST5
  ST20A -->|yes| ST5
  ST20A -->|no| ST20["Preview binding, paused work, response-unknown work, and local-only interval"]
  ST20 --> ST21{"Confirm exact opt-out or re-enable consequences?"}
  ST21 -->|no| ST5
  ST21 -->|yes| ST22["Run scope-neutral PS-CLOUD-PREFERENCE-001 transition"]
  ST22 --> ST23{"Durable transition result"}
  ST23 -->|pre-commit failure| ST24["Keep prior effective intent; perform no unapproved network work; offer retry"]
  ST24 --> ST20
  ST23 -->|opt-out committed| ST19
  ST23 -->|re-enable barrier committed| ST25["Show enabled, reconciliation required, and ordinary replication blocked"]
  ST25 --> ST26{"Exact reconciliation completion receipt committed?"}
  ST26 -->|pending or retryable failure| ST25
  ST26 -->|blocked; review required| ST27["Preview exact conflicts, evidence digests, and proposed plan revision"]
  ST27 --> ST28{"Confirm signed plan revision?"}
  ST28 -->|cancel| ST25
  ST28 -->|confirm| ST29["CAS immutable resolution receipts and next plan revision; retry reconciliation"]
  ST29 --> ST25
  ST26 -->|yes| ST19
  ST9 -->|denied or revoked| ST12["Retain intent and show recovery; schedule nothing"]
  ST9 -->|allowed| ST13["Prepare reconciliation job"]
  ST4 --> ST14{"Offline or interrupted?"}
  ST7 --> ST14
  ST8 --> ST14
  ST10 --> ST14
  ST11 --> ST14
  ST12 --> ST14
  ST13 --> ST14
  ST14 -->|offline| ST15["Commit local preference; queue optional work"]
  ST14 -->|interrupted| ST5
  ST14 -->|ready| ST16["Atomic AppSettings or ThemePair commit"]
  ST15 --> ST16
  ST16 --> ST17{"Projection or scheduling failure?"}
  ST17 -->|yes| ST18["Keep preference; expose retryable repair job"]
  ST17 -->|no| ST19["Apply presentation without deleting feature data"]
```

### Theme and localization subflow

```mermaid
flowchart LR
  TL0["System appearance"] --> TL1{"Light or dark"}
  TL1 -->|light| TL2["Selected light theme"]
  TL1 -->|dark| TL3["Selected dark theme"]
  TL2 --> TL4["Semantic color and contrast fallback"]
  TL3 --> TL4
  TL5["Locale, calendar, numbering, unit, and layout direction"] --> TL6["Externalized presentation formatting"]
  TL6 --> TL7["Bidirectional text and RTL-safe layout"]
  TL4 --> TL8["All active iPhone and iPad scenes update"]
  TL7 --> TL8
  TL8 --> TL9["Canonical IDs and stored meaning remain language-neutral"]
```

Trace links:

- Requirements: `DT-SYS-001`, `DT-SYS-002`, `DT-SYS-006`, `DT-SYS-009`, `DT-SHELL-006`, `DT-SYNC-011`
- Data: `DATA-APP-SETTINGS-001`, `DATA-THEME-PAIR-001`, `DATA-SYNC-OPERATION-001`, `DATA-OUTBOX-ENTRY-001`, `DATA-BACKGROUND-TASK-001`
- Logic: `PS-THEME-001`, `PS-LOCALIZATION-001`, `PS-JOB-001`, `PS-PRIVACY-001`, `PS-CLOUD-PREFERENCE-001`, `PS-TXN-001`
- Accessibility: `AX-COLOR-001`, `AX-CONTRAST-001`, `AX-TRANSPARENCY-001`, `AX-RTL-001`, `AX-SYNC-001`, `AX-ERROR-001`
- Tests: `TEST-SHELL-007`, `TEST-LIB-010`, `TEST-PLAN-004`, `TEST-PLAN-005`, `TEST-SYSTEM-010`, `TEST-CLOUD-032`, `TEST-AX-006`, `TEST-AX-008`, `TEST-FAULT-007`

## `FLOW-DT-SYSTEM-001` — Safe system entry

| Contract aspect | Normative behavior |
|---|---|
| Trigger | Spotlight, App Intent, Shortcut, Siri, main-app ShareLink, notification action, URL/deep link, or keyboard command; widget/control/Share-extension entry exists only when `DEC-SYSTEM-EXTENSIONS-001` is approved. |
| Preconditions | Request source, account namespace, entity identity, privacy allowlist, capability, and confirmation policy validate. |
| Happy path | Return a redacted read result or route an explicit mutation through the same idempotent repository command as the main app. |
| Alternate path | Disambiguate entities, open the app for confirmation, or reconcile a persisted Spotlight policy/index generation. Only after `DEC-SYSTEM-EXTENSIONS-001` approval may this flow publish/claim an App Group Share stage. |
| Failure and recovery | Missing/stale entity returns recoverable not-found; unauthorized/malformed request fails closed. Protected-data-unavailable keeps a typed temporary state. Spotlight lock safety uses only an at-rest allowlisted projection and generation-fenced invalidation, never an assumed lock callback. Only if `DEC-SYSTEM-EXTENSIONS-001` approves the target, extension timeout/crash before or after stage publication is receipt-first reconciled and preserves no canonical partial write. |
| Offline | Local index/read commands and local mutations work; external/provider resources degrade to declared local capability. |
| Interruption | Spotlight delete/rebuild resumes from its persisted policy/index generation. If the separately approved Share extension exists, extension/app handoff resumes by stable request/operation ID and fenced App Group claim; duplicate invocation returns the prior receipt. |
| Cancel or no-op | Cancel confirmation or ambiguous selection writes no canonical data and releases only operation-owned temporary/capability resources. If `DEC-SYSTEM-EXTENSIONS-001` approves share staging, its cancel path terminally marks and cleans only that exact stage. |
| Ownership effect | System surfaces own minimal generation-scoped projections only. If separately approved, the Share extension owns a temporary `writing/staged` artifact until the main app atomically claims it; only canonical repository owners write domain data. Persisted Spotlight and any approved App Group fields are redacted before storage. |

```mermaid
flowchart TD
  %% FLOW-DT-SYSTEM-001
  SY0["System surface request"] --> SY1{"Source, account, entity, and allowlist valid?"}
  SY1 -->|no| SY2["Fail closed with recoverable not-found or authorization error"]
  SY2 --> SY3{"Correct request, open app, or cancel"}
  SY3 -->|correct| SY1
  SY3 -->|open app| SY4["Handoff stable request ID to canonical route"]
  SY3 -->|cancel| SY5["No-op: release temporary files and return focus"]
  SY1 -->|yes| SY6{"Read or mutation"}
  SY6 -->|read| SY7["Build or load surface-specific privacy-safe projection"]
  SY6 -->|approved share stage only| SY18["Require DEC-SYSTEM-EXTENSIONS-001; publish reviewed minimal App Group manifest/payload"]
  SY6 -->|mutation| SY8{"Ambiguous, bulk, external, or destructive?"}
  SY8 -->|yes| SY9["Open explicit preview and confirmation"]
  SY8 -->|no| SY10["Build narrow idempotent repository command"]
  SY9 --> SY11{"Confirm?"}
  SY11 -->|no| SY5
  SY11 -->|yes| SY10
  SY18 --> SY19{"Main app claims exact stage and account/store generation?"}
  SY19 -->|yes| SY10
  SY19 -->|no, cancel, mismatch, or expiry| SY20["Terminally mark stage; release access and delete exact operation-owned bytes"]
  SY20 --> SY5
  SY7 --> SY7S{"Persisted Spotlight projection?"}
  SY7S -->|yes| SY7G["Require locked allowlist and current policy/index generation; stale generation deletes/rebuilds before ready"]
  SY7S -->|no| SY12
  SY7G --> SY12{"Offline, protected data, or dependency unavailable?"}
  SY10 --> SY12
  SY12 -->|offline| SY13["Use allowed local result or queue local-first mutation"]
  SY12 -->|protected data unavailable| SY13P["Return temporary locked state; open no store/stage; retry after unlock"]
  SY13P --> SY1
  SY12 -->|interrupted| SY14["Resume handoff by stable request ID or write nothing"]
  SY14 --> SY3
  SY12 -->|ready| SY15{"Execute"}
  SY13 --> SY15
  SY15 -->|read| SY16["Return redacted result and stable deep link"]
  SY15 -->|mutation| SY17["Atomic canonical commit and projection invalidation"]
  SY15 -->|failure| SY2
```

Required system child paths include an already-persisted Spotlight index across
lock, policy change, delete/rebuild interruption, stale-result activation, and
unlock; and Share staging before/after atomic publication, duplicate handoff,
claim response loss, canonical failure, account/store mismatch, protected data
unavailable, expiry, cancel, and cleanup interruption. Neither family may rely
on process lifetime to enforce privacy or exactly-once behavior.

### Deferred on-device intelligence reference

`DEC-INTELLIGENCE-001` defers Ask DownTimed and Foundation Models integration.
The diagram below is retained only as a future safety reference; it is not part
of `FLOW-DT-SYSTEM-001`, release-one scope, or a current implementation plan.

```mermaid
flowchart LR
  AI0["Person asks for explanation or suggestion"] --> AI1["Assemble minimum local redacted context"]
  AI1 --> AI2["Treat provider, RSS, and imported text as untrusted input"]
  AI2 --> AI3{"Requested tool allowlisted?"}
  AI3 -->|no| AI4["Refuse action and explain boundary"]
  AI3 -->|read only| AI5["Return source-linked explanation"]
  AI3 -->|mutation| AI6["Generate previewed canonical command"]
  AI6 --> AI7{"Explicit confirmation?"}
  AI7 -->|no| AI8["No-op: discard prepared command"]
  AI7 -->|yes| AI10{"External or destructive consequence?"}
  AI10 -->|yes| AI11["Show consequence-specific preview"]
  AI11 --> AI13{"Confirm consequence?"}
  AI13 -->|no| AI8
  AI13 -->|yes| AI9["Execute through repository invariant checks"]
  AI10 -->|no| AI9
  AI9 --> AI12["Commit locally and return receipt"]
```

Trace links:

- Requirements: `DT-SYS-003`, conditional `DT-SYS-004`, `DT-SYS-005`, `DT-SYS-009`; deferred reference `DT-SYS-007`
- Data: `DATA-APP-SETTINGS-001`, `DATA-DEVICE-STATE-001`, `DATA-OUTBOX-ENTRY-001`, `DATA-BACKGROUND-TASK-001`
- Logic: `PS-PRIVACY-001`, `PS-SPOTLIGHT-001`, `PS-INTENT-001`, `PS-TXN-001`; deferred reference `PS-AI-001`
- Accessibility: `AX-PRIVACY-001`, `AX-VOICEOVER-001`, `AX-FOCUS-002`, `AX-KEYBOARD-002`, `AX-COGNITIVE-001`
- Tests: `TEST-SHELL-003`, `TEST-SYSTEM-001` through `TEST-SYSTEM-007`, `TEST-PRIVACY-003`, `TEST-SEC-003`, `TEST-FAULT-010`; conditional future `TEST-SEC-004`

## Secondary and focused flow registry

The parity matrix uses focused `FLOW-DT-*` IDs below to address one bounded part of a canonical journey. Each inherits its parent contract's preconditions,
failure, recovery, offline, interruption, no-op/cancel, ownership, and complete
trace behavior. The specialized terminal outcome and trace anchor below narrow
the contract; they do not create another repository mutation path.

| Focused flow ID | Parent canonical flow | Specialized terminal outcome | DT / DATA / PS / AX / TEST anchor |
|---|---|---|---|
| `FLOW-DT-LAUNCH-001` | `FLOW-DT-ONBOARD-001` | Publish a usable local shell or a recoverable store state. | `DT-SHELL-003` / `DATA-DEVICE-STATE-001` / `PS-BOOT-001` / `AX-NAV-001` / `TEST-SHELL-001` |
| `FLOW-DT-NAV-001` | `FLOW-DT-ONBOARD-001` | Restore only current account/store-scoped routes and safe drafts; preserve task/selection/focus across compact/regular and Stage Manager transitions; keep windows independent; and validate same/interwindow copy/move drops against current source/destination revisions with a keyboard/VoiceOver destination-picker path. Stale, deleted, cross-account, protected-data-unavailable, or destructive-confirmation state restores to an explicit safe recovery/no-op. | `DT-SHELL-001`, `DT-SHELL-004` / `DATA-DEVICE-STATE-001` / `PS-BOOT-001` / `AX-FOCUS-003`, `AX-ACTION-001` / `TEST-SHELL-004`, `TEST-SHELL-006`, `TEST-AX-005`, `TEST-AX-009` |
| `FLOW-DT-DEEPLINK-001` | `FLOW-DT-SYSTEM-001` | Route a stable entity link or a recoverable not-found result. | `DT-SYS-003` / `DATA-CONTENT-001` / `PS-INTENT-001` / `AX-FOCUS-002` / `TEST-SHELL-003` |
| `FLOW-DT-PRIVACY-001` | `FLOW-DT-SYSTEM-001` | Emit only the selected surface's allowlisted, redacted projection. | `DT-SYS-003`, conditional `DT-SYS-004`, `DT-SYS-010` / `DATA-APP-SETTINGS-001` / `PS-PRIVACY-001` / `AX-PRIVACY-001` / `TEST-PRIVACY-003` |
| `FLOW-DT-WIDGET-001` | `FLOW-DT-SYSTEM-001` | Conditional alias only after `DEC-SYSTEM-EXTENSIONS-001`; render and mutate through the approved minimal projection and narrow command. | conditional `DT-SYS-004` / `DATA-APP-SETTINGS-001` / `PS-PRIVACY-001` / `AX-PRIVACY-001` / `TEST-SYSTEM-001` |
| `FLOW-DT-INTENT-001` | `FLOW-DT-SYSTEM-001` | Resolve one entity and confirm ambiguous, bulk, external, or destructive work. | `DT-SYS-003` / `DATA-OUTBOX-ENTRY-001` / `PS-INTENT-001` / `AX-VOICECONTROL-001` / `TEST-SYSTEM-002` |
| `FLOW-DT-CONTROL-001` | `FLOW-DT-SYSTEM-001` | Conditional alias only after `DEC-SYSTEM-EXTENSIONS-001`; execute one visible, idempotent control action with a truthful receipt. | conditional `DT-SYS-004` / `DATA-OUTBOX-ENTRY-001` / `PS-INTENT-001` / `AX-ACTION-001` / `TEST-SYSTEM-001` |
| `FLOW-DT-PURCHASE-001` | `FLOW-DT-SETTINGS-001` | Resolve only a separately approved cosmetic theme or supporter acknowledgement; every functional entry and command remains available regardless of purchase state. | `DT-SYS-008` / `DATA-APP-SETTINGS-001` / `PS-PURCHASE-001` / `AX-BASE-001` / `TEST-SYSTEM-009` |
| `FLOW-DT-CARPLAY-001` | `FLOW-DT-PLAYER-001` | Publish a privacy-safe Player template and route controls to the same playback state. | `DT-PLAYER-007` / `DATA-PLAYBACK-STATE-001` / `PS-PLAYER-REMOTE-001`, `PS-PLAYBACK-001` / `AX-PLAYER-001` / `TEST-PLAYER-012` |
| `FLOW-DT-PLAYER-SYSTEM-001` | `FLOW-DT-PLAYER-001` | Keep Now Playing, lock-screen, route, and in-app state coherent. | `DT-PLAYER-003` / `DATA-PLAYBACK-STATE-001` / `PS-PLAYER-REMOTE-001`, `PS-PLAYBACK-001` / `AX-PLAYER-001` / `TEST-SYSTEM-008` |
| `FLOW-DT-CATEGORY-001` | `FLOW-DT-SETTINGS-001` | Create, edit, hide, or restore a category without deleting its items. | `DT-LIB-008` / `DATA-CATEGORY-001` / `PS-CUSTOMIZE-001` / `AX-ERROR-001` / `TEST-LIB-010` |
| `FLOW-DT-FIELD-001` | `FLOW-DT-SETTINGS-001` | Validate and commit exactly one V1 text, number, date, link, checkbox, single-select, or multi-select definition/value; reject formula/currency definitions. | `DT-LIB-008` / `DATA-FIELD-DEF-001` / `PS-CUSTOMIZE-001` / `AX-TEXT-002` / `TEST-LIB-015` |
| `FLOW-DT-FIELD-RETIRE-001` | `FLOW-DT-SETTINGS-001` | Preview migration, retention, or deletion and preserve quarantined invalid values. | `DT-LIB-008` / `DATA-FIELD-VALUE-001` / `PS-CUSTOMIZE-001` / `AX-ACTION-002` / `TEST-LIB-011`, `TEST-LIB-015` |
| `FLOW-DT-LIST-001` | `FLOW-DT-TRIAGE-001` | Create Todo, Collection, or Smart Lists; place only into Todo/Collection via `ListEntry` or into Pile via `PileEntry`. Smart membership stays derived. | `DT-LIB-005` / `DATA-LIST-001`, `DATA-LIST-ENTRY-001`, `DATA-PILE-ENTRY-001` / `PS-LIST-001` / `AX-ACTION-001` / `TEST-LIB-005`, `TEST-LIB-008` |
| `FLOW-DT-LIST-EDIT-001` | `FLOW-DT-TRIAGE-001` | Rename, reorder, move, duplicate, archive, trash, or restore the chosen list owner. | `DT-LIB-006` / `DATA-LIST-001` / `PS-LIST-001`, `PS-RANK-001` / `AX-KEYBOARD-001` / `TEST-LIB-007`, `TEST-LIB-012` |
| `FLOW-DT-LIST-FILTER-001` | `FLOW-DT-TRIAGE-001` | Publish a stable local filtered view without materializing duplicate membership. | `DT-LIB-009` / `DATA-LIST-ENTRY-001` / `PS-QUERY-001` / `AX-TEXT-002` / `TEST-PERF-003` |
| `FLOW-DT-LIST-COMPLETE-001` | `FLOW-DT-TRIAGE-001` | Complete or reopen one ListEntry without changing item/session state implicitly. | `DT-LIB-005` / `DATA-LIST-ENTRY-001` / `PS-LIST-001` / `AX-ACTION-002` / `TEST-LIB-006` |
| `FLOW-DT-SMART-001` | `FLOW-DT-TRIAGE-001` | Evaluate a versioned rule into derived membership only. | `DT-LIB-007` / `DATA-SMART-RULE-001` / `PS-SMART-001` / `AX-TEXT-002` / `TEST-LIB-008` |
| `FLOW-DT-BULK-001` | `FLOW-DT-TRIAGE-001` | Apply stable child operations to the previewed selection and reconcile counts. | `DT-LIB-009` / `DATA-LIST-ENTRY-001` / `PS-TXN-001` / `AX-ACTION-001` / `TEST-REPO-011` |
| `FLOW-DT-PEOPLE-001` | `FLOW-DT-NOTE-001` | Create/select a private PersonReference and attach or remove one typed item/session/event context; name-only use survives Contacts denial and content credits never auto-merge. | `DT-PEOPLE-001`, `DT-PEOPLE-002` / `DATA-PERSON-REFERENCE-001`, `DATA-PERSON-CONTEXT-001`, device-local `DATA-CONTACT-LINK-001` / `PS-PEOPLE-001` / `AX-PRIVACY-001`, `AX-ACTION-001` / `TEST-PEOPLE-*` |
| `FLOW-DT-ENJOYING-001` | `FLOW-DT-TRACK-001` | Rebuild explainable active/resurfacing lanes from sessions/events while projecting at most one provisional current active-or-paused session, removing a successfully cancelled empty claim, and surfacing concurrent-start/lifecycle repair. | `DT-TRACK-008` / `DATA-TRACK-SESSION-001`, `DATA-TRACK-LIFECYCLE-EVENT-001` / `PS-QUERY-001` / `AX-PROGRESS-001` / `TEST-TRACK-001`, `TEST-TRACK-011`, `TEST-TRACK-013` through `TEST-TRACK-016` |
| `FLOW-DT-TRACK-MODE-001` | `FLOW-DT-TRACK-001` | Run the selected one of five modes, preserve old configuration interpretation, and distinguish commutative raw deltas from base-bound assertions. | `DT-TRACK-002` / `DATA-TRACK-CONFIG-001`, `DATA-PROGRESS-EVENT-001` / `PS-MODE-001`, `PS-PROGRESS-001` / `AX-PROGRESS-001` / `TEST-TRACK-006`, `TEST-TRACK-012` |
| `FLOW-DT-TV-COMPLETE-001` | `FLOW-DT-TV-001` | Append explicit episode/range child completions and rebuild progress. | `DT-TV-002` / `DATA-CHECKPOINT-COMPLETION-001` / `PS-TV-002` / `AX-ACTION-002` / `TEST-TV-007` |
| `FLOW-DT-TV-SKIP-001` | `FLOW-DT-TV-001` | Record a skip in episode/checkpoint progress distinct from completion and retain it through projection rebuild. | `DT-TV-002` / `DATA-CHECKPOINT-COMPLETION-001` / `PS-TV-002` / `AX-TV-001` / `TEST-TV-002` |
| `FLOW-DT-TV-REFRESH-001` | `FLOW-DT-TV-001` | Ingest provider hierarchy/release-zone changes without relabeling canonical history or comparing a LocalDate directly to an Instant. | `DT-TV-005` / `DATA-PROVIDER-SNAPSHOT-001` / `PS-TV-003` / `AX-TV-001` / `TEST-TV-009`, `TEST-FAULT-009` |
| `FLOW-DT-TV-NEW-001` | `FLOW-DT-TV-001` | Add new seasons/episodes and recompute current caught-up plus structured known/unknown remaining-time state. | `DT-TV-004` / `DATA-CONTENT-001` / `PS-TV-003` / `AX-TV-001` / `TEST-TV-003`, `TEST-TV-010` |
| `FLOW-DT-PLAYER-FOLLOW-001` | `FLOW-DT-PLAYER-001` | Resolve feed identity and commit follow/unfollow while retaining listening history. | `DT-PLAYER-001` / `DATA-PODCAST-SUBSCRIPTION-001` / `PS-PLAYER-001` / `AX-PLAYER-002` / `TEST-PLAYER-001` |
| `FLOW-DT-QUEUE-001` | `FLOW-DT-PLAYER-001` | Add, reorder, or play a stable QueueEntry without changing download ownership. | `DT-PLAYER-002` / `DATA-QUEUE-ENTRY-001` / `PS-QUEUE-001` / `AX-ACTION-001` / `TEST-PLAYER-003` |
| `FLOW-DT-QUEUE-DISPOSITION-001` | `FLOW-DT-PLAYER-001` | Mark played, skipped, or archived as distinct dispositions. | `DT-PLAYER-008` / `DATA-QUEUE-ENTRY-001` / `PS-QUEUE-001`, `PS-PLAYBACK-001` / `AX-ACTION-002` / `TEST-PLAYER-002` |
| `FLOW-DT-DOWNLOAD-001` | `FLOW-DT-PLAYER-001` | Verify, expose, evict, retry, or remove only the device-local audio asset. | `DT-PLAYER-005` / `DATA-DOWNLOAD-ASSET-001` / `PS-DOWNLOAD-001` / `AX-PLAYER-001` / `TEST-PLAYER-007` |
| `FLOW-DT-PLAYER-FINISH-001` | `FLOW-DT-PLAYER-001` | Apply explicit played/completion and configured Logbook policy without inferring from seek/archive. | `DT-PLAYER-008` / `DATA-LOG-EVENT-001` / `PS-PLAYBACK-001` / `AX-PLAYER-001` / `TEST-PLAYER-002` |
| `FLOW-DT-PLAN-TASK-001` | `FLOW-DT-PLAN-001` | Commit a typed task and optional reminder/completion projection. | `DT-PLAN-001` / `DATA-PLANNER-ENTRY-001` / `PS-PLAN-001`, `PS-REMINDER-001`, `PS-PLAN-LIFECYCLE-001` / `AX-PLAN-001` / `TEST-PLAN-007` |
| `FLOW-DT-PLAN-NOTE-001` | `FLOW-DT-PLAN-001` | Commit a Planner note distinct from a private item/session note. | `DT-PLAN-001` / `DATA-PLANNER-ENTRY-001` / `PS-PLAN-001` / `AX-TEXT-002` / `TEST-PLAN-001` |
| `FLOW-DT-PLAN-EVENT-001` | `FLOW-DT-PLAN-001` | Preserve tagged all-day/floating/zoned/range time semantics. | `DT-PLAN-001` / `DATA-PLANNER-ENTRY-001` / `PS-PLAN-001` / `AX-PLAN-001` / `TEST-PLAN-001` |
| `FLOW-DT-PLAN-ITINERARY-001` | `FLOW-DT-PLAN-001` | Commit ordered trip itinerary children with independent links/attachments. | `DT-PLAN-004` / `DATA-ITINERARY-001` / `PS-ITINERARY-001` / `AX-PLAN-001` / `TEST-PLAN-009` |
| `FLOW-DT-PLAN-BUDGET-001` | `FLOW-DT-PLAN-001` | Create/compare named budget scenarios; preserve typed projected/actual expenses, decimal amounts, and ISO currency without implicit conversion; and expose deterministic, non-color per-currency within/near/exceeded/indeterminate status with threshold and unknown counts. | `DT-PLAN-006` / `DATA-BUDGET-001`, `DATA-EXPENSE-001` / `PS-BUDGET-001`, `PS-EXPENSE-001` / `AX-TEXT-002`, `AX-CHART-001` / `TEST-PLAN-008` |
| `FLOW-DT-PLAN-RELEASE-001` | `FLOW-DT-PLAN-001` | Reconcile derived release evidence while preserving a user-pinned occurrence. | `DT-PLAN-007` / `DATA-PLANNER-ENTRY-001` / `PS-RELEASE-001` / `AX-PLAN-001` / `TEST-PLAN-006` |
| `FLOW-DT-PLAN-SUMMARY-001` | `FLOW-DT-PLAN-001` | Publish Upcoming/Today/Past/Someday views without duplicating entries. | `DT-PLAN-002` / `DATA-PLANNER-ENTRY-001` / `PS-QUERY-001` / `AX-NAV-001` / `TEST-PLAN-001` |
| `FLOW-DT-EXPORT-001` | `FLOW-DT-BACKUP-001` | Create an account/store-bound documented export with stable IDs/provenance, safe pending canonical intent, disclosed exclusions, verified atomic publication, and a recovery receipt. | `DT-DATA-004` / `DATA-ATTACHMENT-001`, `DATA-RECOVERY-POINT-001`, `DATA-STORE-OPERATION-001` / `PS-EXPORT-001` / `AX-PRIVACY-001` / `TEST-BACKUP-007`, `TEST-BACKUP-008`, `TEST-BACKUP-013`, `TEST-BACKUP-020` |
| `FLOW-DT-LIST-SEND-001` | `FLOW-DT-BACKUP-001` | Build one versioned redacted list package, verify counts/checksum, and hand the independent-copy file to the system share sheet or cancel before handoff. | `DT-DATA-009` / `DATA-LIST-PACKAGE-001` / `PS-LIST-PACKAGE-001` / `AX-IMPORT-001`, `AX-PRIVACY-001` / `TEST-LIST-PACKAGE-001`, `TEST-LIST-PACKAGE-002` |
| `FLOW-DT-LIST-IMPORT-001` | `FLOW-DT-IMPORT-001` | Validate and stage a list package, review probable duplicates, and atomically create an independent recipient-owned copy or cancel/reject with no partial graph. | `DT-DATA-009`, `DT-LIB-003` / `DATA-LIST-PACKAGE-001`, `DATA-LIST-001`, `DATA-LIBRARY-ITEM-001` / `PS-LIST-PACKAGE-001` / `AX-IMPORT-001`, `AX-ERROR-001` / `TEST-LIST-PACKAGE-003` through `TEST-LIST-PACKAGE-005` |
| `FLOW-DT-RESTORE-001` | `FLOW-DT-BACKUP-001` | Bound-copy and validate source account/schema/scopes, atomically pin preview artifacts to commit ownership, disposition/consume the exact protected source genesis proof, create a surviving rollback point, fork immutable staging into a new fenced store/cloud generation, and atomically commit or return a terminal rollback receipt without a double append or cleanup race after crash. | `DT-DATA-005` / `DATA-IMPORT-ARTIFACT-001`, `DATA-DEVICE-STATE-001`, `DATA-RECOVERY-POINT-001`, `DATA-STORE-OPERATION-001` / `PS-RESTORE-001` / `AX-ERROR-001` / `TEST-BACKUP-006`, `TEST-BACKUP-014`, `TEST-BACKUP-016` through `TEST-BACKUP-018`, `TEST-BACKUP-021` through `TEST-BACKUP-024`, `TEST-REPO-012`, `TEST-CLOUD-016`, `TEST-CLOUD-028` |
| `FLOW-DT-DELETE-ALL-001` | `FLOW-DT-DELETE-001` | Preview exact scope/recovery, type-confirm, atomically freeze source and registration operations, publish barrier plus authenticated server lease/key verifier, satisfy exact generation dispositions, retention, recovery and authoritative inventory, fence every batch/checkpoint, support expired-owner takeover or pre-delete cancel-to-local-only, publish/adopt the truthful terminal outcome, reconcile every device local-only, and verify final control-key cleanup. | `DT-DATA-008` / `DATA-TOMBSTONE-001`, `DATA-DEVICE-REGISTRATION-001`, `DATA-RECOVERY-POINT-001`, `DATA-STORE-OPERATION-001` / `PS-ERASE-001`, `PS-DEVICE-ACK-001` / `AX-DELETE-001` / `TEST-PRIVACY-009` through `TEST-PRIVACY-013`, `TEST-CLOUD-017` through `TEST-CLOUD-031`, `TEST-BACKUP-015`, `TEST-BACKUP-022`, `TEST-BACKUP-023` |
| `FLOW-DT-STATS-001` | `FLOW-DT-LOG-001` | Derive deterministic activity/count/time/streak/rating summaries plus textual equivalents. | `DT-LOG-005` / `DATA-LOG-EVENT-001` / `PS-STATS-001` / `AX-CHART-001` / `TEST-LOG-006` |
| `FLOW-DT-THEME-001` | `FLOW-DT-SETTINGS-001` | Resolve paired theme from system appearance with semantic accessibility fallbacks. | `DT-SYS-001` / `DATA-THEME-PAIR-001` / `PS-THEME-001` / `AX-CONTRAST-001` / `TEST-SHELL-007` |
| `FLOW-DT-SMART-AI-001` | deferred; no current parent flow | Future reference for an explainable local read or previewed canonical command. It is not a current route or requirement. | deferred `DT-SYS-007` / `DATA-APP-SETTINGS-001` / `PS-AI-001` / `AX-COGNITIVE-001` / conditional future `TEST-SEC-004` |

### Shell and system focused flows

```mermaid
flowchart TD
  SS0["FLOW-DT-LAUNCH-001: open usable local state"] --> SS1["FLOW-DT-NAV-001: restore generation-scoped iPhone or iPad scene navigation"]
  SS1 --> SS1A{"Scene lifecycle event"}
  SS1A -->|size transition| SS1B["Preserve task, safe draft, selection, and logical focus in new composition"]
  SS1A -->|new/restored window| SS1C["Resolve route against current account/store; reject stale confirmation or protected state"]
  SS1A -->|same/interwindow drag| SS1D["Preview copy/move; validate minimal ID payload plus source/destination revisions; offer destination picker"]
  SS1B --> SS2{"System entry"}
  SS1C --> SS2
  SS1D --> SS2
  SS1A -->|none| SS2
  SS2 -->|link| SS3["FLOW-DT-DEEPLINK-001: resolve stable route"]
  SS2 -->|widget| SS4["FLOW-DT-WIDGET-001: use minimal projection"]
  SS2 -->|intent| SS5["FLOW-DT-INTENT-001: resolve and confirm entity command"]
  SS2 -->|control| SS6["FLOW-DT-CONTROL-001: invoke narrow idempotent action"]
  SS3 --> SS7["FLOW-DT-PRIVACY-001: redact before visual or spoken output"]
  SS4 --> SS7
  SS5 --> SS7
  SS6 --> SS7
  SS7 --> SS8{"Surface included in this approved release?"}
  SS8 -->|no| SS9["Explain unavailable future surface; no purchase may unlock a functional route"]
  SS8 -->|Player system| SS10["FLOW-DT-PLAYER-SYSTEM-001: one playback state"]
  SS10 --> SS11["FLOW-DT-CARPLAY-001: privacy-safe template and same controls"]
```

### Organization focused flows

```mermaid
flowchart TD
  OR0["FLOW-DT-CATEGORY-001: category lifecycle"] --> OR1["FLOW-DT-FIELD-001: typed field definition and value"]
  OR1 --> OR2{"Retire field?"}
  OR2 -->|yes| OR3["FLOW-DT-FIELD-RETIRE-001: preview migrate, retain, or delete"]
  OR2 -->|no| OR4["FLOW-DT-LIST-001: create or place into list"]
  OR3 --> OR4
  OR4 --> OR5["FLOW-DT-LIST-EDIT-001: edit list owner and order"]
  OR5 --> OR6["FLOW-DT-LIST-FILTER-001: derived filtered view"]
  OR6 --> OR7{"List behavior"}
  OR7 -->|complete| OR8["FLOW-DT-LIST-COMPLETE-001: ListEntry only"]
  OR7 -->|rule| OR9["FLOW-DT-SMART-001: evaluate versioned SmartRule"]
  OR7 -->|selection| OR10["FLOW-DT-BULK-001: stable child operations and counts"]
  OR7 -->|send copy| OR12["FLOW-DT-LIST-SEND-001: versioned redacted package"]
  OR8 --> OR11["FLOW-DT-ENJOYING-001: independently derived session lanes"]
  OR9 --> OR11
  OR10 --> OR11
  OR12 --> OR11
```

### Tracking and TV focused flows

```mermaid
flowchart LR
  FT0["FLOW-DT-TRACK-MODE-001: choose and version one of five modes"] --> FT1{"TV action"}
  FT1 -->|complete| FT2["FLOW-DT-TV-COMPLETE-001: explicit episode child events"]
  FT1 -->|skip| FT3["FLOW-DT-TV-SKIP-001: skip distinct from completion"]
  FT1 -->|refresh| FT4["FLOW-DT-TV-REFRESH-001: provider hierarchy evidence"]
  FT4 --> FT5["FLOW-DT-TV-NEW-001: add new content and recompute current caught-up"]
  FT2 --> FT6["Rebuild TV projections without rewriting history"]
  FT3 --> FT6
  FT5 --> FT6
```

### Player focused flows

```mermaid
flowchart LR
  FP0["FLOW-DT-PLAYER-FOLLOW-001: resolve and follow feed"] --> FP1["FLOW-DT-QUEUE-001: stable queue order"]
  FP1 --> FP2["FLOW-DT-DOWNLOAD-001: verified device-local file"]
  FP1 --> FP3["PlaybackState independent of file"]
  FP2 --> FP3
  FP3 --> FP4{"Disposition"}
  FP4 -->|played| FP5["FLOW-DT-PLAYER-FINISH-001: apply explicit Logbook policy"]
  FP4 -->|skip or archive| FP6["FLOW-DT-QUEUE-DISPOSITION-001: no implicit completion"]
  FP5 --> FP7["Preserve queue, playback, file, and history ownership boundaries"]
  FP6 --> FP7
```

### Planner focused flows

```mermaid
flowchart TD
  PP0["Planner entry type"] -->|task| PP1["FLOW-DT-PLAN-TASK-001"]
  PP0 -->|note| PP2["FLOW-DT-PLAN-NOTE-001"]
  PP0 -->|event| PP3["FLOW-DT-PLAN-EVENT-001"]
  PP0 -->|trip| PP4["FLOW-DT-PLAN-ITINERARY-001"]
  PP4 --> PP5["FLOW-DT-PLAN-BUDGET-001: budget and expense ownership"]
  PP0 -->|provider release| PP6["FLOW-DT-PLAN-RELEASE-001"]
  PP1 --> PP7["FLOW-DT-PLAN-SUMMARY-001: derive timeline views"]
  PP2 --> PP7
  PP3 --> PP7
  PP5 --> PP7
  PP6 --> PP7
```

### Data movement focused flows

```mermaid
flowchart LR
  DML0["FLOW-DT-LIST-SEND-001: independent copy package"] --> DML1["FLOW-DT-LIST-IMPORT-001: review and create recipient-owned copy"]
  DM0["FLOW-DT-EXPORT-001: portable documented export"] --> DM1{"Use"}
  DM1 -->|recovery input| DM2["FLOW-DT-RESTORE-001: isolated validation and dry run"]
  DM1 -->|recovery decision| DM3["FLOW-DT-DELETE-ALL-001: partition surviving recovery points and type-confirm"]
  DM2 --> DM4["Bounded staging fork, exact-once append, new store/cloud generation, atomic commit or terminal rollback"]
  DM3 --> DM5["Generation-fenced selected-scope erase: preserve nonsecret phase receipts until both scopes verify"]
```

### Projection, theme, and deferred-intelligence reference

```mermaid
flowchart LR
  PI0["Canonical semantic events"] --> PI1["FLOW-DT-STATS-001: deterministic visual and textual summaries"]
  PI2["System appearance plus ThemePair"] --> PI3["FLOW-DT-THEME-001: semantic accessible presentation"]
  PI4["Future separately approved intelligence milestone"] -.-> PI5["Deferred FLOW-DT-SMART-AI-001 reference"]
  PI5 --> PI6{"Explicit confirmation for mutation?"}
  PI6 -->|no| PI7["No-op"]
  PI6 -->|yes| PI8["Canonical repository command"]
```
