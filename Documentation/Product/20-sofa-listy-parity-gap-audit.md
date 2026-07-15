# Sofa and Listy Parity Gap Audit

<!-- markdownlint-disable MD013 MD029 MD060 -->

Status: verified product/prototype gap register; not implementation status or
automatic scope adoption

Reference date: 2026-07-15 (Asia/Dubai)

DownTimed Figma: [Product Prototype](https://www.figma.com/design/Y5KzcyAvFffRRKexBgps2b?node-id=126-85)
Current captures: [current parity recheck](../Research/Competitor-Audit-2026-07-15/current-parity-recheck/README.md)

## Outcome

DownTimed does **not** yet have defensible Sofa or Listy feature parity.

- The [Sofa evidence ledger](16-comparator-parity-ledger.md) decomposes 208
  atomic children from only 35 of 219 recorded parent workflows. The remaining
  184 Sofa parents have not received the same atomicity audit.
- [Listy is explicitly excluded](16-comparator-parity-ledger.md) from the
  current atomic denominator. Its evidence is current and useful, but still
  qualitative and platform-scoped.
- The [Figma coverage ledger](19-figma-prototype-coverage-ledger.md) records 131
  screen roots and 1,025 structural transitions, but keeps every flow **In
  progress**. It is not Present-mode, persistence, accessibility, sync, or
  runtime proof.
- The current prototype is a strong release-one foundation. It already covers
  the correct private, local-first product model, but it is not yet complete
  enough to approve implementation as Sofa/Listy-equivalent.

This audit distinguishes missing DownTimed outcomes from competitor-specific
trade dress, business models, platforms, or deferred products. A comparator
feature does not become a requirement merely because it exists.

## Current first-party references

Sofa sources used to reconcile live surfaces:

- [Editing Lists](https://www.sofahq.com/support/groups-and-lists/editing-lists/)
- [Data Cards](https://www.sofahq.com/support/groups-and-lists/data-card-layout/)
- [Grouping](https://www.sofahq.com/support/groups-and-lists/grouping-items-in-a-list/)
- [Bulk Actions](https://www.sofahq.com/support/groups-and-lists/multi-select-and-bulk-actions/)
- [Smart Lists](https://www.sofahq.com/support/smart-lists/creating-smart-lists/)
- [Ingredients](https://www.sofahq.com/support/ingredients/creating-ingredients/)
- [TV Tracking](https://www.sofahq.com/support/progress-tracking/tracking-tv-shows/)
- [Stats](https://www.sofahq.com/support/logbook/logbook-stats-and-insights/)
- [Imports](https://www.sofahq.com/support/data-management/import-from-other-services/)

Listy sources used to reconcile the installed apps:

- [Current App Store listing](https://apps.apple.com/us/app/listy-watchlist-tracker/id1496035097)
- [Creating Lists](https://listy.is/help/creating-lists/)
- [Import catalog](https://listy.is/import/)
- [Share Extension](https://listy.is/help/save-links-sharing-extension/)
- [Widgets](https://listy.is/help/how-to-add-a-widget/)
- [iPad product article](https://listy.is/blog/2026/03/21/listy-ipad-app-organize-your-life-on-a-bigger-screen/)
- [Updates archive](https://listy.is/updates/), which is stale for the current
  1.9.3 App Store build and was not treated as the sole authority

## Classification

| Label | Meaning |
|---|---|
| `contradiction` | The prototype conflicts with an approved DownTimed invariant or decision. Correct before adding more coverage. |
| `specified-not-prototyped` | The normative product requires the outcome, but no complete connected Figma path proves it. |
| `partial` | A surface exists, but important branches, states, results, or organization are absent. |
| `candidate-decision` | The comparator outcome is real and potentially useful, but DownTimed has not adopted it. |
| `decision-gated` | An open `DEC-*` choice must be resolved before final UI or implementation. |
| `deferred-or-rejected` | The outcome is intentionally outside release one or conflicts with the product boundary. |
| `runtime-only` | Figma may show the state, but only SwiftUI/runtime tests can verify it. |

## Fix these contradictions first

| Priority | Prototype evidence | Conflict | Required correction |
|---|---|---|---|
| P0 | `L06` (`154:2127`), `L11` (`157:9897`), and `L13` (`175:9549`) | The prototype says completing an item hides it from every Todo List. Approved ownership makes completion local to one canonical `ListEntry`; sibling placements do not mutate. | Change the copy and result to list-entry-local completion. Any cross-list operation must be a separate previewed bulk command, not an implicit side effect. |
| P0 | `L08` (`157:2367`) and `ING01` (`192:25422`) | “Price Paid — Currency” violates the locked seven release-one field types. Currency and Formula are deferred. | Replace it with an approved type or label it as a clearly deferred example outside the release-one flow. |
| P0 | generic checklist `T04` (`169:4421`), protected episode `TV02` (`169:4961`), revealed episode `TV03` (`188:7239`), and watched-through review `TV04` (`188:7384`) | The prototype hard-prohibits marking unaired episodes or leaves no reviewed exception path. The approved flow supports an explicit reviewed include-unaired choice; older and newer Sofa sources also conflict. | Show the protected default plus a separately confirmed include-unaired branch. Never change unaired state silently. |
| P0 | `C07` (`192:25270`) | “Share Sheet” reads as an approved inbound Share Extension even though no extension, App Group, or entitlement is approved. | Relabel the current path as main-app Open In/shared-file handoff, or mark the inbound extension path Later under `DEC-SYSTEM-EXTENSIONS-001`. |
| P0 | `L07` and `L07B` | “Describe it” designs through an unresolved natural-language parser/model grammar. Ask DownTimed and Foundation Models are deferred. | Keep structured inspectable rules. Move natural-language creation behind an explicit later decision with deterministic fallback, correction, and device/language boundaries. |

## Release-one organization gaps

These are the highest-value missing pages and behaviors because organization is
the shared core of Sofa, Listy, and DownTimed.

| Outcome | Status | Exact DownTimed gap |
|---|---|---|
| Reusable tags | `specified-not-prototyped` | `DT-LIB-008` already owns tags. Add a Tags hub, Tag detail/cross-list collection, tag picker/editor, quick tag, search result, and bulk tag flow. Tags must not be re-modeled as Ingredients. |
| Pinned lists and items | `specified-not-prototyped` | `DT-LIB-009` requires pins, but there is no dedicated Pinned destination/section, pin/unpin result, sortable pinned order, or distinction from task priority. |
| Recently Added | `specified-not-prototyped` | Add a derived Library projection with item/list provenance and open-item behavior. Do not create another physical list. |
| Library category scope | `partial` | Add Listy's observed all-category/category-specific Library selector, define how disabled categories behave, and let the user include or exclude Recently Added without deleting or reclassifying items. |
| Complete list/group lifecycle | `partial` | Connect rename, reorder, move, duplicate, archive, trash, restore, collapse, pin, manual order, icon/cover, description, and placement receipts. Creation and Trash alone are insufficient. |
| Archived Lists and Groups | `specified-not-prototyped` | Trash is not Archive. Add a distinct archive browser, restore destination, and copy explaining preserved memberships/history. |
| Mixed lists | `partial` | The domain already supports heterogeneous membership. Add one real mixed Collection/Todo exemplar and prove sort, filter, bulk, and detail behavior without inventing a new list kind. |
| List presentation editor | `partial` | Add large/medium/data-oriented density, adaptive columns, configurable property rows, inline typed-field editing, artwork shape, fixed cover versus natural-aspect fit, and title/cover visibility. |
| Grouped-list behavior | `partial` | Add collapsible groups, a No Property bucket, multi-valued membership in every applicable group, and grouping combined with filters/sort/manual order. |
| Pile organization | `partial` | Connect manual reorder, Data Card configuration, pin/unpin, a non-gesture reorder alternative, result receipt, and undo. |
| Bulk selection | `partial` | Add Select/Deselect All, Complete, Pin, Unpin, pinned/regular/completed scope warnings, section-boundary handling, stale destinations, partial failure, receipts, and undo. |
| Active filters | `partial` | Show a visible active-filter summary, multiselect status behavior, clear-all action, result count, and empty result explanation. |
| Sort/filter vocabulary | `partial` | Prove last interaction, platform, genre, tracking status, completion status, category, Ingredient, person, and list context. Generic “Sort” and “Filter” controls are not evidence. |
| Smart List methods | `partial` | Add template choice, structured from-scratch construction, active/inactive filters, live preview, save, recomputation, no-result, invalid-rule repair, schema-change repair, and interrupted-draft recovery. The rule vocabulary must explicitly cover Date Edited, Pinned Items, Has Sticky Note, Sticky Note Content, Title, and Lists as observed in Sofa. Natural language remains gated. |
| Ingredient administration | `partial` | Add suggested templates, global order, field/category/session/checkpoint scope, conditional availability, number formats, link title plus URL, select-option identity/reorder/migration, disable/retire/delete, receipts, and Smart-rule repair. |
| Custom-category administration | `specified-not-prototyped` | Add create/edit pages for name, symbol, artwork shape, default tracking/checkpoint type, assigned fields, Smart/grouping availability, Enjoying visibility, templates/suggestions, and dependency-aware retirement. `CAT01` only previews dependencies. |
| Full command menus | `partial` | Prove item/list commands for pin, copy, move, repeat, Log Again, deep link, remove placement, archive, trash, and undo with scope-aware language. |
| Starter/example lists | `candidate-decision` | Listy exposes inspiration/downloadable examples. A private bundled template gallery or recipient-owned package could reduce setup friction without accounts or publication. |

## Capture, onboarding, search, and item gaps

| Outcome | Status | Missing coverage |
|---|---|---|
| Post-capture next step | `partial` | After saving, offer Organize only, Start Tracking, Quick Log, or Add to Logbook with an explicit date. Preserve the user's original destination. |
| Share-capture richness | `decision-gated` | Listy previews the link, accepts a note, suggests destinations, and can create a list in-flow. DownTimed may mirror the outcome only after the extension/App Group decision; the main app can still provide equivalent review after Open In. |
| Category-first onboarding | `partial` | Add an optional artwork-backed starter selection, editable defaults, a completion/next-action page, skip, and recovery. Never create content without confirmation. |
| Global search provenance | `partial` | Group results by local item, containing list/group, notes, tags, Logbook context, and provider discovery. Show why each result matched. |
| Search states | `partial` | Add provider loading, local-only/offline, no local result, no provider result, per-section provider failure, retry, and ranking explanation. Trending/tokens remain gated by `DEC-SEARCH-001`. |
| Manual items | `partial` | Add description, canonical URL/source, category-specific metadata, field values, artwork, provenance, provider-match preview, and duplicate review. One generic form cannot prove every category. |
| Category-specific detail | `partial` | Prove meaningful book/audiobook, game/platform, podcast/episode, album/track, app, board game, and link/article detail/edit paths rather than only book/TV exemplars. |
| Metadata refresh | `partial` and `decision-gated` | Add preview, source/provenance comparison, accepted changes, preserved user edits/notes, no-change, offline, partial-provider failure, and result receipt after the provider matrix is resolved. |
| Searchable notes | `partial` | Prove note matches, snippet/provenance, edit/delete/correction, conflict, and unavailable-protected-data states. |

## Enjoying and tracking gaps

| Outcome | Status | Missing coverage |
|---|---|---|
| Finish Tonight, On a Roll, Dusty | `specified-not-prototyped` | Each lane needs real results, eligibility/explanation, sort by time/units remaining, dismiss/snooze, empty state, and return behavior. A lane name alone is not a workflow. |
| Tracking lifecycle | `partial` | Add Abandon plus receipt, repeat/new-session, accidental-finish Reopen, and completion summary with start, finish, elapsed time, progress snapshot, and relevant statistics. |
| Generic Checklist | `partial` | `T04` proves a generic Checklist surface, but not its complete lifecycle. Add checkpoint creation, bulk generation, naming/reordering, ordered/unordered behavior, skip/exclusion, mark-through/range, undo, and completion derivation. TV episodes are not a substitute for this evidence. |
| Journal lifecycle | `partial` | Add edit, remove, restore, attachment states, interruption recovery, and conflict-safe correction for existing entries. |
| Just Enjoying | `partial` | Prove start, safe cancel, finish, completion summary, repeat, and no fabricated quantitative progress. |
| Quick Log | `partial` | Prove Log Now, historical date, collapsed repeated occurrences, expand, Log Again, correction, and undo across supported categories. |
| Simple Counter | `partial` | Prove typed unit, unknown total, corrections, time remaining where valid, partial completion choice, and safe mode change. |
| Mode changes | `partial` | Show compatibility preview, preserved history, incompatible target explanation, cancel, commit receipt, and later reversal without data loss. |
| Completion rating | `decision-gated` | Listy prompts/stores personal ratings and shows them in detail, sharing, and Logbook. DownTimed cannot design the control until `DEC-RATING-001` chooses the display model. |

## TV, notes, and people gaps

| Outcome | Status | Missing coverage |
|---|---|---|
| TV preferences | `partial` | Add per-show/global track-by choice, progress display, spoiler policy, caught-up filter, collapsible seasons, season-level alternative, and new-content reminders. |
| Episode operations | `partial` | Add specials/unaired preview, season completion, skip, range undo, watched-through undo, backdated season/range result, ambiguous ordering, and provider-reorder recovery. |
| Resurfacing and notifications | `partial` / `decision-gated` | Prove new episode/season refresh, season-completion Logbook event, permission request/denial, delivery, deep link, stale notification, and settings. Notification policy must be explicit. |
| People manager | `specified-not-prototyped` | Add create/edit/archive person, role assignment/removal, merge/duplicate review, Contacts link/denial/revocation, search, and privacy copy. |
| Notes and attachments | `partial` | Add delete/correct/restore, attachment add/remove/failure, protected-data unavailable, and concurrent-correction states. |

## Logbook and statistics gaps

| Outcome | Status | Missing coverage |
|---|---|---|
| Logbook filters | `partial` | Add year/month/date range, category, event type, state, people, list/source, and clear-all pages with result counts and empty states. |
| Grouped history | `partial` | Add collapsed repeated Quick Logs, podcast/show episode grouping, TV season grouping, expand, Log Again, and corrected-event lineage. |
| Event recovery | `partial` | Add unavailable/trashed subject, actual Restore Event result, correction conflict, export-range selection, and preserved history after item edits. |
| Stats Summary | `partial` | Current totals/duration/day/category examples need range selection, category drill-down, accessible data table, inclusion rules, and no-data/error states. |
| Habits | `specified-not-prototyped` | Add day/time, weekend/weekday, gaps, release-day behavior, binge/abandonment, companion, and solo/accompanied analysis. |
| Fun facts and milestones | `specified-not-prototyped` | Add streaks, timelines, rankings, milestones, year-over-year comparisons, genre/decade/creator analysis, explanations, and data-quality exclusions. |

## Data, backup, settings, and Apple-system gaps

| Outcome | Status | Missing coverage |
|---|---|---|
| Approved import catalog | `partial` | Current Figma exposes only part of the normative catalog. Add Letterboxd, IMDb, Goodreads, Hardcover, StoryGraph, Trakt files, TV Time, generic CSV/text/files, archive/backup, and OPML as appropriate. |
| Additional source adapters | `candidate-decision` | Sofa, Listy, Simkl, Pocket, and other named sources require explicit adapter, authorization, mapping, loss-reporting, and maintenance decisions. A name-only row or generic CSV path does not establish source parity. |
| Source-specific import | `specified-not-prototyped` | Add instructions, file/source validation, summary/sample rows, field/status/value mapping, alternate match, per-row include/exclude, duplicate decisions, unsupported/lost-field disclosure, cancel/resume, count reconciliation, rollback, Undo Import, history, and duplicate rerun. |
| Listy/Pocket migrations | `partial` | Current Listy imports include IMDb, Goodreads, Pocket, Pinboard, Raindrop, Letterboxd, Instapaper, TV Time, and Trakt. Generic CSV is not equivalent to source-aware mapping and loss reporting. |
| Export formats | `partial` | Distinguish human export, interoperable JSON/CSV/Markdown, static image, list package, diagnostic archive, and lossless backup. Markdown and static-image export are candidates, not silently adopted. |
| Backup management | `partial` and `decision-gated` | Add backup history, Create Now, destination/capability/exclusions, verification, automation status/failure, corrupt archive, wrong key, insufficient storage, merge/replace conflict, and last verified recovery point. Cadence/retention wait for `DEC-BACKUP-SCHEDULE-001`. |
| Settings families | `partial` | `SET01`–`SET03` cover the root, Sync, and Data, but the remaining families are absent. Add Appearance; Library/Pile/category/region defaults; Home/Enjoying presentation; tracking, TV, and Logbook defaults; search; notifications; privacy; system/Spotlight; diagnostics; About/Support. Keep Player/Planner settings with those future modules. |
| App Intents and Shortcuts | `partial` | Define exact typed entities and create/find/open/update actions for items, lists, Logbook, tracking, TV, checkpoints, search, and Ingredients. Add confirmation, ambiguity, locked, stale, denied, unavailable, and recovery states. |
| Spotlight | `runtime-only` | Prove index inclusion/redaction, result display, deep link, deleted/stale repair, protected-data behavior, and opt-out. An in-app page alone cannot verify indexing. |
| Share Extension/widgets/controls | `decision-gated` | Listy exposes Share Extension, list/pending/random widgets, Lock Screen widgets, and Shortcuts. No DownTimed target, App Group, or entitlement is approved. |
| Shared With You and Focus Filters | `candidate-decision` | These are real Apple-system integrations but have no DownTimed authority, privacy, or lifecycle contract yet. Do not infer them from Spotlight or list packages. |
| iCloud convergence | `runtime-only` | Prove default-on disclosure, opt-out, two-device convergence, account change, offline queue, conflicts, deletion barriers, protected-data readiness, and non-authoritative cloud behavior. |
| iPad/multiwindow | `runtime-only` | Static endpoints do not prove live resize, rotation, Stage Manager, two independent scenes, New Window empty selection, restoration, focus/scroll preservation, stale selection repair, or command non-replay. |
| Accessibility | `runtime-only` | Prove VoiceOver, Voice Control, Switch Control, Full Keyboard Access, largest Dynamic Type, Reduce Motion/Transparency, Increase Contrast, Differentiate Without Color, RTL-safe layout, and accessible chart data. |

## Current Listy capabilities that need a decision, not automatic adoption

| Comparator outcome | Disposition |
|---|---|
| Per-list Face ID | `candidate-decision`: requires lock ownership, setup, unlock, search/Spotlight redaction, recovery, shared-device, and export behavior. |
| Static item/list image sharing | `candidate-decision`: compatible with private ownership if the preview is redacted and produces a non-live copy. |
| Interactive/public list sharing | `deferred-or-rejected`: conflicts with private recipient-owned copies and no-publication policy. |
| Rich To-Do priority, deadline, subtasks, and notifications | `candidate-decision`: do not turn media Todo Lists into a task manager. These likely belong to the deferred Planner task model. |
| Restaurant/Place map-first lists | `candidate-decision`: custom categories can store items, but dedicated POI identity, map metadata, permissions, offline/error, and privacy contracts would be new scope. |
| Wine, Beer, Manga, Anime, Social, and other templates | `candidate-decision`: custom categories provide a fallback. Select built-ins only when specialized metadata/search/tracking earns the complexity. |
| Edit Date Added | `candidate-decision`: requires provenance/correction history and import semantics. |
| Provider Refetch | `decision-gated`: useful, but final UX depends on provider/provenance decisions. |
| Downloadable inspiration lists | `candidate-decision`: prefer bundled templates or independent list packages over accounts/publication. |
| Markdown export | `candidate-decision`: low-risk interoperability candidate; still needs schema/version/loss disclosure. |

## Already covered well

The audit does not recommend replacing these foundations:

- exactly Library, Enjoying, and Logbook in release one;
- Pile;
- distinct Todo, Collection, and Smart List semantics;
- groups, mixed membership, manual items, reusable tags, and seven approved
  custom-field types in the domain model;
- duplicate review and user-authoritative metadata;
- five tracking modes plus Quick Log and historical dates;
- TV episodes, watched-through review, caught-up state, spoilers, and
  resurfacing;
- event-based Logbook with correction lineage;
- private notes and companion context;
- independent recipient-owned list packages;
- staged import and explicit restore outcomes;
- local-first behavior and default-on private iCloud with opt-out; and
- original width-driven iPad composition.

These are architecturally stronger than the comparator shortcuts. They need
complete prototype and runtime evidence, not replacement concepts.

## Deliberate exclusions and later products

The following are not accidental parity gaps:

- Sofa's five-tab navigation, hideable/reorderable tabs, Player, and Planner in
  release one;
- Player queue, playlists, downloads, Now Playing, mini-player, podcast
  settings, CarPlay, and playback controls;
- Planner Today/Upcoming/Past/Someday, tasks, notes, trips, maps, weather,
  budgets, and attachments;
- Mac, Apple Watch, Apple TV, Vision, Android, or web-app targets under the
  current iPhone/iPad platform decision;
- competitor branding, trade dress, theme catalogs, and functional paywalls;
- public profiles, social graphs, publication, or continuously synchronized
  cross-person lists;
- Pocket-style offline Reader, highlights, reading-position resume, and
  text-to-speech in release one;
- Ask DownTimed or Foundation Models in release one;
- Currency and Formula fields; and
- checkpoint/episode ratings.

## Pages required before a meaningful parity review

### P0 — correct existing screens

1. Todo completion result and explanatory copy.
2. Currency examples in list/item/Ingredient screens.
3. Unaired-episode preview and explicit override branch.
4. Main-app share/open-in wording versus deferred extension wording.
5. Structured Smart List method versus deferred natural language.

### P1 — complete release-one organization

6. Tags hub.
7. Tag detail/cross-list result.
8. Tag picker/editor for capture and item detail.
9. Bulk tag flow.
10. Pinned Library section and reorder.
11. Recently Added projection.
12. Full list editor.
13. Full group editor.
14. Archived Lists and Groups.
15. Mixed-list exemplar.
16. Data Card/presentation editor.
17. Grouped-list configuration and No Property state.
18. Complete bulk-selection actions, warnings, receipts, and undo.
19. Active-filter summary and clear-all.
20. Smart List method chooser, rule builder, preview, result, and repair.
21. Ingredient templates, definition editor, option manager, scope manager,
    retirement, and repair.
22. Custom-category creator/editor/retirement.
23. Item and list command menus with result/undo states.

### P1 — complete core workflows

24. Post-capture next-step chooser.
25. Search provenance plus loading/empty/offline/failure variants.
26. Category-specific manual/detail/edit exemplars.
27. Enjoying lane result/explanation pages.
28. Abandon, Reopen, Repeat, and completion summary.
29. Generic Checklist lifecycle.
30. Journal edit/remove/restore.
31. TV preferences, season actions, specials/unaired, skip, and undo.
32. People manager and Contacts permission/revocation.
33. Logbook filter picker, grouped history, unavailable subject, and restore.
34. Stats Summary, Habits, Fun Facts, drill-downs, and accessible tables.
35. Full Settings hierarchy.

### P1 — complete data and system handoffs

36. Source-specific import instruction/mapping/review/result/history/undo.
37. Export format/scope/result pages.
38. Backup history/Create Now/verification/failure pages after decisions.
39. Metadata refresh preview/result after provider decisions.
40. App Intent action/confirmation/ambiguity/failure matrix.
41. Spotlight deep-link/redaction test fixtures.
42. Sync/account-change/conflict/protected-data fixtures.
43. iPad live-resize, multiwindow, restoration, and stale-selection fixtures.

### P2 — only after explicit decisions

44. First-party rating editor/history.
45. Static image-share preview.
46. Per-list lock setup/unlock/recovery.
47. Rich task fields or an explicit Planner deferral.
48. Restaurant/Place map experience.
49. Additional specialized category templates.
50. Shared With You/Focus Filters.
51. Widget/control/Share Extension targets.
52. Automated backup schedule/retention.

## Runtime verification still required

Even after every page above exists, parity is not proven until tests exercise:

1. Todo placement ownership and sibling-list isolation.
2. Smart List recomputation after metadata, field, progress, and schema changes.
3. Ingredient value migrations and broken-rule repair.
4. Duplicate detection, manual/provider match, merge, cancel, and rollback.
5. Import count reconciliation, interruption, resume, undo, and duplicate rerun.
6. Export readability and lossless restore round trips.
7. iCloud convergence, account change, opt-out, offline queue, and conflicts.
8. provider no-result, rate limit, timeout, partial failure, and retry.
9. TV refresh, ambiguous ordering, specials, unaired override, and undo.
10. two-window state isolation, live resizing, rotation, and restoration.
11. system deep links, Intents, Spotlight, permission denial, and stale targets.
12. accessibility, localization/RTL, Dynamic Type, motion, contrast, and chart
    alternatives.

## Recommended correction order

1. Fix the five P0 contradictions.
2. Complete list/group/Pile/tag/pin/bulk organization.
3. Complete capture, Recently Added, search, Enjoying, and tracking lifecycle.
4. Complete TV, Logbook, Stats, Settings, import, export, and backup pages.
5. Add category-specific item, custom-field, and custom-category lifecycles.
6. Close Apple-system, iPad/multiwindow, offline, failure, accessibility, and
   recovery evidence.
7. Atomize the remaining Sofa parents and create a Listy denominator before
   any parity-complete claim.

SwiftUI implementation should remain paused until the corrected prototype is
reviewed in Present mode and explicitly approved. Approval of product direction
does not convert missing pages or runtime evidence into completion.
