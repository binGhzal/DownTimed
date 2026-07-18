# Approved Parity Expansion and Roadmap Placeholders

<!-- markdownlint-disable MD013 MD029 MD060 -->

Status: approved product decisions; Figma is authorized only as downstream
brainstorming/alignment and is not a prerequisite or authority for SwiftUI
implementation or release

Decision date: 2026-07-15 (Asia/Dubai)  
Prototype: [DownTimed Product Prototype](https://www.figma.com/design/Y5KzcyAvFffRRKexBgps2b?node-id=126-85)  
Primary gap register: [20 Sofa and Listy parity gap audit](20-sofa-listy-parity-gap-audit.md)  
Brainstorm input: repository-owner attachment reviewed on 2026-07-15; the
machine-local attachment path is intentionally not retained.

## Decision

DownTimed adopts every compatible contradiction correction,
`specified-not-prototyped`, `partial`, `candidate-decision`,
`decision-gated`, P0, P1, and P2 product outcome in the parity audit and the
approved policy package. Runtime-only outcomes become explicit validation
fixtures and remain runtime claims rather than Figma claims. Per-list Face ID
is the only comparator feature candidate explicitly rejected by the user.

Figma and SwiftUI may both consume these locked product decisions. Figma never
becomes an intermediate approval gate: Apple HIG/SDK behavior and verified
native runtime/tests control platform implementation and release evidence.

This approval does not collapse release sequencing. Release one remains the
tracker-first iPhone and iPad product with exactly Library, Enjoying, and
Logbook as root destinations. Later modules remain visible in documentation
and on a dedicated Figma roadmap page, but they have no release-one tab,
route, setting, entitlement, persistence promise, or fake interactive flow.

The brainstorming attachment is an input, not authority. Existing locked
privacy, ownership, platform, data-integrity, and release-scope decisions take
precedence when its wording conflicts with the normative product suite.

## Source precedence

1. Explicit user decisions, including this approval and the Face ID rejection.
2. Locked decisions and invariants in [00 Scope and decisions](00-scope-and-decisions.md).
3. Normative requirements in [03 Information architecture](03-downtimed-information-architecture.md), [04 Domain and sync](04-downtimed-domain-and-sync.md), and [05 Pseudocode](05-downtimed-pseudocode.md).
4. Apple's current HIG and installed SDK behavior for platform semantics, plus
   verified SwiftUI runtime/tests for implementation and release truth.
5. Verified outcomes in the comparator evidence and parity ledgers.
6. Figma and the brainstorming attachment, where compatible with the sources
   above and only as downstream alignment evidence.

Comparator trade dress, business models, and platform-specific layout are not
copied. Sofa and Listy evidence informs jobs, states, and workflow completeness;
DownTimed retains its original Apple-native design.

## Locked product boundary

| Concern | Approved boundary |
|---|---|
| Platforms | Native SwiftUI for iPhone and iPad, minimum iOS/iPadOS 26.0. |
| Root navigation | Exactly Library, Enjoying, and Logbook. |
| Ownership | One person's private library; local data is canonical. |
| iCloud | Disclosed default-on private synchronization with device-level opt-out; never presented as immediate or canonical. |
| Visual language | System typography, semantic colors, native navigation and controls, artwork-rich content, and lime `#C6FF24` as the only interface tint. |
| Sharing | Static exports and recipient-owned independent list packages; no live cross-person authority. |
| Release scope | Complete the tracker vertical slice before implementing later modules. |
| Explicit rejection | No per-list Face ID feature, setup, lock state, recovery flow, or reserved release-one route. |

## Approved feature policies

### Ratings

- Provide an optional first-party five-star rating with half-star increments.
- Rating is always skippable and never blocks completion or logging.
- Preserve raw value, scale, target, source, provenance, and correction history.
- Distinguish unrated from zero.
- Permit targets only for `LibraryItem`, `TrackingSession`, and `LogEvent` in
  release one.
- Do not add episode, checkpoint, chapter, track, or level ratings until the
  roadmap decision is activated.

### Rich Todo placement fields

- Priority, deadline, subtasks, and reminders are optional metadata owned by
  one `ListEntry` in a Todo List.
- The fields remain collapsed until the user adds one.
- They do not create a Planner entry, global urgency queue, or pressure-based
  home dashboard.
- Completion changes only that placement. Sibling placements in other Todo
  Lists remain unchanged unless the user previews and confirms a separate
  cross-list bulk command.

### Places and specialized templates

- Places are a private Library category experience with list and map views,
  manual entry, replaceable provider matches, permission states, offline
  behavior, and clear location-privacy copy.
- Places do not introduce Planner, Trips, itinerary, weather, or budget routes.
- Wine, Beer, Manga, Anime, Social, and Places begin as bundled custom-category
  templates using the ordinary category and Ingredient systems.
- A template becomes a permanent built-in category only after specialized
  identity, provider, search, or tracking behavior justifies the complexity.

### Search and discovery

- Search local data first and group results by items, lists/groups, tags,
  notes, Logbook context, and provider discovery.
- Show why a result matched and disclose network-backed provider sections.
- Include typed filters and category browsing.
- Do not add a generic network Trending lane until a provider, terms, privacy
  behavior, disabled state, and verified user job are approved.
- Deterministic resurfacing lanes remain explainable and local. Model-backed
  natural-language creation stays on the roadmap.

### Metadata and Date Added

- Provider Refetch always opens a before/after preview.
- User-authored and manually accepted values remain authoritative.
- Cover no-change, offline, partial-provider failure, accepted changes,
  receipt, correction, and undo states.
- Preserve immutable capture time. Editing Date Added creates an auditable
  corrected display date rather than rewriting provenance.

### Content relationships

- Surface canonical `ContentRelation` data in Library item detail rather than
  leaving it as an invisible storage concern.
- Support parent/child, season/episode, artist/album/track, book/edition,
  franchise/collection, sequel, prequel, spin-off, remake, adaptation, and
  shared-universe relationships where valid for the content kinds.
- Let a user inspect, add, revise, remove, and reorder user-owned relationships
  with provider/manual provenance and duplicate/cycle validation.
- Provider suggestions never overwrite user-authored relationship decisions;
  uncertain matches enter review.
- Relationship edits do not merge item identity or transfer list, progress,
  history, rating, note, or attachment ownership implicitly.

### Notifications

- Request notification permission only when the user enables a reminder.
- Support global and per-item/category settings, batching, denial, Settings
  recovery, stale-notification repair, and deep links into current state.
- A reminder is optional context, not a completion demand.

### Export and sharing

- Distinguish JSON, CSV, Markdown, static image, independent list package,
  diagnostic archive, and lossless backup.
- Every export shows included scope and information that will be omitted or
  flattened.
- Static image sharing requires a preview, layout choice, privacy redaction,
  rendering failure, and native system-share handoff.
- No hosted, public, interactive, or synchronized list is created.

### Backup automation

- Default destination is an app-owned `DownTimed Backups` location in iCloud
  Drive.
- When data changed, attempt at most one backup per day while the app is
  active; background creation is opportunistic and never described as
  guaranteed by iOS.
- Retain 7 verified daily, 4 weekly, and 12 monthly recovery points.
- Never remove the last verified compatible recovery point automatically.
- Pause creation on insufficient storage and keep existing verified points.
- Show history, Create Now, verification, exclusions, automation limitations,
  corruption, wrong-key, merge/replace conflict, and recovery results.
- Portable-backup encryption and key-recovery policy remain an architecture
  gate; the prototype may show the state but must not invent the mechanism.

### Imports

Source-aware prototype priority is:

1. Sofa and Listy;
2. TV Time and Trakt;
3. Letterboxd;
4. Pocket and Simkl;
5. IMDb, Goodreads, Hardcover, and StoryGraph;
6. Pinboard, Raindrop, Instapaper, and OPML;
7. generic CSV, text, files, archive, and backup.

Each adapter covers source instructions, input validation, sample rows,
field/status/value mapping, alternate matches, row inclusion, duplicate
decisions, unsupported/lost-field disclosure, pause/cancel/resume, count
reconciliation, rollback, Undo Import, history, and duplicate rerun.

### Apple-system entry points

- The inbound Share Extension accepts URL, plain text, image, and file inputs
  and stages only a minimal preview, source reference, optional note, and
  destination intent. The main app alone resolves identity and commits
  canonical data.
- Its closed lifecycle is `prepared` -> `claimed` -> exactly one of
  `committed`, `cancelled`, `failed`, or `expired`. Duplicate handoff,
  protected-data unavailability, account/store mismatch, app termination,
  retry, and cleanup preserve that exactly-once boundary.
- The flow includes suggested destination, create-list-in-flow, duplicate
  review, cancel, expiration, retry, receipt, and cleanup states.
- Tracker widgets cover Continue, Next Episode, Pinned List, Pile, and Quick
  Log.
- Controls cover Add to Pile, Quick Log, and Mark Next Episode Watched.
- Sensitive content redacts while protected data is unavailable. Mutations use
  narrow idempotent App Intents and confirmation where required.
- Shared With You always enters private capture review and never gives the
  sender authority over the resulting item. It creates no synchronization,
  acknowledgement, update propagation, read receipt, or control path back to
  the sender.
- Focus Filters alter visible Library and Enjoying projections only. They show
  an active-state banner and one-tap reset and never mutate membership.
- Exact App Group identifier, manifest fields, protection class, namespace,
  expiry, cleanup, and command authority remain an implementation architecture
  gate that must be resolved before adding an entitlement or target.

## Release-one navigation and flows

```mermaid
flowchart TD
  Shell["Adaptive DownTimed shell"] --> Library
  Shell --> Enjoying
  Shell --> Logbook

  Library --> Organize["Pile, Pinned, Recently Added, Tags, Lists, Archive"]
  Library --> Capture["Search, Capture, Share intake, Imports"]
  Library --> Detail["Items, Places, metadata, fields, notes"]
  Library --> Settings["Settings and Data Management"]

  Enjoying --> Lanes["All, Finish Tonight, On a Roll, Dusty, categories"]
  Enjoying --> Session["Tracking session and checkpoint flows"]
  Session --> Receipt["Completion, repeat, reopen, rating, Logbook receipt"]

  Logbook --> Feed["History, filters, grouped occurrences"]
  Logbook --> Correction["Event detail, correction, recovery"]
  Logbook --> Stats["Summary, Habits, Milestones, Fun Facts"]

  External["Widget, Control, Shortcut, Spotlight, notification, Shared With You"] --> Resolve["Resolve or confirmation sheet"]
  Resolve --> Library
  Resolve --> Enjoying
  Resolve --> Logbook
```

External entry points never become additional root destinations.

## Figma expansion architecture

Continue the existing prototype rather than creating a competing visual
direction. Preserve current SF Pro typography, local semantic variables,
artwork patterns, native iOS/iPadOS 26 components, and the existing three-root
shell.

### Section K — Correct existing contradictions

1. Make Todo completion placement-local and add the sibling-isolation result.
2. Remove Currency examples from release-one Ingredient screens.
3. Replace the unaired hard prohibition with a protected default, reviewed
   override, receipt, and undo.
4. Distinguish Files/Open In from the newly approved Share Extension staging
   path.
5. Replace natural-language Smart List entry with templates and a structured,
   inspectable rule builder.

### Section L — Complete Library organization

Add connected screens and states for:

- Tags hub, detail, picker, quick tag, search, and bulk tag;
- Pinned lists/items, pin receipts, and manual pinned order;
- Recently Added as a derived projection with provenance;
- all/category Library scope, Recently Added inclusion preference, and
  disabled-category behavior;
- complete list and group create/edit/rename/reorder/move/duplicate/archive/
  trash/restore/collapse/pin, icon/cover, description, and placement receipts;
- separate Archive and Trash;
- mixed Collection and Todo exemplars;
- presentation/Data Card editor, artwork fit, density, columns, visible
  metadata, inline typed-field editing, and title/cover visibility;
- grouping, collapsible sections, multi-value groups, No Property, and grouping
  combined with filtering, sorting, and manual order;
- Pile reorder/configuration, receipt, undo, and non-gesture alternative;
- Select/Deselect All, section-boundary behavior, complete/tag/pin/unpin/
  assign/move/copy/remove bulk commands, stale destinations, scope warnings,
  partial failure, receipt, and undo;
- active filters, counts, clear-all, and explained empty results;
- explicit last-interaction, platform, genre, tracking status, completion
  status, category, Ingredient, person, list-context, and manual-order sort/
  filter vocabulary;
- Smart List method chooser, templates, structured builder, preview,
  active/inactive filters, recomputation, invalid/schema repair, and draft
  recovery, including Date Edited, Pinned Items, Has Sticky Note, Sticky Note
  Content, Title, and Lists rules;
- Ingredient suggestions, seven approved value types, global order,
  field/category/session/checkpoint scope, conditional availability, number
  formats, link title plus URL, select-option identity/reorder/migration,
  disable/retire/delete, receipts, and exact dependent Smart-rule repair;
- custom-category templates, defaults, fields, tracking choice, visibility,
  and dependency-aware retirement;
- scope-aware item/list commands for pin, copy, move, repeat, Log Again, deep
  link, remove placement, archive, trash, result, and undo;
- bundled inspiration lists and private independent-package import; and
- collapsed optional Todo priority, deadline, subtasks, and reminders.

### Section M — Capture, search, items, and Places

Add:

- post-capture Organize, Start Tracking, Quick Log, and backdated Logbook
  choices;
- optional category-first onboarding with skip, edit, confirmation, completion,
  and recovery;
- local/provider search provenance plus loading, offline, empty, partial
  failure, retry, and ranking explanation, with distinct no-local-result,
  no-provider-result, per-provider loading/failure, local-index failure/rebuild,
  retryable/permanent provider failure, continue-local, and manual-capture exits;
- Share Extension preview, note, destination suggestion, create-list,
  duplicate review, commit, cancel, expiration, cleanup, and receipt;
- meaningful manual/detail/edit exemplars for every supported category,
  including description, canonical URL/source, category metadata, field values,
  artwork, provenance, provider-match preview, and duplicate review;
- separate-instance review for editions, platforms, campaigns, and
  playthroughs;
- Provider Refetch comparison and protected user overrides;
- auditable Date Added correction;
- searchable-note results and correction/recovery; and
- private Place list/map, manual and provider-backed identity, permission,
  revocation, offline, empty, and privacy states; and
- relationship view/edit/reorder/review for structural, franchise, sequence,
  remake, adaptation, and shared-universe edges, including invalid cycle,
  duplicate relation, missing target, provider disagreement, receipt, and undo.

### Section N — Enjoying, tracking, and ratings

Add:

- complete Finish Tonight, On a Roll, and Dusty results with eligibility
  explanations, remaining-time/unit ordering, dismiss/snooze, empty, and
  return states;
- Abandon, Reopen, Repeat/new session, accidental-finish recovery, and
  completion summary;
- Just Enjoying start, safe cancel, finish, repeat, and no fabricated numeric
  progress;
- Quick Log now/historical date, collapsed repeats, expand, Log Again,
  correction, and undo;
- Simple Counter typed units, unknown target, corrections, valid time
  remaining, partial-completion choice, and no forced 100 percent;
- Journal create/edit/remove/restore, attachment, interrupted draft, and
  conflict-safe correction;
- mode-change compatibility preview, preserved history, incompatible-target
  explanation, cancel, commit receipt, and later reversal;
- checkpoint creation/bulk generation, reorder, ordered/unordered behavior,
  skip/exclusion, mark-through/range, undo, and derived completion; and
- optional five-star/half-star set, revise, clear, backdate, history,
  comparison, completion rating, and correction flows for approved targets.

### Section O — TV, people, notes, and notifications

Add:

- global and per-show tracking, progress, spoiler, caught-up, season-collapse,
  and reminder preferences;
- season completion, specials review, unaired override, skip, watched-through,
  range undo, backdating, ambiguous order, and provider-reorder recovery;
- new-content refresh, permission, denial, delivery, batching, deep link,
  stale-notification repair, and settings;
- People hub, create/edit/archive, merge review, role management, search,
  privacy, Contacts permission/denial/revocation, and device-local linkage; and
- note/attachment add, remove, failure, correction, restore, unavailable
  protected data, interrupted draft, and concurrent correction.

### Section P — Logbook and Statistics

Add:

- year, month, custom date range, category, event, state, people, list, and
  source filters;
- active-filter summary, counts, clear-all, and empty result;
- grouped Quick Logs, podcast/show episodes, shows, and TV seasons with expand
  and Log Again;
- correction lineage, unavailable/trashed subject, Restore Event, conflict,
  export range, and history preserved across metadata changes;
- Stats Summary with ranges, category drill-down, inclusion rules, accessible
  table, no-data, and error states;
- Habits covering day/time, weekday/weekend, episode gaps, release-day,
  binge/abandonment, companion, and solo/accompanied patterns; and
- streaks, timelines, milestones, year-over-year comparisons, rankings,
  genre/decade/creator analysis, Fun Facts, explanations, and data-quality
  exclusions.

### Section Q — Data, Settings, and Apple-system surfaces

Add:

- the complete source-aware import catalog and lifecycle;
- export format, scope, preview, loss disclosure, result, and failure;
- Markdown export and static redacted image sharing;
- independent list-package sending/import;
- backup history, Create Now, destination, cadence, retention, verification,
  automation limits, insufficient storage, corrupt/wrong-key, conflict, and
  last verified recovery point;
- complete Settings families for Appearance, Library, Pile, Categories,
  Enjoying, Tracking, TV, Logbook, Search, Notifications, Sync, Data, Privacy,
  System, Diagnostics, and About/Support;
- an exact App Intent/Shortcut matrix covering item add/manual add/link/add to
  Pile/add to list/open/set field/add note; list create/open/add/remove/copy/
  move/pin; tracking start/pause/resume/abandon/finish; Logbook Quick Log/
  backdate/correct/remove/Log Again; TV/checkpoint mark episode/season/through/
  undo; search/open result/show Continue; and Ingredient create/set value;
- confirmation for destructive, broad, identity-changing, privacy-sensitive,
  season/range, correction, and removal mutations, plus ambiguity, locked,
  stale, denied, unavailable, idempotent-retry, and recovery states;
- Spotlight inclusion, redaction, opt-out, deep link, deleted/stale repair,
  and protected-data fixtures;
- Share Extension URL/text/image/file intake and its prepared, claimed,
  committed, cancelled, failed, expired, duplicate-handoff, protected-data,
  account/store mismatch, retry, and cleanup states;
- widget/control gallery, configuration, privacy preview, redaction,
  confirmation, unavailable, and stale-target repair;
- Shared With You private capture review with no synchronization,
  acknowledgement, update propagation, read receipt, or sender control;
- Focus Filter setup, active state, empty state, recovery, and reset; and
- iCloud default-on disclosure, opt-out, two-device convergence, account
  change, offline queue, conflict, stale data, protected-data unavailable,
  non-authoritative-cloud explanation, retry, and local-success receipt.

### Section R — Adaptive and accessibility proof

For each major flow, include representative:

- compact and large iPhone layouts;
- iPad source/content/detail layouts in portrait, landscape, split widths, and
  Stage Manager-sized windows;
- state preservation while resizing or rotating;
- two-window ownership, restoration, and stale-selection repair;
- largest Dynamic Type, VoiceOver order/actions, Full Keyboard Access, pointer,
  Voice Control/Switch Control affordances, RTL, Increase Contrast, Reduce
  Motion/Transparency, Differentiate Without Color, announcements, and
  color-independent meaning;
- focus restoration after sheets, errors, cancellation, mutation receipts,
  resizing, and navigation return; and
- accessible tables or text alternatives for charts and maps.

## Reusable component work before expansion

Promote existing patterns into reusable components before multiplying states:

- iPhone push and page-sheet shells;
- iPad source/content/detail shell;
- artwork-rich Item Card and configurable Data Card;
- form/settings row;
- filter chip and active-filter banner;
- status/provenance row;
- preview/confirmation sheet;
- receipt with Undo;
- empty/offline/error/recovery state;
- scope-aware command menu;
- metadata diff row; and
- accessible Stats card and table.

Reuse the existing Apple switches, system bars, menus, sheets, search, date
controls, variables, and local component patterns rather than recreating them.

## Cross-cutting mutation and failure contract

Every mutating flow must expose:

1. exact scope and affected owner;
2. safe cancel or no-op exit;
3. confirmation when the effect is destructive, broad, sensitive, or
   ambiguous;
4. a terminal receipt describing what actually committed;
5. undo, correction, retry, or recovery appropriate to the operation; and
6. provenance sufficient to explain imported, provider, system, and user
   values.

Where applicable, connected Figma coverage includes loading, empty, offline,
permission denied, stale, protected-data unavailable, conflict, partial
failure, interrupted draft, retry, cancellation, and restoration. Annotation
alone does not count as a workflow.

## Roadmap placeholder page

Create a separate Figma page named `03 — Roadmap Placeholders`. It is a memory
and dependency map, not a release-one route. Cards must be visibly labeled
`Later` and must not link from the release-one shell.

| Planned module | Placeholder records |
|---|---|
| Player (V2) | Podcast/audio playback, queue, downloads, background audio, CarPlay, playback-to-Logbook policy, and media authority. |
| Planner (V3) | Tasks, notes, events, releases, reminders, calendar/reminders integration, and lifecycle-to-Logbook policy. |
| Trips | Itinerary, Maps, weather, packing, attachments, budgets, expenses, and trip summary. |
| Reader | Offline article extraction, reading position, highlights, text-to-speech, source rights, and failure/recovery. |
| Intelligence | Ask DownTimed, natural-language Smart Lists/search, Foundation Models capability/language boundaries, explanations, drafts, and confirmation-gated edits. |
| Advanced Ingredients | Currency with exact original amount/currency and Formula with dependency, recomputation, error, and migration rules. |
| Component ratings | Episode, chapter, track, level, and checkpoint rating ownership and aggregation. |
| Mac | A separately approved Mac project with Mac-native shell, commands, windows, import/export, and bulk workflows; not a Catalyst-derived iPad design. |
| Expanded recommendations | Additional deterministic signals and lanes, and later model assistance, without turning downtime into a completion queue. |
| Expanded provider integrations | Apple Music/MusicKit, additional metadata providers, streaming availability, multiple Trakt accounts, and provider-specific capabilities after terms and authority review. |

Permanently rejected concepts remain documented below but do **not** appear on
the Figma roadmap page or anywhere else in the prototype:

- per-list Face ID;
- public profiles or social graph;
- public list publication;
- live collaborative or synchronized cross-person lists; and
- an app-owned service backend that becomes authority over private data.

## Architecture gates that remain open

The approval does not choose values that require framework prototypes,
commercial terms, threat modeling, or recovery evidence:

- production local-store implementation;
- metadata provider/caching/licensing matrix;
- portable-backup encryption and key recovery;
- exact Share Extension/App Group identifier, data-protection contract, and
  entitlement set;
- deletion, account-change, erase-barrier, and restore edge policies still
  marked open in the decision ledger; and
- launch localization set.

Figma may represent the decision surfaces, disclosures, and failure states. It
must not present an unselected technical value as approved.

## Prototype acceptance gates

The expanded prototype is reviewable only when:

1. every K-through-R screen root is named and mapped to a requirement/flow;
2. every visible primary control has a reaction or is explicitly marked as a
   non-primary visual fixture;
3. every reaction destination resolves and no release-one path enters the
   roadmap page;
4. no Face ID list surface exists;
5. no Currency/Formula, natural-language Smart List, component rating, Player,
   Planner, Trip, Reader, Mac, public/social, or live-sharing behavior appears
   as a release-one capability;
6. Todo completion is placement-local, unaired handling is reviewable, and
   provider refresh preserves user overrides;
7. representative iPhone and iPad screenshots pass visual comparison for
   typography, spacing, clipping, artwork fit, radii, and system controls;
8. Present-mode walkthroughs prove the primary Library, Enjoying, Logbook,
   Share intake, import, export, backup, widget/control, notification, and
   recovery journeys;
9. the accessibility and adaptive-state matrix is represented and later
   validated in SwiftUI; and
10. the coverage ledger continues to distinguish Figma structure from runtime
    proof, persistence proof, and full comparator parity.

Full parity remains unclaimable until the remaining Sofa parent workflows are
atomized and Listy has a comparable atomic denominator. A prototype addition
does not repair missing comparator evidence by itself.

## Validation method

- Use the Figma document API for deterministic node creation, variables,
  components, reactions, naming, and structural validation.
- Use Computer Use for Present-mode navigation, live interaction, viewport
  behavior, screenshots, and app UI states the document API cannot prove.
- Use Computer Use and record/replay evidence to re-verify Sofa and Listy on
  iOS through iPhone Mirroring and on Mac where the Mac product is relevant.
  Every capture records app version, platform, date, subscription/account
  state, workflow ID, atomic outcome, and evidence limitation.
- Do not infer iPad behavior from iPhone, Mac, Catalyst, or resized Mac
  captures. DownTimed's iPad design is original and validated on its own iPad
  simulator/device widths.
- Compare prototype screenshots against the existing DownTimed reference
  screens at matching viewports; do not treat screenshots alone as QA.
- Verify fonts remain SF Pro, lime remains the only interface tint, semantic
  variables are used, and Apple kit instances are not detached or imitated.
- Record Figma node IDs, reactions, representative screenshots, remaining
  runtime-only checks, and roadmap-page boundaries in the coverage ledger.

## Ordered execution

1. Correct Section K contradictions.
2. Promote reusable components.
3. Build and validate Sections L through Q one bounded cluster at a time.
4. Add Section R adaptive/accessibility fixtures alongside each completed
   cluster rather than at the end only.
5. Create the disconnected Roadmap Placeholders page.
6. Run structural reaction validation.
7. Walk the primary flows with Computer Use at representative iPhone and iPad
   viewports.
8. Reconcile the coverage ledger and architecture gates.

Historical product decision, now satisfied: Swift implementation did not begin
from these additions until the user approved their product direction. Owning
normative documents record that authorization. Product 19 records only
downstream Figma alignment; Figma is optional and never a gate. Applicable
runtime, accessibility, persistence, and release evidence remains mandatory and
must not be inferred from product or prototype approval.
