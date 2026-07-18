# DownTimed iPad Experience Blueprint

<!-- markdownlint-disable MD013 MD060 -->

Status: normative product and platform-design contract; Figma is downstream
alignment evidence, while verified native runtime/tests own implementation and
release claims

Applies to: iPadOS 26.0 and later, built with Xcode 27 and Swift 6

Decision owner: `DEC-IPAD-DESIGN-001`

## Purpose and evidence boundary

DownTimed's iPad experience is an original Apple-native composition of the
approved product. It is not a reconstruction of Sofa, Listy, or their Catalyst
builds. No comparator iPad screen was captured, and none is required.

Comparator research may still inform product semantics already accepted into
the specification—for example Pile, Todo versus Collection, rich artwork,
optional tracking depth, and event history. It cannot define iPad layout,
navigation, sizing, wording, interaction, accessibility, or acceptance.

Design and implementation authority is:

1. the locked DownTimed requirements and domain commands;
2. Apple's current iPadOS Human Interface Guidelines and installed SwiftUI SDK
   behavior; and
3. DownTimed's own simulator, physical-device, accessibility, and resizing
   evidence.

Figma is a downstream brainstorming and alignment workbench. It can visualize
these authorities, but it cannot authorize implementation, override native
behavior, or satisfy a runtime or release gate.

## Product intent on iPad

The iPad app must feel like the same private downtime library as iPhone, with
more context visible at once—not a stretched phone, a desktop database, or a
task-management dashboard.

- The person sees artwork and meaningful metadata before controls.
- Available space reveals relationships: source, collection, selection, and
  detail can coexist when they genuinely help the current task.
- Resizing changes composition without changing meaning, committing work,
  replaying commands, losing safe drafts, or resetting selection.
- Touch remains first-class. Keyboard, pointer, menus, drag and drop, and
  multi-selection add speed without becoming exclusive paths.
- System typography, semantic surfaces, native bars, and system appearance are
  authoritative. Lime `#C6FF24` is the sole interface tint, not the content
  palette or a full-surface skin.
- Posters, covers, thumbnails, genres, progress, dates, people, services, and
  category colors can remain richly varied because they describe content.
- Enjoying encourages continuity and rediscovery; it never turns downtime into
  overdue work.

## One adaptive navigation system

Release one has exactly three fixed primary destinations:

1. Library
2. Enjoying
3. Logbook

Search remains a transient toolbar action, Add remains a toolbar action, and
Settings remains a menu/sheet destination. None becomes a fourth primary tab.
Player and Planner do not appear in the release-one shell.

The prototype direction is a native `TabView` using the adaptive tab/sidebar
system, defaulting to the compact tab-bar presentation. The three primary tabs
cannot be hidden or reordered. On iPad, the system may present the tabs at the
top or let the person reveal the sidebar form. Each tab owns its own secondary
navigation; a secondary sidebar never changes which primary tab is active.

```mermaid
flowchart TB
  Root["Fixed adaptive TabView"]
  Root --> Library["Library"]
  Root --> Enjoying["Enjoying"]
  Root --> Logbook["Logbook"]

  Library --> LSource["Sources: Home, Pile, pinned lists, groups"]
  LSource --> LContent["Items, lists, or search results"]
  LContent --> LDetail["Selected item or list detail"]

  Enjoying --> EContent["Active and resurfaced items"]
  EContent --> EDetail["Tracking detail and next action"]

  Logbook --> GContent["Timeline and filtered events"]
  GContent --> GDetail["Event detail, correction, note, or rating"]

  Search["Transient Search"] -.-> Library
  Search -.-> Enjoying
  Search -.-> Logbook
  Add["Focused Add"] -.-> Library
```

### Destination composition

| Destination | Expanded composition | Intermediate composition | Compact composition |
|---|---|---|---|
| Library | Sources → items/lists → selected detail | Sources → items/lists; detail pushes or replaces the secondary pane | Same tab and `NavigationStack` hierarchy as iPhone |
| Enjoying | Active/resurfacing lanes → selected tracking detail | List/grid → detail | Same tab and `NavigationStack` hierarchy as iPhone |
| Logbook | Timeline/filter context → selected event detail | Timeline → detail | Same tab and `NavigationStack` hierarchy as iPhone |

The expanded root sidebar and a destination's secondary navigation must never
produce a wasteful four-column shell. When represented in the downstream Figma
workbench, it should show the decided behavior: either the root sidebar carries
the selected tab's secondary sources, or the destination's redundant source
column collapses while the root sidebar is visible. This is one responsive
system, not a second design.

## Width-driven composition

Do not equate portrait with compact or landscape with regular. iPadOS 26 lets a
person resize windows fluidly, and the same orientation can contain many useful
widths. Composition responds to the actual space and content fit.

```mermaid
flowchart LR
  W["Available window width changes"] --> Fit{"Full composition still fits?"}
  Fit -->|yes| Full["Keep complete layout stable"]
  Fit -->|no| Hide["Remove tertiary inspector/detail first"]
  Hide --> FitsTwo{"Two useful panes fit?"}
  FitsTwo -->|yes| Two["Preserve source/content or content/detail"]
  FitsTwo -->|no| Compact["Collapse to one task column and compact tab hierarchy"]

  Full --> Restore["Preserve route, selection, filters, focus, scroll, and safe draft"]
  Two --> Restore
  Compact --> Restore
```

Required rules:

- Design the complete layout first and delay compact substitution until it no
  longer fits.
- Remove an inspector or tertiary detail before removing primary navigation.
- Preserve the person's current task across every resize in both directions.
- Support all interface orientations and remove any full-screen-only
  assumption; `UIRequiresFullScreen` must not enter the target.
- Use native safe areas and toolbars so iPadOS window controls can occupy the
  leading toolbar edge without covering DownTimed controls.
- Extend artwork/content beneath system navigation only through native APIs;
  do not simulate Liquid Glass or draw custom window chrome.
- Verify full-screen, half, third, quadrant, narrow floating, and practical
  minimum window arrangements across small and large supported iPads.

## Visual and content hierarchy

### Library

- The content pane leads with the selected source name, count/context, and an
  artwork-rich adaptive grid or purposeful list—not explanatory prototype
  cards.
- Posters and covers retain recognizable aspect ratios. A missing image uses a
  category-aware system placeholder with title text, never a random gradient.
- Each item exposes only metadata useful at that level: identity and year or
  creator first; progress, next checkpoint, release state, duration, platform,
  or companion context when relevant.
- Grid density grows with space. Cards do not stay phone-sized in a vast empty
  canvas, and text does not stretch into unreadably long lines.
- Selection is primarily system-owned. Lime may reinforce the selected icon,
  progress, focus, or primary action, but a large fluorescent row or panel is
  not the default selection treatment.

### Item detail

- Hero artwork, title, creator/year/category, personal status, and the next
  meaningful action form the first visual group.
- Tracking, lists, notes, ratings, metadata, and provenance appear in a stable
  hierarchy through sections and an optional inspector; they are not equal
  cards competing for attention.
- Provider and personal values are labeled distinctly. Color and position are
  never the only distinction.
- Destructive actions live in a clearly separated menu or section and state
  their exact scope.

### Enjoying

- The first content answers “what was I enjoying?” and “what fits now?”
  through active items and a small number of explainable lanes.
- Artwork, current progress, next checkpoint, and the reason an item surfaced
  are visible together.
- Fast progress/log actions are available without forcing tracking setup or a
  completion target.
- Paused, abandoned, and completed remain precise states, not red overdue
  labels.

### Logbook

- The timeline is chronological, artwork-supported, and grouped by human dates.
- Filters remain visible and reversible without replacing the timeline.
- Selecting an event shows occurrence date, session, rating, note, companions,
  and correction lineage without confusing the event with its library item.
- Repeats are separate events. Correcting a date never silently rewrites a
  different occurrence.

## Presentations and transient UI

| Task | Regular-width default | Compact-width adaptation |
|---|---|---|
| Choose list, filter, sort, date, or short option set | Anchored native popover/menu | System-adapted sheet/menu |
| Add or edit a short item | Form-sized sheet or popover with explicit Cancel/Save | Native sheet |
| Review rich capture or duplicate candidates | Page-sized sheet or dedicated content column | Page/full-height sheet |
| Inspect secondary metadata | Inspector when it helps comparison | Pushed section or sheet |
| Destructive confirmation | System alert/confirmation dialog naming exact scope | Same semantic confirmation |

- No nested popovers.
- Tapping outside a popover cannot discard a meaningful draft silently.
- A sheet does not become full screen merely because the canvas is large.
- A persistent detail task belongs in a pane, not a giant modal.
- Presentation adaptation preserves entered values, validation errors, and
  focus.

## Keyboard, pointer, menu bar, and drag/drop

### Keyboard and menu bar

- SwiftUI `commands` provides predictable File, Edit, and View menus on iPadOS
  26. Library, Enjoying, Logbook, search, sidebar visibility, and common
  selection commands remain in stable positions.
- Inapplicable commands are disabled, not removed and reshuffled.
- Standard shortcuts keep their standard meanings. Additional shortcuts exist
  only for frequent, discoverable actions and appear beside their menu items.
- Escape dismisses the topmost transient presentation without undoing committed
  work. Return activates the clear default action only when that default is
  safe.
- Full Keyboard Access must complete every release-one flow with visible focus.

### Pointer

- Native controls receive system hover/highlight behavior automatically.
- Hover may clarify a target but never reveal the only path to an action.
- Targets remain touch-sized even when the pointer is precise.

### Drag and drop

- Dragging an item to Pile or a list may copy/move a placement only according
  to the destination's explicit semantics.
- Reordering, list assignment, and import accept multiple items where the
  underlying command supports them.
- Every drag action has a visible menu, button, edit mode, or destination picker
  equivalent.
- Drop feedback names copy/move scope; invalid, stale, deleted, or conflicting
  destinations reject safely and explain recovery.
- Transfer payloads contain only minimum stable identifiers or public portable
  representations. Notes, credentials, private metadata, and live model objects
  never enter a drag payload.

## State and interruption contract

Every iPad surface shows the applicable state explicitly:

`loadingLocal`, `content`, `empty`, `offline`, `queued`, `syncing`,
`needsAttention`, `failed`, and `readOnlyDuringMigration`.

Resize, rotation, backgrounding, window movement, memory pressure, protected
data loss, provider failure, and iCloud delay cannot turn saved local content
into an empty state. A safe draft remains associated with a stable draft ID and
re-resolves its target before commit.

```text
ON windowOrSizeChange(newGeometry):
  capture stable primaryDestination
  capture stable secondaryRouteIDs
  capture selectedObjectID, filters, focusTarget, scrollAnchor, safeDraftID

  choose widest composition that fits without clipping or tiny targets
  hide tertiary presentation before collapsing primary hierarchy
  rebuild presentation from stable IDs only

  IF selected object still exists and is permitted:
    restore selection and logical focus
  ELSE:
    focus the nearest surviving source or result heading

  IF safe draft still resolves and base revision remains valid:
    preserve draft without committing it
  ELSE:
    present explicit recover/review state

  NEVER replay a domain command merely because layout changed
```

## Accessibility and measurable sizing

- Interactive targets are at least 44 by 44 points with enough separation to
  avoid adjacent accidental activation.
- Body copy uses system text styles; 17 points is the normal iOS/iPadOS body
  reference, and every Dynamic Type size is supported.
- Ordinary text meets at least 4.5:1 contrast; large/bold text meets at least
  3:1. Lime combinations are measured rather than assumed safe.
- Artwork is decorative when adjacent text fully identifies the item. A
  user-authored image with independent meaning has an editable description.
- Selection, progress, rating, sync, error, and completion never depend on
  color, artwork, hover, motion, or pane position alone.
- VoiceOver order follows the task within one pane before moving to the next.
  Resizing never makes reading order contradict visual order.
- Voice Control names are visible and unique in context; Switch Control avoids
  decorative duplicate stops.
- Reduce Motion removes nonessential zoom/travel; Reduce Transparency replaces
  translucent functional chrome with an opaque semantic treatment.
- Largest text sizes collapse dense layouts into a single logical reading
  column rather than shrinking or clipping type.

## Downstream Figma alignment checklist

Current frame, interaction, adaptive, state, and inspection evidence for this
checklist is tracked in the live
[Figma prototype coverage ledger](19-figma-prototype-coverage-ledger.md).
That ledger records brainstorming/alignment coverage; it does not lower any
requirement in this blueprint or gate native implementation.

There is one decided DownTimed product direction, not three style alternatives.
When maintained, the Figma file should follow Apple design resources and real
native component anatomy. Every frame below is a downstream representation of
the same system and uses realistic private sample data.

### Required adaptive frames

1. Library at full-width landscape with tabs, source, content, and detail.
2. Library at full-width portrait with the correct reduced pane count.
3. Library in half-width and third-width arrangements.
4. Library at the practical minimum window width using the compact hierarchy.
5. Root tab bar and user-revealed sidebar presentations without redundant
   navigation or a four-column canvas.
6. Enjoying at expanded, intermediate, and compact widths.
7. Logbook at expanded, intermediate, and compact widths.
8. Light, dark, Increase Contrast, largest Dynamic Type, Reduce Transparency,
   and visible keyboard-focus checkpoints.
9. Compact task-preservation endpoints for active search, safe editing,
   multi-selection, progress editing, and Logbook correction.

### Required connected flows

1. Search, link/identifier, local-file, or manual capture → review identity and
   duplicate evidence → choose Pile/list or create Todo/Collection/Smart → save.
2. Library/Pile/list → item detail → edit personal metadata and list placement.
3. Create and organize Todo, Collection, Smart, group, and Ingredient structures;
   filter, sort, group, and reveal completed Todo entries without changing data.
4. Library/Enjoying → choose or change one of the five tracking modes → progress,
   journal, pause/recovery, partial finish, or local activity receipt.
5. TV show/season → spoiler-safe episode → watched-through review → caught-up
   state → newly aired episode resurfacing in Continue.
6. Item/Enjoying → Quick Log now or choose date → local receipt → Logbook event.
7. Logbook → filter → event detail → correct date, add private context, remove an
   exact event, inspect Stats calculation, or optionally record the approved
   five-star rating in half-star increments. Rating remains skippable and never
   blocks logging or completion.
8. Select multiple items → assign/move/copy/remove with an exact preview and
   receipt where applicable.
9. Drag an item to a list, then complete the same action with the destination
   picker and keyboard.
10. Send or receive an independent list copy while representing—but not
    recreating—the native system share interface.
11. Pause or cancel a staged import, review restore outcomes, and preserve a
    visibly disabled conflict path until its policy is approved.
12. Review local and iCloud state plus Trakt connection, coordinator election,
    offline queue, handoff, and disconnect; then cover iCloud account change
    and local-only continuation without inventing cross-account transfer or a
    private-iCloud device coordinator protocol.
13. Resize during search, a safe edit draft, selection, tracking, and Logbook
    correction; each returns to the same task without replay.
14. Open Settings/Data Management and return focus to the invoking control.
15. Exercise empty, offline/provider unavailable, queued sync, recoverable
    failure, read-only migration, and protected-data-unavailable states.

Core destination choices, switches, and steppers must show reversible changed
states. Destination receipts must name the exact list selected. A static control
or generic receipt is not connected-flow evidence.

The prototype may connect `RZ01` through `RZ05` as explicit compact endpoints,
but those static frames never count as proof of live resizing, focus or scroll
restoration, safe-draft persistence, or command non-replay.

### Existing frame disposition

The audit screenshots `28-ipad-library-three-destinations.png`,
`29-ipad-portrait-three-destinations.png`, and
`39-ipad-library-source-three-destinations.png` are historical scope-check
evidence only. They are not approved visual targets because they:

- leave most of the canvas unused;
- place design notes such as “Keyboard & pointer” inside product content;
- provide too little artwork and decision metadata;
- use custom cards and a large lime selection treatment where native hierarchy
  should lead; and
- do not demonstrate fluid window sizes, real flows, transient presentations,
  accessibility states, or interruption preservation.

They have been superseded by the current connected prototype and remain
historical evidence only.

## Runtime and release evidence

Product/domain decisions authorize implementation. Figma approval does not.
Before the iPad slice is complete:

- run the connected flows in iPad simulators at common full, half, third,
  quadrant, narrow, and minimum sizes;
- resize interactively while selections, safe drafts, filters, and detail are
  active;
- test all orientations and verify no `UIRequiresFullScreen` dependency;
- verify native toolbar accommodation for iPadOS window controls;
- exercise touch, hardware keyboard, pointer, menu bar, drag/drop, and the
  non-drag alternatives;
- pass VoiceOver, Voice Control, Switch Control, Full Keyboard Access, Dynamic
  Type, contrast, Reduce Motion, Reduce Transparency, and right-to-left checks;
- run the same domain-command and persistence tests as iPhone; and
- repeat release-critical accessibility and multitasking checks on physical
  iPad hardware.

When submitting with the iOS/iPadOS 27 SDK, the target must also satisfy
Apple's current launch-screen configuration requirement even though the
minimum deployment target remains iPadOS 26.

## Apple primary references

- [Designing for iPadOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ipados)
- [Layout](https://developer.apple.com/design/human-interface-guidelines/layout)
- [Sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars)
- [Split views](https://developer.apple.com/design/human-interface-guidelines/split-views)
- [Windows](https://developer.apple.com/design/human-interface-guidelines/windows)
- [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)
- [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)
- [Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers)
- [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)
- [Drag and drop](https://developer.apple.com/design/human-interface-guidelines/drag-and-drop)
- [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- [Elevate the design of your iPad app, WWDC25](https://developer.apple.com/videos/play/wwdc2025/208/)
- [Enhancing your app's content with tab navigation](https://developer.apple.com/documentation/swiftui/enhancing-your-app-content-with-tab-navigation)
- [`NavigationSplitView`](https://developer.apple.com/documentation/swiftui/navigationsplitview)
- [TN3192: Migrating from `UIRequiresFullScreen`](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key)
- [TN3208: Launch-screen App Store requirements](https://developer.apple.com/documentation/technotes/tn3208-preparing-your-apps-launch-screen-to-meet-app-store-requirements)
