# Complete Figma Parity Expansion Implementation Plan

> **Noncanonical design subplan:** The approved visual direction is retained,
> but unchecked tasks in this file remain incomplete. Runtime implementation
> resumes from the canonical [agent handoff](../../docs/agent-handoff.md) and
> [active release-one plan](2026-07-15-approved-release-one-foundation.md).
> Figma structure or screenshots never substitute for SwiftUI runtime evidence.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the approved DownTimed direction into one complete, connected, Apple-native iPhone/iPad prototype that covers every adopted tracker workflow and keeps later modules on a disconnected roadmap page.

**Architecture:** Extend the existing Figma file `Y5KzcyAvFffRRKexBgps2b` and its `02 — iPad Original Prototype` page instead of creating another visual direction. Correct existing A–J screens in place, add bounded K–R sections that reuse the current shell, variables, and components, then create one disconnected `03 — Roadmap Placeholders` page. The Figma document API proves structure; Computer Use proves Present-mode traversal and visible interaction; neither substitutes for SwiftUI runtime evidence.

**Tech Stack:** Figma Plugin API through official Figma MCP, iOS/iPadOS 26 Figma kit, existing DownTimed local components and variables, SF Pro, semantic system colors, lime `#C6FF24`, Computer Use, Markdown traceability ledgers.

## Global Constraints

- Native iPhone and iPad product only; minimum iOS/iPadOS 26.0.
- Release-one root navigation contains exactly Library, Enjoying, and Logbook.
- Preserve the current approved visual direction; do not create alternate designs.
- Use SF Pro, system typography, semantic colors, native controls, and the existing variables and Apple-kit instances.
- Lime `#C6FF24` is the only non-neutral interface tint and carries action, selection, progress, or status meaning.
- Artwork and metadata remain visually rich; the product must not collapse into text-only minimalism.
- No per-list Face ID node, annotation, roadmap card, route, or recovery flow may exist.
- Player, Planner, Trips, Reader, Intelligence, advanced Ingredients, component
  ratings, Mac, expanded recommendations, and expanded provider integrations
  are reserved for disconnected `Later` roadmap cards.
- Public/social/live-synchronized sharing remains documented only and never appears as a planned Figma module.
- Todo completion mutates one `ListEntry`; sibling placements never change implicitly.
- Currency/Formula Ingredients, natural-language Smart Lists, and checkpoint/component ratings do not appear in release-one screens.
- Provider values remain replaceable and user overrides remain authoritative.
- Every mutation has cancel/no-op, exact scope, confirmation where needed, a terminal receipt, and undo/correction/recovery.
- Every major cluster includes applicable loading, empty, offline, permission-denied, stale, conflict, partial-failure, protected-data, interruption, retry, and restoration states.
- Work in increments of at most ten logical Figma mutations, return every created or changed node ID, and visually validate each bounded cluster before continuing.
- Figma writes use `skillNames: "figma-use,figma-generate-design"` on every `use_figma` call.
- The A–J baseline contains 131 screen roots. Recount after every section is added
  and always list screen roots separately from the component workbench,
  progress-stepper, and Apple-switch harnesses.
- A Library, Enjoying, TV, Logbook, or system cluster is incomplete until its representative Section R compact/expanded and accessibility fixtures are created and checked alongside it.

---

### Task 1: Baseline, backup evidence, and design-system inventory

**Files:**
- Read: `Documentation/Product/19-figma-prototype-coverage-ledger.md`
- Read: `Documentation/Product/20-sofa-listy-parity-gap-audit.md`
- Read: `Documentation/Product/21-approved-parity-expansion-and-roadmap-placeholders.md`
- Create: `Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-expansion-baseline.md`

**Interfaces:**
- Consumes: Figma file `Y5KzcyAvFffRRKexBgps2b`, prototype page node `126:85`, existing screen codes and node IDs from Product 19.
- Produces: a dated baseline containing top-level pages, A–J section IDs, reusable component IDs, variable names, font inventory, representative screenshots, reaction counts, and current contradiction nodes.

- [x] **Step 1: Capture current structural metadata**

Call Figma metadata for the top-level document, node `3:2`, page `126:85`, and the ten A–J section nodes. Record the returned IDs and names without changing Figma.

- [x] **Step 2: Capture representative design context**

Call Figma design context and screenshots for `L01` (`128:506`), `E01` (`135:396`), `G01` (`137:6890`), `L06` (`154:2127`), `L07` (`156:2247`), `C07` (`192:25270`), and `SET03` (`175:9371`). Use matching viewport screenshots for future comparisons.

- [x] **Step 3: Inventory components and variables**

Use Figma read APIs to record local components, component sets, local variables, remote variable aliases, SF Pro font styles, and existing Apple-kit instances. Confirm `Exploration/iPhone Shell`, `Exploration/Artwork Card`, `Exploration/List Summary`, progress stepper `209:81122`, and Apple switch `210:180091` still resolve.

- [x] **Step 4: Re-run design-system search**

Search the iOS/iPadOS 26 library for navigation, sidebar, toolbar, tabs, menu, form row, sheet, popover, action sheet, widget, control, text field, search field, and section-title components. Record component keys used by later tasks.

- [x] **Step 5: Write the baseline artifact**

Create `figma-expansion-baseline.md` with timestamp, Figma URL, source node IDs, screenshot links/paths, component keys, variable names, reaction count, known contradictions, and the statement that this is structural evidence rather than Present-mode or runtime proof.

- [x] **Step 6: Verify the baseline**

Run:

```bash
rg -n "L01|E01|G01|L06|L07|C07|SET03|SF Pro|Accent/Lime|structural evidence" Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-expansion-baseline.md
git diff --check -- Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-expansion-baseline.md
```

Expected: every named checkpoint appears and `git diff --check` prints nothing.

### Task 2: Promote the reusable DownTimed component kit

**Files:**
- Modify after node creation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: existing variables, Apple-kit components, current iPhone/iPad shells, `RCPT01`, error-state frames, and Data Card patterns.
- Produces: local components named `DownTimed/iPhone Push Shell`, `DownTimed/iPhone Page Sheet`, `DownTimed/iPad Split Shell`, `DownTimed/Item Card`, `DownTimed/Data Card`, `DownTimed/Form Row`, `DownTimed/Filter Chip`, `DownTimed/Active Filter Banner`, `DownTimed/Status Row`, `DownTimed/Preview Sheet`, `DownTimed/Receipt`, `DownTimed/State Panel`, `DownTimed/Command Menu`, `DownTimed/Metadata Diff Row`, `DownTimed/Stats Card`, and `DownTimed/Stats Table`.

- [x] **Step 1: Create a component workbench section**

Create `K00 — DownTimed Component Workbench` to the right of the existing J section with enough spacing to avoid overlap. Use auto layout and semantic variables.

- [x] **Step 2: Promote shell components**

Create the iPhone push/page-sheet shells and iPad source/content/detail shell by extracting existing anatomy without detaching Apple-kit instances.

- [x] **Step 3: Promote content components**

Create artwork-rich Item Card and configurable Data Card variants for poster, square, landscape, compact, and data-oriented presentations.

- [x] **Step 4: Promote form and state components**

Create the form row, filter chip/banner, status/provenance row, preview sheet, receipt, empty/offline/error/recovery panel, command menu, and metadata diff row.

- [x] **Step 5: Promote statistics components**

Create Stats Card and accessible Stats Table variants that preserve a text alternative and do not rely on color alone.

- [x] **Step 6: Validate the workbench**

Inspect a screenshot at original detail. Verify SF Pro, semantic variables, lime-only tint, radii, spacing, artwork fit, component naming, and no detached Apple-kit instance. Record every component node ID in Product 19.

### Task 3: Build Section K contradiction corrections

**Files:**
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`
- Modify after validation: `Documentation/Product/20-sofa-listy-parity-gap-audit.md`

**Interfaces:**
- Consumes: `L06`, `L06E`, `L11`, `L13`, `L07`, `L07B`, `L08`, `ING01`, `C07`, `T04`, `TV02`, `TV03`, `TV04`, `RCPT01`, and Task 2 components.
- Produces: corrected screens `K01`–`K05` and connected result/undo states.

- [x] **Step 1: Correct Todo placement ownership**

Update `L06`, `L11`, and `L13` copy so completion applies only to the selected `ListEntry`. Add `K01` sibling-isolation result showing another Todo placement unchanged, plus an explicit previewed cross-list command path.

- [x] **Step 2: Remove release-one Currency examples**

Replace Currency examples in `L08` and `ING01` with approved Number or Text
examples. Verify Currency is absent from release-one screens and reserve it for
the disconnected roadmap page created in Task 11.

- [x] **Step 3: Correct unaired handling**

Correct the hard-prohibition language in `T04`, `TV02`, and `TV03`; extend `TV02`/`TV04` into protected default, reviewed include-unaired confirmation, cancel, committed receipt, and undo. Keep silent unaired mutation impossible.

- [x] **Step 4: Separate Open In from Share Extension**

Rename `C07` as Files/Open In review and add a separate Share Extension staging entry that cannot write canonical data directly.

- [x] **Step 5: Remove natural-language Smart List creation**

Update `L07`/`L07B` to enter through templates or structured construction. Preserve visible inspectable rules and remove all release-one “Describe it” copy.

- [x] **Step 6: Validate Section K**

Run a Figma query that returns all text matching `every Todo`, `Currency`, `Describe it`, `Face ID`, and `unaired`. Expected: no prohibited release-one copy; only explicit protected-override unaired language remains. Capture and compare screenshots for all five corrections.

Validation evidence: 18 Section K screen roots, 75 actions, two native Back
actions, zero unresolved destinations, zero clipped visible text, zero root
overlap, zero prohibited release-one copy, and zero undersized primary mutation
targets. The read-only independent review and visual evidence manifest are in
`Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-task-3-corrections/README.md`.

### Task 4: Build Section L core Library organization

**Files:**
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: `L01`–`L13`, `LIST01`, `PILE01`, `ITEM01`, `ORG01`, `GRP01`, `CAT01`, `BULK01`–`BULK03`, `DND01`–`DND04B`, and Task 2 components.
- Produces: `TAG01`–`TAG06`, `PIN01`–`PIN04`, `RECENT01`–`RECENT03`, `ARCH01`–`ARCH04`, `LIST02`–`LIST12`, `GROUP02`–`GROUP07`, `PILE02`–`PILE06`, and connected receipts.

- [ ] **Step 1: Add Tags and Pinned**

Create Tags hub/detail/picker/quick-tag/search/bulk-tag and Pinned lists/items/manual-order/unpin-receipt screens. Keep pinning distinct from Todo priority.

- [ ] **Step 2: Add Recently Added and category scope**

Create the derived Recently Added projection with provenance, category selector, disabled-category behavior, and preference to include or hide Recently Added without deleting data.

- [ ] **Step 3: Complete list lifecycle**

Connect title, description, icon, cover, kind, placement, rename, reorder, move, duplicate, pin, archive, trash, restore, and receipts. Keep Todo, Collection, and Smart semantics distinct.

- [ ] **Step 4: Complete group lifecycle**

Connect note, icon, order, collapse, move, archive, restore, and dependency-aware receipts.

- [ ] **Step 5: Separate Archive and Trash**

Create independent Archived Lists and Groups browsers, restore destinations, empty states, and explanatory copy preserving memberships/history.

- [ ] **Step 6: Complete presentation and grouping**

Create large, medium, compact, and data layouts; adaptive columns; visible metadata rows; typed inline editing; artwork shape/fit; title/cover visibility; grouping; collapsible sections; multi-value groups; No Property; and grouping combined with filters, sort, and manual order.

- [ ] **Step 7: Complete Pile and command menus**

Add Pile reorder, Data Card configuration, pin/unpin, non-gesture reordering, receipt, undo, and exact item/list commands for copy, move, repeat, Log Again, deep link, remove placement, archive, and trash.

- [ ] **Step 8: Validate core Library organization**

Walk Tags, Pinning, Recently Added, list/group editing, Archive, mixed lists, presentation, grouping, Pile, and command menus in Present mode. Verify all returns preserve selected list/item and no route becomes a fourth tab.

### Task 5: Build Section L rules, fields, categories, bulk work, and templates

**Files:**
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: `L07`, `L07B`, `L08`, `ING01`, `CAT01`, `L09`–`L11`, `BULK01`–`BULK03`, `IN01`, and Task 2 components.
- Produces: `SMART01`–`SMART12`, `ING02`–`ING14`, `CAT02`–`CAT10`, `BULK04`–`BULK10`, `FILTER01`–`FILTER05`, `TPL01`–`TPL08`, `TODO01`–`TODO07`.

- [ ] **Step 1: Complete filters and sorting**

Create active-filter summary, multiselect status, result count, clear-all, explained empty result, and explicit last-interaction/platform/genre/tracking/completion/category/Ingredient/person/list/manual-order vocabulary.

- [ ] **Step 2: Complete Smart Lists**

Create method chooser, bundled templates, structured builder, active/inactive rules, live preview, save, recomputation, empty result, invalid-rule repair, schema-change repair, and interrupted-draft recovery. Include Date Edited, Pinned Items, Has Sticky Note, Sticky Note Content, Title, and Lists rules.

- [ ] **Step 3: Complete Ingredients**

Create templates, global order, approved seven value types, field/category/session/checkpoint scope, conditional availability, number formats, link title plus URL, select-option identity/reorder/migration, disable/retire/delete, receipts, and dependent Smart-rule repair.

- [ ] **Step 4: Complete custom categories**

Create/edit name, symbol, artwork shape, default tracking/checkpoint type, assigned fields, Smart/grouping availability, Enjoying visibility, dependency review, and retirement.

- [ ] **Step 5: Add specialized templates and inspiration**

Create Wine, Beer, Manga, Anime, Social, and Places as bundled custom-category templates. Add private inspiration/example lists and import-as-independent-copy flow with no account or public directory.

- [ ] **Step 6: Complete bulk actions**

Add Select/Deselect All, complete, tag, pin, unpin, assign, move, copy, remove, section-boundary warnings, stale destinations, partial failure, receipt, and undo.

- [ ] **Step 7: Add rich Todo placement fields**

Create collapsed priority, deadline, subtasks, and reminder fields on one Todo `ListEntry`, plus edit, notification permission, completion, correction, and sibling-placement-isolation states. Do not create Planner semantics or a global urgency dashboard.

- [ ] **Step 8: Validate Section L completeness**

Query all screen codes, primary reactions, and receipts. Present-mode walk one template Smart List, one Ingredient migration, one category retirement, one partial bulk failure, one inspiration import, and one rich Todo edit.

### Task 6: Build Section M capture, search, items, relationships, and Places

**Files:**
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: `S01`, `C01`–`C07`, `C03*`, `C04*`, `ITEM01`, `N01`, `SYS01`, `SYS02`, and Task 2 components.
- Produces: `CAP01`–`CAP12`, `SEARCH01`–`SEARCH14`, `MAN01`–`MAN12`, `META01`–`META09`, `REL01`–`REL10`, `PLACE01`–`PLACE12`, and `SHARE01`–`SHARE12`.

- [ ] **Step 1: Complete post-capture and onboarding**

Create Organize, Start Tracking, Quick Log, and backdated Logbook next steps while preserving the original destination. Add optional artwork-backed category onboarding with edit, skip, confirmation, completion, and recovery.

- [ ] **Step 2: Complete local/provider search**

Group local items, lists/groups, tags, notes, Logbook context, and provider discovery with visible match reasons. Add no-local-result, no-provider-result, provider loading/failure, local-index rebuild, retryable/permanent provider failure, continue-local, and manual-capture exits. Do not add Trending.

- [ ] **Step 3: Complete Share Extension staging**

Create URL/text/image/file previews and lifecycle states `prepared`, `claimed`, `committed`, `cancelled`, `failed`, and `expired`, plus note, destination suggestion, create-list, duplicate handoff, protected data, account/store mismatch, retry, cleanup, and receipt. Canonical commit occurs only in the main app.

- [ ] **Step 4: Complete category-specific items**

Create meaningful manual/detail/edit exemplars for movie, TV, book/audiobook, game/platform, podcast/episode, album/track, app, board game, web link/article/video, and custom categories. Include description, canonical source, category metadata, fields, artwork, provenance, provider-match preview, and duplicates.

- [ ] **Step 5: Complete instances and Provider Refetch**

Create edition/platform/campaign/playthrough instance review and metadata before/after comparison with protected user overrides, accepted changes, no-change, offline, partial-provider failure, receipt, and undo.

- [ ] **Step 6: Add Date Added and searchable-note corrections**

Show original immutable capture timestamp, corrected display date, lineage, note match snippet/provenance, edit/delete/correction, conflict, and protected-data states.

- [ ] **Step 7: Add relationship workflows**

Create view/add/revise/remove/reorder for structural, franchise, sequel/prequel, spin-off, remake, adaptation, and shared-universe relations. Add provider/manual provenance, duplicate/cycle validation, missing target, provider disagreement, receipt, and undo without merging item ownership.

- [ ] **Step 8: Add Places**

Create private list/map switcher, place search, manual place, detail/edit, replaceable provider identity, location permission/denial/revocation, offline map failure, no result, privacy copy, receipt, and return. Do not route to Planner or Trips.

- [ ] **Step 9: Validate Section M**

Present-mode walk URL capture, file capture, Share Extension, one manual item per major artwork shape, provider refresh, Date Added correction, note search, relationship edit, and Place permission denial/recovery.

### Task 7: Build Section N Enjoying, tracking, and ratings

**Files:**
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: `E01`–`E03`, `T01`–`T08`, `T05A`, `Q01`–`Q03`, `RCPT01`, progress stepper, and Task 2 components.
- Produces: `ENJ01`–`ENJ12`, `TRACK01`–`TRACK20`, `RATE01`–`RATE10`.

- [ ] **Step 1: Complete resurfacing lanes**

Create real Finish Tonight, On a Roll, and Dusty results with eligibility explanation, remaining-time/unit order, dismiss, snooze, empty, and return states.

- [ ] **Step 2: Complete tracking lifecycle**

Create Abandon, Reopen, Repeat/new session, accidental-finish recovery, and completion summary with start, finish, elapsed time, progress snapshot, and relevant statistics.

- [ ] **Step 3: Complete Just Enjoying and Quick Log**

Create Just Enjoying start/safe cancel/finish/repeat without fabricated quantitative progress. Create Quick Log now/historical date, collapsed repeats, expand, Log Again, correction, idempotent retry, and undo.

- [ ] **Step 4: Complete Counter and Checklist**

Create typed units, unknown target, corrections, valid time remaining, partial completion, no forced 100 percent, checkpoint creation/bulk generation, rename/reorder, ordered/unordered behavior, skip/exclusion, mark-through/range, undo, and derived completion.

- [ ] **Step 5: Complete Journal and mode changes**

Create journal edit/remove/restore, attachments, interrupted draft, correction conflict, mode compatibility preview, preserved history, incompatible-target explanation, cancel, receipt, and reversal.

- [ ] **Step 6: Add first-party ratings**

Create optional five-star/half-star set, revise, clear, backdate, provider comparison, history, completion rating, correction, and skip states for LibraryItem, TrackingSession, and LogEvent only.

- [ ] **Step 7: Validate Section N**

Walk one complete lane, each tracking mode, repeat/reopen, historical Quick Log, unknown-target Counter, checklist range undo, journal recovery, mode reversal, and rating correction. Verify no rating appears on a checkpoint or episode.

### Task 8: Build Section O TV, people, notes, attachments, and notifications

**Files:**
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: `TV01`–`TV05`, `N01`, `N02`, `RCPT01`, Apple switch, and Task 2 components.
- Produces: `TV06`–`TV20`, `PEOPLE01`–`PEOPLE12`, `NOTE01`–`NOTE10`, `NOTIF01`–`NOTIF10`.

- [ ] **Step 1: Complete TV preferences**

Create global/per-show track-by episode or season, progress display, spoiler policy, caught-up filter, collapsible seasons, and reminder settings.

- [ ] **Step 2: Complete TV operations**

Create season completion, specials review, explicit unaired override, skip, watched-through/range, undo, backdating, ambiguous ordering, provider reorder, and resurfacing after new content.

- [ ] **Step 3: Complete notification lifecycle**

Request permission only when enabling a reminder. Add denial, Settings recovery, batching, delivery, deep link, stale notification, disabled state, and correction.

- [ ] **Step 4: Complete People and Contacts**

Create People hub, create/edit/archive, merge/duplicate review, roles, search, privacy, Contacts permission/denial/revocation, and device-local linkage explanation.

- [ ] **Step 5: Complete notes and attachments**

Create add/remove/failure/correction/restore, protected-data unavailable, interrupted draft, concurrent correction, file picker handoff, and exact owner/context states.

- [ ] **Step 6: Validate Section O**

Walk global/per-show settings, season/specials/unaired actions, notification denial/recovery/stale deep link, person merge, Contacts revocation, and attachment failure/restore.

### Task 9: Build Section P Logbook and Statistics

**Files:**
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: `G01`, `G02i`, `G02`, `G03`–`G06`, `ST01`, `ST02`, `RCPT01`, and Task 2 components.
- Produces: `LOG01`–`LOG14`, `ST03`–`ST18`.

- [ ] **Step 1: Complete Logbook filters**

Create year, month, custom date range, category, event type/state, people, list/source, active summary, counts, clear-all, and empty result.

- [ ] **Step 2: Complete grouping and recovery**

Create collapsed repeated Quick Logs, podcast/show episodes, shows, TV seasons, expand, Log Again, corrected-event lineage, unavailable/trashed subject, actual Restore Event result, conflict, export range, and metadata-edit preservation.

- [ ] **Step 3: Complete Summary and accessible drill-downs**

Create ranges, category drill-down, inclusion rules, accessible data tables, no-data, and error states.

- [ ] **Step 4: Complete Habits and Fun Facts**

Create day/time, weekday/weekend, episode gaps, release-day, binge/abandonment, companion, solo/accompanied, streaks, timelines, milestones, year-over-year, rankings, genre/decade/creator analysis, explanations, and data-quality exclusions.

- [ ] **Step 5: Validate Section P**

Walk combined filters, grouped history, Log Again, Restore Event, correction conflict, range export, Stats drill-down, accessible table, empty/error, and one explanation per derived insight.

### Task 10: Build Section Q Data, Settings, and Apple-system surfaces

**Files:**
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: `SET01`–`SET03`, `DATA01`–`DATA09`, `SYNC01`–`SYNC11`, `SYS01`, `SYS02`, `OPS01`–`OPS03`, `SH01`, `IN01`, and Task 2 components.
- Produces: `IMPORT01`–`IMPORT24`, `EXPORT01`–`EXPORT12`, `BACKUP01`–`BACKUP14`, `SET04`–`SET18`, `INTENT01`–`INTENT16`, `SPOT01`–`SPOT10`, `WIDGET01`–`WIDGET12`, `SWT01`–`SWT07`, `FOCUS01`–`FOCUS08`, `ICLOUD01`–`ICLOUD12`.

- [ ] **Step 1: Complete source-aware imports**

Create the approved source catalog and instructions, validation, sample/mapping, alternate match, row include/exclude, duplicates, loss disclosure, pause/resume/cancel, reconciliation, rollback, Undo Import, history, and duplicate rerun for each source family.

- [ ] **Step 2: Complete exports and static sharing**

Separate JSON, CSV, Markdown, static image, independent list package, diagnostic archive, and lossless backup. Add scope, omission/loss disclosure, preview, redaction, rendering failure, system handoff, result, and recovery.

- [ ] **Step 3: Complete backups**

Create `DownTimed Backups` iCloud Drive destination, Create Now, changed-data daily best-effort behavior, opportunistic background disclosure, 7 daily/4 weekly/12 monthly retention, last-verified preservation, insufficient storage, verification, corruption, wrong-key placeholder state without invented mechanism, merge/replace conflict, and recovery.

- [ ] **Step 4: Complete Settings**

Create Appearance, Library, Pile, Categories, Enjoying, Tracking, TV, Logbook, Search, Notifications, Sync, Data, Privacy, System, Diagnostics, and About/Support families without Player/Planner rows.

- [ ] **Step 5: Complete App Intents and Shortcuts**

Create typed item/list/tracking/Logbook/TV/checkpoint/search/Ingredient action matrix plus confirmation, ambiguity, locked, stale, denied, unavailable, idempotent retry, and recovery. Broad, destructive, identity-changing, season/range, correction, and removal actions require confirmation.

- [ ] **Step 6: Complete Spotlight**

Create inclusion/redaction, opt-out, result, deep link, deleted/stale repair, protected data, and unavailable states while labeling indexing itself as runtime evidence.

- [ ] **Step 7: Complete widgets and controls**

Create Continue, Next Episode, Pinned List, Pile, Quick Log, Add to Pile, and Mark Next Episode Watched configurations, privacy previews, locked-state redaction, mutation confirmation, stale target, unavailable data, and repair.

- [ ] **Step 8: Complete Shared With You and Focus Filters**

Create private capture review with no synchronization, acknowledgement, update propagation, read receipt, or sender control. Create Focus setup, active banner, Library/Enjoying filtered projections, empty, reset, and recovery without canonical mutation.

- [ ] **Step 9: Complete iCloud states**

Create default-on disclosure, opt-out, two-device convergence fixture, account change, offline queue, conflict, stale data, protected-data unavailable, non-authoritative-cloud explanation, retry, and local-success receipt.

- [ ] **Step 10: Validate Section Q**

Walk one path for every source family, every export class, backup failure/recovery, each Settings family, representative safe and broad App Intents, Spotlight redaction, all widget/control configurations, Shared With You, Focus reset, and iCloud account/offline/protected-data recovery.

### Task 11: Build Section R and the disconnected roadmap page

**Files:**
- Modify after validation: `Documentation/Product/18-ipad-experience-blueprint.md`
- Modify after validation: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: `L01`–`L05`, `E01`–`E03`, `G01`, `G02i`, `G02`, `A01`–`A04`, `RZ00`–`RZ05`, K–Q sections, and Task 2 components.
- Produces: `R01`–`R24` adaptive/accessibility fixtures and page `03 — Roadmap Placeholders`.

- [ ] **Step 1: Add representative adaptive states**

Create compact/large iPhone and iPad source/content/detail examples in portrait, landscape, split widths, and Stage Manager-sized windows for every major K–Q cluster where hierarchy changes.

- [ ] **Step 2: Add resize and multiwindow preservation**

Show preserved selection, draft, filter, scroll anchor, focus target, and pending receipt while resizing/rotating, plus two-window ownership, restoration, stale selection, and command non-replay fixtures.

- [ ] **Step 3: Add accessibility fixtures**

Create largest Dynamic Type, VoiceOver reading order/actions/announcements, Full Keyboard Access, pointer, Voice Control/Switch Control, RTL, Increase Contrast, Reduce Motion/Transparency, Differentiate Without Color, chart/map text alternatives, and focus restoration after sheet/error/cancel/receipt/return.

- [ ] **Step 4: Create the roadmap page**

Create top-level page `03 — Roadmap Placeholders` with visibly disconnected `Later` cards for Player, Planner, Trips, Reader, Intelligence, Advanced Ingredients, Component Ratings, Mac, Expanded Recommendations, and Expanded Provider Integrations. Add dependencies and activation gates from Product 21. Do not include Face ID, public/social concepts, or interactive release-one routes.

- [ ] **Step 5: Validate Section R and roadmap isolation**

Query every reaction destination. Expected: no K–R or A–J route targets the roadmap page; the roadmap page has no release-one shell; all cards say `Later`; prohibited concepts are absent.

### Task 12: Structural reaction and visual-quality audit

**Files:**
- Create: `Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-expansion-validation.md`
- Create: `Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-screen-reaction-manifest.json`
- Modify: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: completed K–R sections and roadmap page.
- Produces: machine-readable screen/reaction manifest, reaction graph, orphan report, prohibited-copy scan, font/color/component audit, and representative screenshot comparisons.

- [ ] **Step 1: Enumerate screen roots and reactions**

Use Figma queries to list every named screen root, visible primary control, interaction, destination, and interactive component state. Write `figma-screen-reaction-manifest.json` with separate `screenRoots`, `reusableHarnesses`, `primaryControls`, `reactions`, `unresolvedDestinations`, and `roadmapDestinations` arrays. Record totals and keep the progress/switch harnesses outside the screen-root denominator.

- [ ] **Step 2: Fail on structural defects**

Treat orphan primary screens, unresolved reaction destinations, routes into roadmap, duplicate screen codes, detached Apple-kit instances, hidden-only coverage, or visible primary controls without reactions as failures.

- [ ] **Step 3: Scan prohibited copy and styling**

Search for Face ID, public/social/live sharing, Player/Planner release-one copy, Currency/Formula release-one fields, natural-language Smart Lists, component ratings, non-SF fonts, and non-neutral/non-lime tints. Expected: zero release-one violations.

- [ ] **Step 4: Compare representative screenshots**

For each K–R section, place the existing approved DownTimed reference and new screenshot together at matching viewports. Check typography, weight, spacing, padding, clipping, artwork crop, borders, radii, system controls, semantic tint, and visual hierarchy; fix and repeat until no visible mismatch remains.

- [ ] **Step 5: Write validation evidence**

Record screen/reaction totals, zero-defect queries, screenshot pairs, corrected issues, node IDs, and explicit runtime-only limitations in `figma-expansion-validation.md` and Product 19.

- [ ] **Step 6: Verify validation documents**

Run:

```bash
rg -n "screen roots|reactions|orphan|unresolved|SF Pro|lime|runtime-only|roadmap" Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-expansion-validation.md Documentation/Product/19-figma-prototype-coverage-ledger.md
python3 -m json.tool Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-screen-reaction-manifest.json >/dev/null
git diff --check -- Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-expansion-validation.md Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-screen-reaction-manifest.json Documentation/Product/19-figma-prototype-coverage-ledger.md
```

Expected: all evidence labels are present, the JSON manifest parses, screen roots and harnesses are separate, and `git diff --check` prints nothing.

### Task 13: Computer Use Present-mode and comparator verification

**Files:**
- Create: `Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/present-mode-walkthrough.md`
- Modify: `Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/README.md`
- Modify: `Documentation/Product/16-comparator-parity-ledger.md`
- Modify: `Documentation/Product/19-figma-prototype-coverage-ledger.md`

**Interfaces:**
- Consumes: structurally clean prototype, Figma Desktop, Computer Use, installed Sofa and Listy apps, iPhone Mirroring.
- Produces: dated Present-mode walkthrough evidence and updated comparator limitations without claiming unsupported iPad parity.

- [ ] **Step 1: Walk release-one Figma flows with Computer Use**

In Figma Present mode, traverse onboarding, Library organization, capture/search/share, Enjoying/tracking/rating, TV/notifications, Logbook/Stats, import/export/backup, system entry, resize fixtures, and every cancel/failure/receipt/return path. Capture viewport, start node, actions, terminal node, and observed focus/selection behavior.

- [ ] **Step 2: Re-verify Sofa evidence deltas on iPhone and Mac**

Use iPhone Mirroring for missing, contradictory, or version-sensitive Sofa iOS workflows and the installed Mac app only for Mac-specific evidence deltas. Preserve already sufficient dated evidence rather than repeating it. Record app version, platform, date, subscription/account state, workflow ID, atomic outcome, screenshots, and limitations. Do not infer iPad behavior.

- [ ] **Step 3: Re-verify Listy evidence deltas on iPhone and Mac**

Use the same evidence schema for missing, contradictory, or version-sensitive Listy workflows, including list creation/editing, templates, capture, imports, sharing, tasks, places, widgets/system entry where observable, and failures/recovery. Do not repeat sufficient current captures merely to increase count.

- [ ] **Step 4: Reconcile comparator ledgers**

Add only live-observed or current first-party documented outcomes. Keep remaining Sofa parent workflows and the absent Listy atomic denominator explicitly incomplete; do not claim full parity.

- [ ] **Step 5: Write the Present-mode artifact**

Record every traversed Figma path, defects and fixes, comparator evidence, version/platform/account labels, and runtime-only limitations in `present-mode-walkthrough.md`.

- [ ] **Step 6: Verify evidence integrity**

Run:

```bash
rg -n "app version|platform|subscription|workflow ID|atomic outcome|iPhone Mirroring|Do not infer iPad|Present mode|runtime-only" Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/present-mode-walkthrough.md Documentation/Product/16-comparator-parity-ledger.md
git diff --check -- Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck/present-mode-walkthrough.md Documentation/Product/16-comparator-parity-ledger.md
```

Expected: evidence labels are present and `git diff --check` prints nothing.

### Task 14: Reconcile normative decisions and hand off for prototype approval

**Files:**
- Modify: `Documentation/Product/00-scope-and-decisions.md`
- Modify: `Documentation/Product/03-downtimed-information-architecture.md`
- Modify: `Documentation/Product/07-accessibility-and-platform-matrix.md`
- Modify: `Documentation/Product/09-downtimed-flow-atlas.md`
- Modify: `Documentation/Product/19-figma-prototype-coverage-ledger.md`
- Modify: `Documentation/Product/20-sofa-listy-parity-gap-audit.md`
- Modify: `Documentation/Product/21-approved-parity-expansion-and-roadmap-placeholders.md`
- Modify: `Documentation/Product/README.md`

**Interfaces:**
- Consumes: all Figma node IDs, structural audit, Present-mode evidence, and approved policy package.
- Produces: one internally consistent product suite and a prototype link ready for the user's explicit pre-SwiftUI approval.

- [ ] **Step 1: Resolve adopted decision statuses**

Record the approved five-star/half-star model, backup destination/cadence/retention, compatible system-extension outcomes, rich Todo placement fields, Places, templates, static sharing, Shared With You, Focus Filters, imports, Date Added correction, and Provider Refetch. Keep store/provider/encryption/App Group/localization values open where Product 21 says evidence is still required.

- [ ] **Step 2: Update normative requirements and flows**

Add or revise exact DT/FLOW/AX rows for all K–R outcomes without adding a fourth root destination or later-module route.

- [ ] **Step 3: Update prototype and parity ledgers**

Replace stale decision-gated statements, add new node IDs/reactions/evidence, keep runtime-only limits explicit, and mark Face ID rejected/documented-only.

- [ ] **Step 4: Update the Product index**

Add Product 21 and current validation artifacts to the index with their exact authority.

- [ ] **Step 5: Run documentation consistency checks**

Run:

```bash
rg -n "DEC-RATING-001|DEC-BACKUP-SCHEDULE-001|DEC-SYSTEM-EXTENSIONS-001|Face ID|Roadmap Placeholders|Library, Enjoying, and Logbook" Documentation/Product
rg -n "TBD|TODO|FIXME|Describe it|hides it from every Todo" Documentation/Product Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck
git diff --check -- Documentation/Product Documentation/Research/Competitor-Audit-2026-07-15/current-parity-recheck
```

Expected: adopted decisions are consistent, prohibited release-one copy is absent, no placeholder markers remain, and `git diff --check` prints nothing.

- [ ] **Step 6: Request prototype approval**

Return the Figma link first, state what was built and verified, provide the coverage/validation documents, list runtime-only limits, and request the user's explicit approval before SwiftUI implementation begins.
