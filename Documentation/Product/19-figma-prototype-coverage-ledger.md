# DownTimed Figma Prototype Coverage Ledger

<!-- markdownlint-disable MD013 MD060 -->

Status: downstream brainstorming/alignment record; never implementation or
release authority

Evidence date: 2026-07-15

Applies to: the release-one iPhone and iPad boundary—Library, Enjoying, and Logbook—with this ledger focused on the original DownTimed iPad composition

## Purpose and authority

This ledger maps normative release-one screens, flows, adaptive checkpoints,
states, and accessibility requirements to the current Figma workbench. It
records downstream visual alignment without treating a frame, screenshot,
reaction graph, approval, or node as implementation or release evidence.

The requirements remain owned by:

- [00 Scope and decisions](00-scope-and-decisions.md);
- [03 Information architecture](03-downtimed-information-architecture.md);
- [07 Accessibility and platform matrix](07-accessibility-and-platform-matrix.md);
- [09 DownTimed flow atlas](09-downtimed-flow-atlas.md); and
- [18 iPad experience blueprint](18-ipad-experience-blueprint.md).

This file cannot resolve an open `DEC-*` choice, reduce a required flow, or
replace simulator, physical-device, accessibility, persistence, and test
evidence. Product/domain decisions, Apple's HIG and installed SDK behavior, and
verified SwiftUI runtime/tests remain authoritative. Bounded rows retain exact
Figma-only evidence status and cannot authorize SwiftUI implementation.

## Status vocabulary

| Status | Meaning |
|---|---|
| **Planned** | The requirement is accepted, but no adequate current frame or connected interaction exists. |
| **In progress** | Current Figma work represents the requirement, but at least one applicable connection, alternate, inspection, decision gate, or Present-mode check remains. |
| **Verified** | The exact bounded Figma-only claim was inspected in the named current frame or graph and every check stated in that row passed. It proves no native implementation or release behavior. |

No release-one screen or flow becomes runtime-verified merely because a bounded
row is **Verified**. Explicit product decisions remain recorded in their owning
normative documents; incomplete Present-mode checks remain Figma evidence only
and cannot pause or approve conforming native implementation.

## Current Figma workbench and evidence boundary

Figma file: [DownTimed – Product Prototype](https://www.figma.com/design/Y5KzcyAvFffRRKexBgps2b)

Original iPad page: [02 — iPad Original Prototype](https://www.figma.com/design/Y5KzcyAvFffRRKexBgps2b?node-id=126-85)

| Evidence | Status | Bounded result |
|---|---|---|
| Page identity | **Verified** | Page `126:85` exists as `02 — iPad Original Prototype`. |
| Competitor boundary | **Verified** | `DEC-IPAD-DESIGN-001` is honored: no Sofa or Listy iPad screen was captured, inferred, or copied. Accepted product semantics may inform DownTimed, but its iPad layout, navigation, and size-class behavior are original. |
| Prototype reaction graph | **Verified** | The current screen graph contains 1,070 actions across 1,070 reaction-bearing nodes and 149 named screen roots in eleven sections. The 18 Section K roots contribute 75 actions, including two native Back actions. The reusable component workbench, chapter-stepper, and Apple-switch harnesses add 35 internal actions, producing 1,105 page actions total. All 142 unique navigation destinations resolve, with zero null, missing, cross-page, or invalid-type destinations. No release-one action enters a disconnected Later placeholder. This is structural graph evidence, not a Present-mode walkthrough. |
| Representative visual QA | **Verified** | Representative screens across Sections E through K were rendered and visually inspected, including list controls, bulk actions, tracking recovery, TV completion/resurfacing, exact destination selection and receipts, reciprocal switches, the 0-through-14 progress stepper, sync coordination, read-only presentation, compact task-preservation endpoints, and all five contradiction corrections. Source corrections were compared against their saved same-viewport baselines; specific clipping, title, hierarchy, action-scope, and compact-width issues were corrected and re-rendered. |
| iPhone/iPad language comparison | **In progress** | Approved iPhone reference `15:215` and iPad Library `L01` were inspected together for shared hierarchy, artwork, metadata, semantic surfaces, and restrained lime. The iPhone Pile fixture contains stale category/progress metadata; the iPad uses the canonical Harbor/Mosslight/Copper fixture. The approved iPhone reference must not be silently rewritten. |
| Present-mode walkthrough | **Planned** | Structural reactions are valid, but the complete click-through, keyboard order, focus return, system handoffs, and all visible secondary controls still require human Present-mode review. |

Figma node IDs are evidence locators, not stable product identifiers. Update a row when a frame is replaced rather than leaving it pointed at stale evidence.

## Prototype section map

| Section | Node | Status | Current role |
|---|---:|---|---|
| `A — Core Navigation` | `126:86` | **In progress** | Expanded Library, Enjoying, and Logbook destinations. |
| `B — Library Workflows` | `126:87` | **In progress** | Capture, duplicate review, destination, list, Smart List, Ingredient, selection, move, and receipt flows. |
| `C — Enjoying & Logbook` | `126:88` | **In progress** | Tracking, completion, Quick Log, TV, notes, Stats, and Logbook correction. |
| `D — Adaptive & States` | `126:89` | **In progress** | Width, appearance, accessibility, empty, offline, queued, protected-data, settings, and sync states. |
| `E — Release-One Details & Onboarding` | `167:5515` | **In progress** | Privacy, iCloud choice, categories, search, Collection, manual fallback, tracking modes, TV, notes, Stats, and list sending. |
| `F — Data, Sync & System` | `171:7079` | **In progress** | Manual item creation, category retirement, list/group creation, inbound list copy, Intents, import, restore, Trash guardrails, and sync. |
| `G — Adaptive, Accessibility & Remaining Flows` | `175:9011` | **In progress** | Practical-minimum Library, intermediate Logbook, Reduce Transparency/keyboard focus, Settings root, list creation, historical Quick Log receipt, and valid/invalid drag plus keyboard-equivalent placement flows. |
| `H — Library and Capture Completion` | `186:6962` | **In progress** | Pile, item editing, file-import review, list view controls, Ingredient creation, exact-scope bulk actions, group creation, capture-origin list types, completed-item visibility, built Smart List rules, exact capture destinations, and drag/move destination receipts. |
| `I — Tracking, TV and Logbook Completion` | `186:6963` | **In progress** | Journal entry editing, mode-change review, pause/recovery, TV watched-through review, caught-up resurfacing, activity receipts, event removal, attachments/people, filtering, and Stats calculation help. |
| `J — Data, Sync and Resize Completion` | `186:6964` | **In progress** | System-share boundary, import pause/cancel, restore outcomes, Trakt coordinator election/handoff/offline/disconnect, iCloud account-change/local-only states, read-only Library, and five compact task-preservation endpoints. |
| `K — Correct Existing Contradictions` | `233:186578` | **Verified** | `K00` contains the verified reusable DownTimed component workbench. Eighteen connected `K01`–`K05` screen roots correct the five source contradictions with 75 valid actions, exact results, cancel paths, receipts, and undo. This bounded status is not whole-prototype approval. |

## Current screen locator

### Core destinations and adaptive checkpoints

| Code | Node | Current evidence |
|---|---:|---|
| `L01` | `128:506` | Expanded Library with sources, artwork-rich content, Pile, lists, progress, and selected-item detail. |
| `E01` | `135:396` | Expanded Enjoying with active/resurfaced items and selected session detail. |
| `G01` | `137:6890` | Expanded date-grouped Logbook with occurrence detail. |
| `L02` | `140:3577` | Full-width portrait Library adaptation. |
| `L03` | `141:748` | Half-width Library adaptation. |
| `L04` | `141:4145` | Third-width compact Library adaptation. |
| `L05` | `175:9012` | Practical-minimum 402-by-700 Library adaptation. |
| `E02` | `149:4164` | Intermediate/half-width Enjoying. |
| `E03` | `149:4826` | Compact Enjoying. |
| `G02i` | `175:9072` | Intermediate 744-by-1024 Logbook. |
| `G02` | `150:1534` | Compact Logbook. |
| `A01` | `159:2853` | Dark-appearance Library checkpoint. |
| `A02` | `159:2876` | Increase Contrast checkpoint. |
| `A03` | `161:3072` | Largest Dynamic Type checkpoint. |
| `A04` | `175:9233` | Reduce Transparency and visible keyboard-focus checkpoint. |

### Onboarding, shell, settings, and operational states

| Code | Node | Current evidence |
|---|---:|---|
| `ONB01` | `167:5516` | Private, local-first ownership introduction. |
| `ONB02` | `167:5564` | Private iCloud sync disclosed as default-on with explicit opt-out. |
| `ONB03` | `167:5617` | Category choices and migration entry points. |
| `S01` | `167:5721` | Global local-first search. |
| Library empty | `161:9357` | Destination-specific Library empty state. |
| Enjoying empty | `161:9444` | Calm Enjoying empty state without task pressure. |
| Logbook empty | `161:9536` | Logbook empty state. |
| `S04` | `161:9628` | Offline/provider unavailable plus locally committed queued work. |
| `S05` | `161:10223` | Protected data unavailable without fabricating an empty library. |
| `OPS01` | `172:5905` | Read-only-during-migration state. |
| `OPS02` | `172:5956` | Loading, syncing, needs-attention, and recoverable failure state matrix. |
| `OPS03` | `192:45358` | Full read-only Library presentation during maintenance, with mutation controls visibly disabled. |
| `RZ00` | `192:45321` | Prototype-only resize verification harness linking the five task-preservation endpoints. |
| `RZ01` | `192:45422` | Compact search state with query and result context visibly preserved. |
| `RZ02` | `192:46184` | Compact safe-edit state with the unsaved manual-item draft visibly preserved. |
| `RZ03` | `192:46229` | Compact multi-selection state with exact selection scope visibly preserved. |
| `RZ04` | `192:46300` | Compact progress draft with the same interactive 0-through-14 stepper. |
| `RZ05` | `192:46331` | Compact Logbook date-correction draft with explicit Cancel and Save. |
| `SET01` | `162:3297` | Sync and integrations settings. |
| `SET02` | `162:10028` | Data management settings. |
| `SET03` | `175:9371` | Release-one Settings root without Player or Planner. |

### Library, capture, organization, and private context

| Code | Node | Current evidence |
|---|---:|---|
| `C01` | `147:848` | Search/capture entry. |
| `C02` | `148:982` | Neutral duplicate evidence and explicit review choices. |
| `C03` | `148:7630` | Pile selected as the capture destination. |
| `C03B`, `C03A`, `C03M` | `207:11026`, `207:11400`, `207:11723` | Books to Read, Audiobooks, and This Month selected as alternate capture destinations. |
| `C04` | `149:1240` | Exact receipt for capture to Pile. |
| `C04B`, `C04A`, `C04M` | `208:14461`, `208:14676`, `208:14891` | Exact receipts for capture to Books to Read, Audiobooks, and This Month. |
| `C05` | `167:6094` | URL, ISBN, or RSS recognition with manual fallback. |
| `C06` | `171:7080` | First-class manual item creation. |
| `C07` | `192:25270` | Main-app Files/Open In review with duplicate and issue counts; it is deliberately distinct from Share Extension staging. |
| `PILE01` | `187:17798` | Pile as a first-class unsorted inbox with review and list-placement paths. |
| `ITEM01` | `187:17864` | Personal metadata and list-placement editing without provider overwrite. |
| `L06` | `154:2127` | Todo list detail with completed-item semantics. |
| `L07` | `156:2247` | Inspectable deterministic Smart List rule editor entered through a bundled template. |
| `L08` | `157:2367` | Ingredient/custom-field editor using an approved Number example. |
| `L09` | `157:9285` | Multi-selection state. |
| `L10` | `157:9663` | Exact-scope move preview. |
| `L11` | `157:9897` | Move receipt. |
| `L12` | `167:5902` | Collection list detail. |
| `L13` | `175:9549` | Create List with explicit Todo, Collection, and Smart semantics. |
| `LIST01` | `192:25325` | Reusable filter, sort, layout, grouping, and completed-item visibility controls. |
| `ING01` | `192:25422` | New Ingredient creation with an approved Number example, category scope, and select values. |
| `BULK01`–`BULK03` | `192:25493`, `192:37086`, `192:37184` | Exact-scope assign, copy, and remove previews. |
| `GRP01` | `192:25590` | Group creation with note, order, appearance, and initial-list context. |
| `L13C`, `L13T`, `L13S` | `192:25627`, `192:41880`, `192:41918` | Capture-origin Collection, Todo, and Smart List selection states. |
| `L06E` | `192:25664` | Todo list with completed items deliberately revealed and still inspectable. |
| `L07B` | `192:43451` | Applied template, inspectable deterministic Smart List rule, and current preview results. |
| `CAT01` | `171:7262` | Category dependencies and safe retirement/migration. |
| `ORG01` | `171:7478` | Lists and groups organization. |
| `IN01` | `171:7662` | Receive an independent list copy with duplicate review. |
| `N01` | `169:5138` | Private note and contextual people roles. |
| `SH01` | `169:5804` | Outbound independent-copy preview; native share-sheet handoff is represented but not recreated. |
| `TR01` | `171:8377` | Trash and deletion guardrails without inventing unresolved retention or erase policy. |
| `DND01` | `183:23977` | Valid drag destination with explicit placement scope and move receipt. |
| `DND02` | `183:24048` | Destination-picker and keyboard equivalent with Comfort Rewatches selected. |
| `DND02P`, `DND02B` | `208:15649`, `208:15972` | Pile and Books to Read selected through the same destination-picker command. |
| `DND03` | `185:10004` | Invalid Smart List destination with no commit reaction and explicit recovery. |
| `DND04C`, `DND04P`, `DND04B` | `208:16295`, `208:16510`, `208:16725` | Exact single-placement receipts for Comfort Rewatches, Pile, and Books to Read. |

### Tracking, TV, Logbook, and Stats

| Code | Node | Current evidence |
|---|---:|---|
| `T01` | `152:1567` | Simple Counter progress editor with a reversible 0-through-14 chapter stepper and live percentage preview. |
| `T02` | `152:7941` | Partial-completion choice: Finish Here, Fill and Finish, or Keep Enjoying. |
| `T03` | `169:4240` | Five-mode tracking chooser. |
| `T04` | `169:4421` | Checklist tracking. |
| `T05` | `169:4607` | Journal tracking. |
| `T06` | `172:6493` | Empty Just Enjoying lifecycle and eligible cancellation. |
| `T05A` | `188:7162` | Journal entry editor with explicit Discard and save-to-receipt routes. |
| `T07` | `188:7306` | Tracking-mode change review without discarding compatible history. |
| `T08` | `188:7347` | Paused-session recovery with truthful local, queued, and enrichment states. |
| `Q01` | `152:8334` | Date picker for historical Quick Log. |
| `Q02` | `172:6661` | Quick Log Now local-save receipt with undo path. |
| `Q03` | `175:9726` | Historical Quick Log receipt. |
| `TV01` | `169:4782` | Show/season progress and next episode. |
| `TV02` | `169:4961` | Spoiler-safe episode detail with unaired protection by default and an explicit review boundary. |
| `TV03` | `188:7239` | Explicitly revealed spoiler state with a reversible hide action. |
| `TV04` | `188:7384` | TV-specific watched-through review with exact eligible, unaired, and specials scope. |
| `TV05` | `188:7423` | Caught Up → newly aired → returned to Continue sequence. |
| `RCPT01` | `188:7276` | Local activity-save receipt with Logbook and undo routes. |
| `G05` | `188:7200` | Exact event-removal review. |
| `G06` | `192:14458` | Reversible filtered Logbook events. |
| `N02` | `192:14562` | Event-context attachment and person confirmation. |
| `ST02` | `192:14600` | Transparent Stats calculation explanation. |
| `G03` | `169:5316` | Occurrence-scoped date correction. |
| `G04` | `172:6831` | Logbook event editor and correction lineage. |
| `ST01` | `169:5615` | Stats with calculation explanation and insufficient-data treatment. |

### Data, sync, integrations, and system entry

| Code | Node | Current evidence |
|---|---:|---|
| `DATA01` | `162:10283` | Staged import review. |
| `DATA02` | `162:10500` | Backup/export and restore entry. |
| `DATA03` | `171:8013` | Import source picker. |
| `DATA04` | `171:8193` | Restore review before mutation. |
| `DATA05` | `172:6308` | Import progress, pause/cancel boundary, review needs, and partial failure. |
| `DATA06` | `192:44212` | Safely paused import with resumable staged rows. |
| `DATA07` | `192:44257` | Cancel-import review stating that no library changes have been published. |
| `DATA08` | `192:44301` | Verified-restore terminal-state exemplar. |
| `DATA09` | `192:44355` | Automatic-rollback terminal-state exemplar after failed verification. |
| `SYNC01` | `162:10716` | Account-attention state. |
| `SYNC02` | `171:8554` | Local/iCloud/Trakt sync status separation. |
| `SYNC03` | `171:8738` | Trakt connection and initial merge review. |
| `SYNC04` | `172:6133` | Conflict journal with local/base/remote evidence. |
| `SYNC05`–`SYNC09` | `192:44409`, `192:44453`, `192:44497`, `192:45166`, `192:45210` | Trakt coordinator election, offline queue, reviewed handoff, standby, and disconnect review. |
| `SYNC10`, `SYNC11` | `192:45239`, `192:45280` | Neutral iCloud account-change review and explicit local-only confirmation without inventing cross-account transfer. |
| `SYS01` | `171:7843` | App Intent/entity confirmation before mutation. |
| `SYS02` | `192:44179` | Explicit presentation documenting the boundary where DownTimed hands an independent copy to the native system share interface. |

### Reusable interactive prototype components

| Component | Node | Current evidence |
|---|---:|---|
| Progress stepper | `209:81122` | Fifteen native-looking chapter-counter states from 0 through 14, with reciprocal decrement/increment transitions and truthful percentage previews. The 0 and 14 boundaries disable the inapplicable direction. |
| Apple switch | `210:180091` | Reciprocal On/Off states wrapping the official Apple switch anatomy; all 21 visible onboarding, Settings, category, and Ingredient switches use this state machine. |
| `K00` component workbench | `233:186579` | Original-detail workbench containing 16 visible reusable roots in wrapping auto-layout flow `247:12663`; structural and independent visual review found no root overlap, parent overflow, or detached instance. |
| DownTimed/iPhone Push Shell | `233:186583` | Visible compact push shell with linked Apple status/navigation anatomy and exactly Library, Enjoying, and Logbook. |
| DownTimed/iPhone Page Sheet | `233:186824` | Full-screen linked Apple page-sheet anatomy with reusable title/detail properties, explicit close, and lime primary action. |
| DownTimed/iPad Split Shell | `233:187488` | Linked Apple toolbar/tab anatomy plus visible 938-point Source, Content, and Detail slots. |
| DownTimed/Item Card | `233:206143` | Poster, square, landscape, compact, and data-oriented variants with one truthful Northbound identity, metadata, status, and progress. |
| DownTimed/Data Card | `233:206175` | Regular and compact artwork-rich data variants with configurable title, metadata, and metrics. |
| DownTimed/Form Row | `233:206893` | Linked Apple form-row instance with instance-swap/visibility properties and lime edit accent. |
| DownTimed/Filter Chip | `233:206925` | Selected/unselected variants with reusable label and 45-point height. |
| DownTimed/Active Filter Banner | `233:206926` | Result summary, detail, clear label, and clear-action visibility properties. |
| DownTimed/Status Row | `233:206932` | Reusable title/detail/state row with status visibility property. |
| DownTimed/Preview Sheet | `233:206964` | Linked Apple iPad sheet with exact scope, destination, effect, item-visibility properties, lime action, and title-matched Harbor/Mosslight/Copper artwork. |
| DownTimed/Receipt | `233:206984` | Auto-layout mutation receipt with real Copper artwork, exact outcome, 44-point primary/undo actions, and undo visibility. |
| DownTimed/State Panel | `233:207007` | Empty, Offline, Error, and Recovery variants with distinct truthful defaults and configurable action visibility. |
| DownTimed/Command Menu | `241:15827` | Item and List variants wrapping linked native Apple iPhone/iPad menus with DownTimed-specific commands and no non-lime app tint. |
| DownTimed/Metadata Diff Row | `233:260041` | Auto-layout provider comparison with provenance, protected-override accent, action visibility, and user-authority properties. |
| DownTimed/Stats Card | `233:260059` | Auto-layout metric card whose value, label, and explanation remain available as text. |
| DownTimed/Stats Table | `233:260067` | Auto-layout plain-text companion for chart data with three configurable label/value rows. |

### Section K contradiction-correction screens

| Flow | Screen roots | Verified evidence |
|---|---|---|
| `K01A`–`K01D` | `253:85`, `253:156`, `253:750`, `253:832` | Completion changes only the selected Todo placement. A separate command previews exact sibling placements before a cross-list mutation and ends in an exact reversible receipt. |
| `K02A`–`K02B` | `254:509`, `254:602` | The picker contains exactly Text, Number, Date, Link, Checkbox, Single Select, and Multi Select. Saving `Replay Value — Number` produces a reversible receipt. |
| `K03A`–`K03D` | `255:85`, `255:590`, `255:1637`, `255:2053` | An unaired episode is excluded by default, can be included only through explicit reviewed confirmation, records exact scope, supports cancel and undo, and reopens review when provider date evidence changes. |
| `K04A`–`K04D` | `257:273`, `257:338`, `257:366`, `257:633` | The Share Extension stages a temporary handoff only. The main app claims it, resolves identity and destination, commits canonical data, emits an exact receipt, and cleans up the stage; cancel paths do not commit. |
| `K05A`–`K05D` | `258:85`, `258:138`, `259:19264`, `258:2520` | Smart List creation begins with template or from-scratch choice, keeps rules and match count inspectable, saves an exact result, and provides change-method and undo paths without natural-language parsing. |

The complete node, screenshot, comparison, and limitation manifest is
[Figma Task 3 — Contradiction Corrections](../Research/Competitor-Audit-2026-07-15/current-parity-recheck/figma-task-3-corrections/README.md).

## Adaptive-frame coverage

| Checkpoint | Current target | Status | Remaining evidence |
|---|---|---|---|
| Library, full-width landscape | `L01` | **In progress** | Visual QA and iPhone comparison are complete; Present-mode route and physical window evidence remain. |
| Library, full-width portrait | `L02` | **In progress** | Frame inspected; interactive resize/task preservation remains. |
| Library, half width | `L03` | **In progress** | Frame inspected; route, selection, safe-draft, and focus preservation remain. |
| Library, third width | `L04` | **In progress** | Compact hierarchy inspected; interactive resize/task preservation remains. |
| Library, practical minimum | `L05` | **In progress** | 402-by-700 composition inspected; runtime safe-area and minimum-window behavior remain. |
| Root adaptive tabs and user-revealed sidebar | `L01`, `L04`, `L05` | **In progress** | Three destinations are structurally wired across expanded and compact screens; the sidebar reveal and focus-preserving transition remain a Present/runtime check. |
| Enjoying, expanded/intermediate/compact | `E01`, `E02`, `E03` | **In progress** | All three compositions exist; interactive resize and safe session preservation remain. |
| Logbook, expanded/intermediate/compact | `G01`, `G02i`, `G02` | **In progress** | All three compositions exist; interactive correction preservation remains. |
| Light/dark/Increase Contrast/largest Dynamic Type | current light screens, `A01`, `A02`, `A03` | **In progress** | Representative visual QA exists; measured contrast, assistive-tech order, and runtime text reflow remain. |
| Reduce Transparency and keyboard focus | `A04` | **In progress** | Representative visual treatment exists; Reduce Motion, keyboard traversal, focus restoration, pointer, VoiceOver, Voice Control, Switch Control, and RTL require runtime validation. |
| Search/edit/selection/progress/correction at 402-by-700 | `RZ01`–`RZ05` | **In progress** | Static compact endpoints preserve each task, action scope, and safe draft visibly. Interactive resizing, scrolling, focus, pointer, keyboard, and command non-replay remain runtime evidence. |

## Connected-flow coverage

A visible control is not a completed flow. **In progress** below means the required core frames exist and named reactions are structurally valid; Present-mode traversal and stated alternates still apply.

| Prototype flow | Current evidence | Status | Remaining prototype or decision work |
|---|---|---|---|
| First launch → privacy → private-iCloud choice → categories/migration → Library | `ONB01` → `ONB02` → `ONB03` → `L01` | **In progress** | Both iCloud choices and skip are wired; Present-mode walkthrough and unavailable-account runtime states remain. |
| Global search, URL/identifier, Files/Open In, Share Extension staging, or manual capture → review → destination → receipt | `S01`, `C01`–`C07`, `C03B`, `C03A`, `C03M`, `C04B`, `C04A`, `C04M`, `L13C`, `L13T`, `L13S`, `K04A`–`K04D` | **In progress** | Search, URL/ISBN/RSS fallback, main-app file review, staging-only extension handoff, main-app canonical commit, manual item, duplicate evidence, four explicit destination selections, and destination-specific receipts are represented; provider runtime, native file/extension lifecycle, entitlement architecture, and Present-mode traversal remain. |
| Library/list → item/list detail → organization, view controls, or placement | `L01`, `PILE01`, `ITEM01`, `L06`–`L13`, `LIST01`, `ING01`, `GRP01`, `ORG01`, `CAT01`, `K01A`–`K02B`, `K05A`–`K05D` | **In progress** | Todo/Collection/Smart, placement-local completion, explicit cross-list preview, Pile, completed visibility, groups, categories, the seven release-one Ingredient types, deterministic Smart List creation, view controls, and item editing are represented; full lifecycle variants and Present-mode traversal remain. |
| Multi-select → exact assign/move/copy/remove preview → result or receipt where applicable | `L09` → `BULK01`–`BULK03` or `L10` → resulting view or `L11` | **In progress** | All four action scopes and the reversible action switcher are represented. Move has the dedicated `L11` receipt; assign, copy, and remove return to resulting views. Partial failure, stale destination, and Present-mode traversal remain runtime/review evidence. |
| Drag item to a list plus picker/menu/keyboard equivalent | `DND01`, `DND02`, `DND02P`, `DND02B`, `DND03`, `DND04C`, `DND04P`, `DND04B`, `L11` | **In progress** | Valid drop, disabled invalid Smart List destination, three explicit picker destinations, destination-specific receipts, cancellation, and keyboard equivalent are connected. Actual pointer/drag gesture behavior, announcements, interwindow validation, and Present-mode traversal remain runtime or review evidence. |
| Start/change tracking → progress/checklist/journal/Just Enjoying → pause/recover/finish | `T01`–`T08`, `T05A`, `RCPT01`, `E01` | **In progress** | All five modes, the complete 0-through-14 Simple Counter interaction, journal entry, mode-change review, pause/recovery, partial completion, and local receipt are represented; persistence, accessibility increments, conversion, and retry semantics still require runtime proof. |
| Quick Log Now or Choose Date → saved receipt → Logbook | `Q02`, `Q01` → `Q03` → `G01` | **In progress** | Both time paths and receipts are wired; duplicate-prevention/retry behavior remains runtime evidence. |
| TV show/season → spoiler-safe episode → watched-through review → receipt/Logbook | `TV01`–`TV05`, `K03A`–`K03D`, `RCPT01`, `G01` | **In progress** | Unaired protection, explicit reviewed override, changed-provider-date recovery, spoiler reveal, watched-through scope, exact receipt and undo, caught-up state, and new-episode resurfacing are represented; runtime provider ordering, timezone, persistence, and idempotent undo remain. |
| Logbook → filter/event detail → correct/note/remove → return | `G01`, `G03`–`G06`, `N02`, `RCPT01` | **In progress** | Filtering, occurrence-scoped correction, lineage, context, and exact removal review are represented; the approved optional five-star rating path remains for Section N, and projection rebuild needs runtime proof. |
| Private note, attachment, and people context | `N01`, `N02` | **In progress** | Private roles, attachment context, and name-only companions exist; Contacts denial and file-picker behavior remain runtime checks. |
| Send/receive an independent list copy | `SH01`, `SYS02`, `IN01` | **In progress** | Export/import review and the native system boundary are represented without recreating iPadOS; native share/file pickers and inbound duplicate branches need runtime/Present review. |
| Settings/data/import/restore → return | `SET01`–`SET03`, `DATA01`–`DATA09`, `TR01` | **In progress** | Import pause/cancel and verified/rolled-back terminal receipts are represented; the native document picker, conflict-resolution policy, and focus return remain open or runtime evidence. |
| Sync/Trakt/conflict recovery | `SYNC01`–`SYNC11` | **In progress** | Local and iCloud states are separated from the Trakt elected-device coordinator, handoff, offline queue, and disconnect states. Account change and local-only continuation remain neutral; external OAuth is simulated, cross-account transfer is intentionally unoffered, and no private-iCloud device coordinator protocol is selected. |
| App Intent → resolved entity → confirmation → result | `SYS01` | **In progress** | Confirmation is represented; Siri/App Intent invocation and recovery are runtime checks. |
| Resize during search, safe edit, selection, tracking, and Logbook correction | `RZ00` → `RZ01`–`RZ05`, plus `L01`–`L05`, `E01`–`E03`, `G01`, `G02i`, `G02` | **In progress** | Task-preserving compact endpoints are connected in the prototype harness; live resize transitions, focus/scroll restoration, and command non-replay remain runtime evidence. |
| Empty, offline, queued, syncing, failed, migration read-only, protected data unavailable | empty frames, `S04`, `S05`, `OPS01`–`OPS03`, `SYNC01`, `SYNC02`, `SYNC06` | **In progress** | States are visibly distinct and the full read-only presentation visibly disables mutation controls; command rejection, transitions, retries, and persistence behavior remain runtime evidence. |

## Feature and workflow conclusions

- Release-one primary navigation remains exactly Library, Enjoying, and Logbook.
- Todo, Collection, and Smart List semantics remain distinct; Pile, groups, manual items, Ingredients, notes, people context, progress, and event history are not collapsed into one generic list model.
- Artwork and metadata create recognition and context. Lime `#C6FF24` remains the only non-neutral interface tint and indicates action, progress, selection, or status—not arbitrary decoration.
- Recommendations and resurfacing support continuity and context without presenting downtime as overdue work.
- User-entered values remain authoritative; provider data is visibly supplemental and replaceable.
- iCloud is disclosed as private and default-on, with an explicit opt-out before activation.
- Player, Planner, Trips, Reader, Intelligence, advanced Ingredients, component
  ratings, Mac, expanded recommendations, and expanded provider integrations
  are planned for the disconnected Later page. The approved Share Extension
  workflow is represented without claiming that a target, App Group,
  entitlement, identifier, or protection contract exists.

## Unresolved decisions—do not design through them

| Decision | Prototype guardrail |
|---|---|
| `DEC-STORE-001` | Do not portray a framework-specific recovery, migration, or diagnostic promise as selected. |
| `DEC-META-001` | Keep provider sections replaceable; do not present one metadata provider as final. |
| `DEC-IDENTITY-002` and `DT-LIB-003` gate | Show evidence and explicit review without inventing a confidence score, automatic merge, or generic keep-both result. |
| `DEC-DELETE-001`, `DEC-ERASE-RECOVERY-001`, `DEC-DEVICE-ERASE-QUARANTINE-001`, `DEC-ERASE-BARRIER-001` | Do not freeze Trash duration, permanent-delete copy, recovery promises, or cross-device erase behavior. |
| `DEC-BACKUP-001`, `DEC-RESTORE-ACCOUNT-001` | Apply the approved schedule and retention policy, but do not invent encryption, key recovery, or automatic cross-account restore. |
| `DEC-DEVICE-REGISTRY-001` | Trakt coordinator screens may demonstrate one reviewed uploader, but they cannot select a private-iCloud device registration, acknowledgement, retirement, or takeover protocol. |
| `DEC-LOCALIZATION-001` | Keep copy externalizable and layouts RTL-safe without advertising an unresolved launch-language set. |
| Share Extension implementation gate | The staging-only prototype outcome is approved. Do not add an Xcode target, App Group, entitlement, identifier, protection class, or command contract until the architecture decision records them. |

## Known prototype limits and deliberately open paths

- `DATA04` labels conflict resolution as **Conflict Flow Pending** and has no
  commit route. `DATA08` and `DATA09` are terminal-state exemplars, not an
  invented conflict policy.
- Permanent erase remains unavailable until the deletion, retention, and
  recovery decisions above are approved.
- `SYNC10` offers review and local-only continuation only. It does not seed,
  merge, restore, or move data between iCloud accounts.
- `SYS02` documents the handoff boundary but does not recreate the iPadOS share
  interface.
- `K04A` through `K04D` prove only the approved extension-to-main-app product
  contract. They do not establish a target, App Group, entitlement, protection
  class, persistence mechanism, or exactly-once runtime behavior.
- `RZ01` through `RZ05` prove static compact compositions only. Stage Manager,
  rotation, live resizing, focus, scrolling, keyboard, pointer, and interruption
  restoration still require SwiftUI runtime evidence.
- The reciprocal switch and progress state machines prove Figma interaction
  behavior only. Native SwiftUI `Toggle`/`Stepper` semantics, accessibility
  increment/decrement actions, persistence, haptics, and interruption recovery
  remain runtime evidence.
- A complete human Present-mode walkthrough remains required only before this
  ledger may claim complete Figma alignment. It does not gate native work.

## Downstream alignment and continuing evidence

The user approved product decisions on 2026-07-15 in their owning normative
documents and subsequently asked to build and validate the native app. Those
product decisions, not Figma, authorize SwiftUI implementation. The following
remain either downstream Figma-alignment work or required native evidence:

1. before claiming complete Figma alignment, walk every represented primary,
   alternate, cancel, failure, receipt, return, and focus path;
2. validate resize preservation and drag/drop alternatives, including gesture,
   focus, interwindow, stale-drop, and command non-replay behavior at runtime;
3. keep every reaction destination valid and prevent release-one routes from
   entering Later placeholders, competitor-derived iPad UI, or unapproved
   system targets;
4. keep visible choices neutral where a `DEC-*` gate is open, or propagate the
   resolved decision through every owner; and
5. resolve fixture discrepancies deliberately rather than silently changing an
   approved reference.

Figma approval authorizes nothing outside this downstream ledger. Runtime,
accessibility, persistence, sync, resizing, and release claims require verified
native evidence against product/domain and Apple platform authority.

## Maintenance rule

When Figma changes, update only the affected rows with current node IDs, the exact evidence checked, and the remaining gap. Never upgrade a row based on intent, hidden layers, an obsolete frame, a screenshot alone, or another platform's behavior.
