# Accessibility and Platform Matrix

Status: normative destination specification with partial executable coverage
Reference date: 2026-07-13 (Asia/Dubai)
Native implementation status: Core Data is selected and production-composed.
Fourteen fixture journeys pass on each device family, the fixture-free shipping
journey passes on iPhone and iPad, and selected Dynamic Type/adaptive-navigation
cases exist. No sync adapter, iOS 26 runtime, physical-device matrix, or complete
release evidence is verified. See the canonical
[agent handoff](../../docs/agent-handoff.md).

This document defines how DownTimed must remain understandable, operable, and
private across Apple device classes and assistive technologies. It is read with
the [suite README](README.md), especially its master invariants and traceability
rules, and the [scope and decision register](00-scope-and-decisions.md).
The detailed original iPad composition and prototype matrix live in
[18 iPad experience blueprint](18-ipad-experience-blueprint.md).

The destination product is iPhone and iPad. App Intents and Spotlight are
secondary surfaces with deliberately smaller capabilities. Widgets and the
Share extension remain absent unless `DEC-SYSTEM-EXTENSIONS-001` approves them;
CarPlay remains conditional on Player and entitlement approval. A future Mac product is a separate project and is
described only to prevent accidental platform assumptions from leaking into the
native mobile domain.

## Normative language and evidence boundary

- **Must** is a release-blocking requirement for every included surface.
- **Should** is the default unless a documented platform limitation proves it
  inappropriate.
- **May** is an optional enhancement that cannot be required to complete a
  primary task.
- Automated accessibility audits are evidence, not certification.
- Simulator behavior is not sufficient evidence for VoiceOver, audio routing,
  notification privacy, background playback, or CarPlay.
- A passing screenshot comparison cannot prove focus order, labels, values,
  actions, timing, announcements, keyboard access, or Switch Control behavior.

Primary Apple references:

- [Accessibility in the Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- [Performing accessibility testing for your app](https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app)
- [Performing accessibility audits for your app](https://developer.apple.com/documentation/accessibility/performing-accessibility-audits-for-your-app)
- [SwiftUI accessibility fundamentals](https://developer.apple.com/documentation/swiftui/accessibility-fundamentals)
- [WidgetKit](https://developer.apple.com/documentation/widgetkit)
- [App Intents](https://developer.apple.com/documentation/appintents)
- [Core Spotlight](https://developer.apple.com/documentation/corespotlight)
- [App extensions](https://developer.apple.com/app-extensions/)
- [CarPlay](https://developer.apple.com/carplay/)

## Accessibility principles

1. The domain command is the source of truth. Touch, keyboard, VoiceOver,
   Voice Control, Switch Control, App Intent, and notification actions invoke
   the same validated command and produce the same event.
2. Accessibility is not a parallel UI. Standard SwiftUI controls and native
   navigation are preferred, then enhanced with labels, values, traits,
   actions, focus, and announcements where the default semantics are
   insufficient.
3. Every primary action has a visible control. Gestures and context menus are
   accelerators, never the only path.
4. Reading order follows task order. Visual rearrangement on iPad cannot create
   a contradictory accessibility hierarchy.
5. Status, progress, rating, sync, error, selection, and destructive scope are
   never conveyed by color, artwork, motion, haptics, or position alone.
6. Privacy applies to system surfaces. An accessible label must not reveal data
   that the visual surface intentionally redacts.
7. Large text changes the composition rather than shrinking text, clipping it,
   or forcing horizontal scrolling for ordinary content.
8. Focus restoration is part of every navigation, modal, deletion, bulk
   operation, and error contract.

## Stable accessibility requirement catalog

| Requirement | Normative contract | Primary proof |
|---|---|---|
| **AX-BASE-001** | Use native semantic controls and expose one coherent accessibility element per meaningful control or content unit. Decorative artwork is hidden from assistive technology. | TEST-AX-001, TEST-AX-002 |
| **AX-TARGET-001** | Primary touch targets are at least 44 by 44 points. Dense controls expand their hit region without overlapping adjacent actions. | TEST-AX-001 |
| **AX-TEXT-001** | User-facing text supports every Dynamic Type size, including the largest accessibility sizes. | TEST-AX-006 |
| **AX-TEXT-002** | Titles, dates, values, and errors reflow without truncating essential meaning. Horizontal scrolling is reserved for inherently two-dimensional content, with an accessible alternative. | TEST-AX-006 |
| **AX-COLOR-001** | No state or action depends on hue alone. Text, shape, symbol, trait, or explicit value conveys the same meaning. | TEST-AX-008 |
| **AX-CONTRAST-001** | System chrome and branded content remain legible in light, dark, Increase Contrast, and Reduce Transparency configurations. | TEST-AX-008 |
| **AX-FOCUS-001** | On presentation, focus moves to the screen or modal heading unless an urgent validation error requires focus. | TEST-AX-009 |
| **AX-FOCUS-002** | Cancel restores focus to the invoking control. Commit moves focus to a result summary or the logical successor, never to an arbitrary root element. | TEST-AX-009 |
| **AX-FOCUS-003** | iPad split-view column changes, compact/regular and Stage Manager size transitions, independent scene restoration, selection changes, and inspector presentation preserve a predictable focus path. Restored focus is resolved from an account/store-scoped stable route, never a stale screen snapshot or destructive confirmation. | TEST-AX-009, TEST-AX-005 |
| **AX-NAV-001** | Screens expose concise headings, grouped sections, selected state, and current navigation context. | TEST-AX-002 |
| **AX-ACTION-001** | Every swipe, drag, interwindow drag-and-drop, reorder, scrub, long press, and context-menu action has a visible button, menu, destination picker, adjustable action, keyboard command, or edit mode equivalent. A dropped item announces copy/move scope and failure without exposing private payload fields. | TEST-AX-002, TEST-AX-005 |
| **AX-ACTION-002** | Destructive controls name their exact scope, preview affected counts, and remain distinguishable from archive, remove-download, unfollow, and remove-from-list actions. | TEST-AX-002, TEST-AX-003 |
| **AX-VOICEOVER-001** | Every primary flow is completable using VoiceOver alone on a physical device. Labels name the object, values expose state, and hints explain only non-obvious consequences. | TEST-AX-002 |
| **AX-VOICEOVER-002** | Asynchronous completion, failure, queue movement, playback change, and sync conflict changes are announced once at the useful granularity. | TEST-AX-002, TEST-AX-010 |
| **AX-VOICECONTROL-001** | Visible action names are unique within their context and match spoken labels closely enough for Voice Control targeting. | TEST-AX-003 |
| **AX-SWITCH-001** | Switch Control reaches every action in task order without entering decorative or duplicate elements. | TEST-AX-004 |
| **AX-KEYBOARD-001** | Full Keyboard Access supports navigation, activation, dismissal, list movement, selection, forms, and conflict resolution on iPad. | TEST-AX-005 |
| **AX-KEYBOARD-002** | Keyboard shortcuts are discoverable in menus and never replace a visible command. Escape cancels transient UI without discarding committed work. | TEST-AX-005 |
| **AX-MOTION-001** | Reduce Motion removes nonessential parallax, zoom, matched-geometry travel, celebration, and auto-scrolling. State changes remain understandable. | TEST-AX-007 |
| **AX-TRANSPARENCY-001** | Reduce Transparency replaces translucent functional chrome with an opaque semantic material that preserves hierarchy and contrast. | TEST-AX-008 |
| **AX-HAPTIC-001** | Haptics reinforce but never uniquely communicate success, failure, selection, or progress. | TEST-AX-010 |
| **AX-ERROR-001** | Errors identify the affected field or object, explain what remains saved, provide recovery, and move focus to the first actionable problem. Protected-data-unavailable is named as a temporary locked-device state, never announced as an empty library, missing account, or completed cleanup. | TEST-AX-009, TEST-AX-002 |
| **AX-PROGRESS-001** | Progress exposes mode, current value, total when known, unit, and completion state as text. Adjustable controls announce increments and boundaries. | TEST-AX-002, TEST-AX-006 |
| **AX-DATE-001** | A date-only Quick Log is labeled and announced as a calendar day, never as midnight or an inferred time. The native date picker is bounded through today, exposes its selected value, preserves the draft after recoverable failure, and returns focus to `Choose Date…` on cancellation. | TEST-AX-002, TEST-TRACK-017 |
| **AX-CHART-001** | Charts and activity graphs have a textual summary and navigable data representation; the visual chart is never the sole record. | TEST-AX-002 |
| **AX-ARTWORK-001** | Artwork is decorative when title text is present. User-authored images with independent meaning receive a concise editable description. | TEST-AX-001 |
| **AX-TV-001** | Spoiler-hidden episode titles, summaries, and artwork remain hidden from accessibility labels, rotors, Spotlight, notifications, and previews until revealed. | TEST-AX-002, TEST-AX-010 |
| **AX-PLAYER-001** | Player controls expose episode, playback state, elapsed and remaining time, speed, queue position, download state, and seek increments. Remote actions and in-app actions stay consistent. | TEST-AX-002, TEST-AX-011 |
| **AX-PLAYER-002** | Chapters, show notes, links, and available transcripts are structured and navigable. The app never claims a transcript exists when the feed does not provide one. | TEST-AX-002 |
| **AX-PLAN-001** | Planner dates state whether they are all-day, timed, floating, or zoned. Recurrence edits clearly distinguish this occurrence, this and future occurrences, and the entire series. | TEST-AX-002, TEST-AX-003 |
| **AX-IMPORT-001** | Import review exposes source row, proposed match, confidence, warnings, decision, and reconciled totals without requiring a wide table. | TEST-AX-006, TEST-AX-002 |
| **AX-SYNC-001** | Sync status distinguishes saved locally, queued for iCloud, queued for a provider, conflict, retrying, failed, provider relink required on this device, and another device currently elected to sync using text and actions. | TEST-AX-002, TEST-AX-008 |
| **AX-DELETE-001** | Confirmation states what is removed from a list, device, iCloud, provider, or all locations, and where recovery is possible. | TEST-AX-002, TEST-AX-003 |
| **AX-PRIVACY-001** | Accessibility output follows the same privacy redaction as the visible system surface. Hidden notes, locations, spoilers, and titles are not spoken. Persisted Spotlight and any separately approved App Group projection are redacted before storage, so a lock transition, extension crash, or stale process cannot reveal a field that the current surface forbids. | TEST-AX-010 |
| **AX-COGNITIVE-001** | Core actions use consistent names and placement, avoid time pressure, preserve entered data after validation failure, and provide plain-language recovery. | TEST-AX-012 |
| **AX-ASSIST-001** | A reduced, task-focused presentation remains usable under Assistive Access without hiding data ownership or destructive scope. | TEST-AX-012 |
| **AX-RTL-001** | Bidirectional text and right-to-left layout preserve reading order, progress meaning, media numbering, and directional control semantics. | TEST-AX-006 |

## Platform and system-surface matrix

| Surface | Destination role | Navigation and input | Write authority | Accessibility contract | Privacy boundary |
|---|---|---|---|---|---|
| **iPhone** | Required primary product surface. | Tab-based task areas, NavigationStack, sheets, search, menus, visible edit modes, touch and assistive input. The Quick Log date editor is a native date-only sheet with Cancel and Log actions. | Full validated domain commands. | All AX requirements apply. At accessibility text sizes, multi-column content collapses to a linear task flow. | Full private data is available after device authorization; lock-screen and notification exposure remains separately controlled. |
| **iPad** | Required primary product surface. | Three fixed tabs in the native adaptive tab/sidebar system, with per-destination NavigationSplitView depth, optional inspector, fluid window resizing, pointer, keyboard, interwindow drag and drop plus destination-picker alternatives. The Quick Log date editor uses a native anchored popover/form that may adapt to a sheet in compact width. Scene restoration stores only stable account/store-scoped routes and safe draft references. | Full validated domain commands, including multiwindow-safe base revisions and stale-drop rejection. | AX-FOCUS-003 and keyboard requirements are release-blocking. Compact-width iPad uses the same three-tab task hierarchy as iPhone rather than a squeezed desktop layout; size transitions preserve task, focus, and safe draft state. | A secondary window must not reveal a previously selected private item after account change, deletion, protected-data loss, or privacy-mode change. Drag payloads contain only minimum stable identifiers and reject cross-account destinations. |
| **Widget** | Conditional after `DEC-SYSTEM-EXTENSIONS-001`; absent from release one unless that decision explicitly approves it. If approved, it offers glanceable resurfacing, progress, next item, or upcoming plan and is never a library editor. | System widget interactions and App Intent-backed buttons where supported. | Only narrow idempotent commands such as quick log, mark a task complete, or open the app to confirmation. No bulk or destructive command. | Labels include item and action context. Color and artwork are supplementary. | Notes, ratings, exact locations, conflict details, and spoilers are excluded. Sensitive values use system privacy redaction. |
| **App Intent, Siri, Shortcuts** | Search, capture, query, start tracking, quick log, add to a list, or prepare a planner action. | Spoken or parameter-driven dialog with entity disambiguation. | Read commands may complete directly. External, ambiguous, bulk, or destructive writes require confirmation or app handoff. | Disambiguation speaks type, year/creator, and destination without relying on artwork. Errors preserve parameters for retry. | Intent results disclose the minimum requested fields. Private notes and precise locations require explicit parameters and an unlocked context. |
| **Spotlight** | Local discovery and deep linking into saved records. | System search result opens the canonical app route. | Read-only persisted projection. Mutation occurs after app handoff. | Result labels include media type and enough identity to distinguish duplicates. A stale/locked result opens a redacted or recoverable destination without speaking hidden data. | The at-rest index contains only fields permitted while locked; richer unlocked-only search remains inside the app. Policy changes persist a new index generation and delete/rebuild stale records before reporting completion. |
| **Share extension** | Conditional after `DEC-SYSTEM-EXTENSIONS-001`; absent from release one unless that decision explicitly approves the target, App Group, and entitlement. If approved, it captures a URL, text, image, or file into the reviewed staging contract. | A short native extension form with destination and save/cancel actions; the app can resume a committed handoff by stable operation ID. | The extension atomically publishes one minimal staged manifest. Only the main app claims it and runs the idempotent canonical capture command; matching, import review, and destructive replacement stay in the app. | The extension supports Dynamic Type, keyboard, VoiceOver, and distinct staged, imported, cancelled, expired, and failed announcements. | It displays only the shared input and chosen destination. Security-scoped access and temporary copies are operation-owned, redacted, and deleted after claim/commit, cancel, expiry, account mismatch, or failure. |
| **CarPlay** | Conditional podcast audio surface if Player is in the approved release and the required entitlement is available. | Audio-safe lists, Now Playing, queue, play/pause, skip, seek, and limited episode selection. | Playback and queue commands only. Library editing, Planner, import, conflict resolution, and deletion are unavailable. | Large standard templates, concise labels, predictable remote commands, and no visual-only state. TEST-AX-011 becomes release-blocking when included. | Show title and episode metadata follow the user's CarPlay/lock-screen privacy setting. Notes, ratings, and planner data never appear. |
| **Future Mac product** | Explicitly outside this project. | No Mac scene, menu, window, shortcut, or AppKit requirement is created here. | None in the current product. | Shared pure-domain vocabulary may inform a later independent accessibility specification; mobile UI assumptions do not become Mac requirements. | No current CloudKit sharing or automatic Mac entitlement is implied. |

## Adaptive layout matrix

| Environment | Required composition | Prohibited failure |
|---|---|---|
| iPhone compact portrait | One primary task column; secondary metadata follows the primary action. | Side-by-side controls that force clipping or tiny targets. |
| iPhone landscape where supported | Preserve task order; use available width without creating a separate navigation model. | Hiding primary actions behind orientation-only menus. |
| iPad compact width or narrow resizable window | Same three tabs, hierarchy, and focus order as compact iPhone, with platform-appropriate spacing; a live editor or safe draft survives regular-to-compact transition. | Assuming every iPad has a regular-width split view, duplicating a route, or discarding an in-progress safe draft during resize. |
| iPad regular width | The selected destination may show its source/content/detail hierarchy; inspector appears only for secondary context. Selection and focus survive compact-to-regular transition without replaying a command. | Screen-reader order that jumps between columns unpredictably, a redundant four-column shell, or restoration of a stale selected item. |
| iPad with external keyboard and pointer | Complete keyboard path, visible focus, hover as enhancement, discoverable commands, and destination-picker equivalents for same-window and interwindow drag and drop. | Pointer hover or drag as the only way to reveal or move an action; putting notes, tokens, or other private fields in a drag payload. |
| Any device at accessibility text sizes | Single logical reading column for dense cards, forms, conflicts, and import review; labels appear above values. | Fixed-height cards, clipped text, horizontal form scrolling, or overlapping controls. |
| Right-to-left language | Mirrored navigation and layout where semantic; episode identifiers and time direction remain intelligible. | Reversing media identifiers or playback meaning merely because layout mirrors. |

## Assistive technology and setting matrix

| Technology or setting | Required behavior | Representative flows | Required evidence |
|---|---|---|---|
| VoiceOver | Logical order, concise labels and values, custom actions only when visible equivalents exist, stable focus, useful announcements. | Onboarding, capture, list triage, tracking, partial completion, Player, Planner, import, conflict, backup, trash/restore. | TEST-AX-002 on physical iPhone and iPad. |
| Voice Control | Unique visible control names and no unlabeled repeated “More” or “Add” actions without object context. | Search results, item cards, bulk preview, recurrence choice, destructive confirmation. | TEST-AX-003. |
| Switch Control | Linear scanning reaches every task action without duplicate decorative stops. | Item detail, forms, queue controls, import decisions, conflict resolution. | TEST-AX-004 on physical hardware. |
| Full Keyboard Access | Tab/arrow traversal, activation, menus, Escape, selection, and focus visibility. | iPad split view, search, filters, list reordering, Planner, sync conflict. | TEST-AX-005. |
| Assistive Access | Core capture, choose, resume, complete, and play tasks remain direct and recoverable. | Pile, Enjoying, next episode, mini player, Today tasks. | TEST-AX-012. |
| Larger Text and Bold Text | Text reflows, controls grow, and hierarchy remains visible without ellipsis hiding identity. | Every primary screen plus long localized strings. | TEST-AX-006. |
| Increase Contrast | Boundaries, selected state, focus, text, and chart marks become clearer. | Theme gallery, lists, ratings, sync states, graphs. | TEST-AX-008. |
| Differentiate Without Color | Text and symbols distinguish state, rating, sync, conflict, and completion. | Library cards, conflict rows, queue, Planner status. | TEST-AX-008. |
| Reduce Transparency | Functional chrome becomes opaque while content hierarchy remains intact. | Navigation, tab bar, sheets, player chrome, Liquid Glass controls. | TEST-AX-008. |
| Reduce Motion | Navigation and state changes use restrained transitions with no required animated path. | Reorder, completion, mini-player expansion, charts, theme changes. | TEST-AX-007. |
| Button Shapes | System affordances remain visible and custom styling does not suppress the setting. | Text buttons, toolbar actions, inline links. | TEST-AX-008. |
| Mono Audio, captions, and hearing support | Player information and chapter/show-note content is available visually; no instruction relies on sound alone. | Podcast playback, timer completion, download failure. | TEST-AX-010. |

## Focus lifecycle

The same focus contract applies to sheets, popovers, alerts, full-screen
review flows, and navigation destinations.

~~~mermaid
stateDiagram-v2
  [*] --> Invoker
  Invoker --> ContainerHeading: present
  ContainerHeading --> FirstControl: explore
  FirstControl --> FirstInvalidField: validation fails
  FirstInvalidField --> FirstControl: correction accepted
  FirstControl --> CommitStatus: commit
  CommitStatus --> ResultSummary: success or recoverable failure
  ResultSummary --> LogicalSuccessor: dismiss after commit
  ContainerHeading --> Invoker: cancel without commit
  LogicalSuccessor --> [*]
  Invoker --> [*]
~~~

Rules:

- Validation never resets unrelated fields.
- A recoverable asynchronous failure keeps focus inside the active task and
  exposes Retry and Cancel.
- Deleting the selected item on iPad focuses the next logical item or the
  containing list heading.
- Returning from a deep link focuses the destination heading, not the tab bar.
- Background sync never steals focus; it updates a labeled status region and
  announces only a user-actionable change.
- Scene restoration resolves the saved route against the current account/store
  generation before restoring focus. An unavailable protected store keeps focus
  on a temporary locked-state heading; it never falls through to an empty view.
- A compact/regular size transition preserves the active control or moves focus
  to the same logical section heading when that control no longer exists in the
  new composition. Another window's presentation never steals focus.

## Reflow decision model

~~~mermaid
flowchart TD
  Environment["Read width, Dynamic Type, locale, and accessibility settings"] --> LargeText{"Accessibility text size?"}
  LargeText -->|Yes| Linear["Use one logical content column"]
  LargeText -->|No| Width{"Regular usable width?"}
  Width -->|No| Linear
  Width -->|Yes| Split["Allow source and detail columns"]
  Split --> Inspect{"Secondary context is useful?"}
  Inspect -->|Yes| Inspector["Present an optional inspector"]
  Inspect -->|No| Detail["Keep one detail focus region"]
  Linear --> Preserve["Preserve command order and labels"]
  Inspector --> Preserve
  Detail --> Preserve
  Preserve --> Verify["Verify no clipping, overlap, or hidden primary action"]
~~~

Cards may become rows, labels may move above values, grids may become lists,
and toolbars may become menus. The command names, destructive scope, selection,
and reading order do not change.

## Non-gesture command equivalence

~~~mermaid
flowchart LR
  Command["Validated domain command"] --> Visible["Visible button or edit mode"]
  Command --> Menu["Menu or context menu accelerator"]
  Command --> Keyboard["Keyboard command"]
  Command --> VoiceOver["VoiceOver action or adjustable control"]
  Command --> VoiceControl["Voice Control target"]
  Command --> Switch["Switch Control reachable action"]
  Gesture["Swipe, drag, long press, or scrub"] --> Command
  Visible --> Feedback["Same result, error, undo, and focus behavior"]
  Menu --> Feedback
  Keyboard --> Feedback
  VoiceOver --> Feedback
  VoiceControl --> Feedback
  Switch --> Feedback
~~~

Examples:

- Drag-to-reorder has Move Up, Move Down, Move to Top, and destination-picker
  actions.
- Swipe-to-delete has a visible More menu and Trash action.
- Progress scrubbing has accessible increment/decrement and direct value entry.
- Long-press context menus duplicate visible item-detail actions.
- Multi-select supports an explicit Select mode with selected-count feedback.
- Same-window and interwindow drag and drop have a destination picker that
  previews copy/move scope, rejects stale or cross-account destinations, and
  returns focus to the source or committed destination result.

## Flow-specific accessibility contract

| Flow | Required behavior | Requirements | Acceptance tests |
|---|---|---|---|
| FLOW-DT-ONBOARD-001 | iCloud states use plain language, local-only use remains available, and progress does not trap focus. | AX-NAV-001, AX-ERROR-001, AX-SYNC-001 | TEST-AX-002, TEST-AX-006 |
| FLOW-DT-SEARCH-001 | Search scope, local/provider sections, loading, empty state, and duplicate identity are announced; dismissal restores the invoking focus. | AX-FOCUS-001, AX-FOCUS-002, AX-NAV-001 | TEST-AX-002, TEST-AX-006, TEST-AX-009 |
| FLOW-DT-CAPTURE-001 | Search sections and add results announce type and identity; duplicate review is not artwork-dependent. | AX-VOICEOVER-001, AX-IMPORT-001 | TEST-AX-002 |
| FLOW-DT-TRIAGE-001 | Move, copy, dismiss, and multi-select actions are available without drag or swipe. | AX-ACTION-001, AX-FOCUS-002 | TEST-AX-005, TEST-AX-004 |
| FLOW-DT-TRACK-001 | Mode, unit, current value, total, and session state are explicit; mode changes preserve prior events. `Log Now` is a visible direct action. `Choose Date…` opens the native date-only editor, announces the selected day and future-date error, and never exposes a fabricated time. Cancel Session is exposed only for a provably empty Just Enjoying session, and its destructive confirmation says that the LibraryItem and cancelled occurrence remain while the current session ends; dismissal restores focus and writes nothing. | AX-PROGRESS-001, AX-DATE-001, AX-ACTION-001, AX-FOCUS-002 | TEST-AX-002, TEST-TRACK-016, TEST-TRACK-017 |
| FLOW-DT-TV-001 | Spoilers remain redacted in every visible and spoken surface; season actions name their scope. | AX-TV-001, AX-ACTION-002 | TEST-AX-010 |
| FLOW-DT-COMPLETE-001 | The partial-completion dialog reads current progress before the two completion choices and Cancel. Local completion is announced immediately as saved/provisional without waiting for every device; settled Logbook/provider state is announced separately when terminal resolution finishes. | AX-FOCUS-001, AX-PROGRESS-001, AX-SYNC-001 | TEST-AX-002, TEST-AX-009 |
| FLOW-DT-REPEAT-001 | “Start another session” is distinct from editing the prior completion. | AX-ACTION-002, AX-COGNITIVE-001 | TEST-AX-003 |
| FLOW-DT-RATING-001 | Unrated, numeric zero, raw scale, displayed scale, correction, and clear are spoken distinctly; adjustable controls expose exact increments and bounds. | AX-PROGRESS-001, AX-VOICEOVER-001, AX-COGNITIVE-001 | TEST-AX-002, TEST-AX-003 |
| FLOW-DT-NOTE-001 | The editor preserves text after validation errors, attachments have meaningful names/status, removal scope is explicit, and private content never leaks through a label. | AX-TEXT-001, AX-FOCUS-002, AX-PRIVACY-001 | TEST-AX-002, TEST-AX-006, TEST-AX-010 |
| FLOW-DT-LOG-001 | Grouped occurrences expose every child event, charts have textual data, and correction/removal names one occurrence without implying item deletion. A retained event whose subject is trashed or unavailable exposes its preserved subject snapshot and restore/relink action; restoration never silently renames history. | AX-CHART-001, AX-NAV-001, AX-ACTION-002 | TEST-AX-002, TEST-AX-006 |
| FLOW-DT-PEOPLE-001 | Person references are labeled as private context, not accounts or content credits. Name-only use remains available when Contacts access is denied, and every role has a visible non-drag editor. | AX-PRIVACY-001, AX-ACTION-001, AX-ERROR-001 | TEST-PEOPLE-*, TEST-AX-002 |
| FLOW-DT-PLAYER-001 | Queue, playback, speed, chapter, timer, download, archive, private-feed credential missing, and verified rebind states are independently exposed. Rebind names the existing subscription/history it will retain and a mismatch never appears as success. | AX-PLAYER-001, AX-PLAYER-002, AX-ERROR-001, AX-PRIVACY-001 | TEST-AX-002, TEST-AX-011 |
| FLOW-DT-PLAN-001 | Time semantics, recurrence scope, reminder permission, and derived-release provenance are explicit. | AX-PLAN-001, AX-ERROR-001 | TEST-AX-002 |
| FLOW-DT-IMPORT-TV-001 | Row review collapses to labeled groups at large text and preserves source/proposed values. | AX-IMPORT-001, AX-TEXT-002 | TEST-AX-006, TEST-AX-002 |
| FLOW-DT-IMPORT-001 | Every adapter exposes artifact, parser, row state, decision, staged counts, publication, a defined cancellation outcome from every durable state, compensating rollback progress/conflicts, and resume without requiring a wide table. Before commit Cancel announces no canonical write; after commit it names exact committed scope and the separately confirmed rollback path. | AX-IMPORT-001, AX-ERROR-001 | TEST-AX-002, TEST-AX-006, TEST-AX-009 |
| FLOW-DT-TRAKT-001 | OAuth handoff, merge preview, field conflict, retry, disconnect, second-device relink, and elected-sync-device state are announced. A non-elected device still reports local save success and never suggests its missing token deleted local history. | AX-SYNC-001, AX-ERROR-001 | TEST-AX-002 |
| FLOW-DT-CLOUD-001 | Local success and cloud/provider propagation are separate labels; background status never steals focus. Protected-data-unavailable is a temporary locked-device state and cannot be announced as confirmed empty, signed out, erased, or synced. | AX-SYNC-001, AX-VOICEOVER-002, AX-ERROR-001 | TEST-AX-010 |
| FLOW-DT-BACKUP-001 | Export versus backup, creating/verifying/ready/failed state, destination, declared protection/encryption mode, recovery-point file availability, device-only capability rebind, key-recovery limits, and restore effects are named without implying unresolved protection or an indefinite Creating state is usable recovery. | AX-ACTION-002, AX-ERROR-001 | TEST-AX-002 |
| FLOW-DT-LIST-SEND-001 / FLOW-DT-LIST-IMPORT-001 | Package version, included/excluded fields, item counts, duplicate decisions, independent-copy semantics, and cancel/failure state are spoken and visible. The UI never calls the result shared or synchronized. | AX-IMPORT-001, AX-ERROR-001, AX-PRIVACY-001 | TEST-LIST-PACKAGE-*, TEST-AX-002 |
| FLOW-DT-DELETE-001 | Removal scope, affected count, recovery window, and permanent effects are read before confirmation. | AX-DELETE-001, AX-FOCUS-002 | TEST-AX-002, TEST-AX-003 |
| FLOW-DT-SETTINGS-001 | Preference, permission, optional cosmetic/supporter purchase status, and data-retention consequences are grouped and named; hiding a module is not announced as deletion. | AX-NAV-001, AX-ACTION-002, AX-COGNITIVE-001 | TEST-AX-002, TEST-AX-005 |
| FLOW-DT-SYSTEM-001 | Persisted Spotlight, notification, Siri, Shortcut, URL, and any separately approved widget/App Group entry use the same privacy redaction, entity disambiguation, and mutation confirmation as the app. Lock/index-generation transitions and, when applicable, staged/claimed/expired share states are announced without exposing the payload. AI coverage is conditional on a future `DEC-INTELLIGENCE-001` milestone. | AX-PRIVACY-001, AX-VOICECONTROL-001, AX-NAV-001, AX-ERROR-001 | TEST-AX-003, TEST-AX-010 |

## Privacy and system-surface exposure

| Surface | Allowed by default | Excluded by default | User control and invalidation |
|---|---|---|---|
| Widget, only if separately approved | Title, category, safe artwork, coarse progress, next planned date. | Notes, rating, recommendation person, exact location, conflicts, spoilers. | Privacy mode can redact titles and artwork. Timeline reload follows edit, trash, account change, and privacy-setting change. |
| Spotlight | Only the fields approved for persisted at-rest and locked-device search, plus a stable redacted deep-link identifier. | Notes, ratings, progress, locations, hidden spoilers, provider payloads, and any title/category the selected locked-surface policy redacts. | Per-category index setting and global Clear Index action. Policy, deletion, trash, purge, account, and store-generation changes persist an invalidation generation; stale records are removed/rebuilt before completion is reported. Lock safety never depends on the app receiving a lock callback. |
| Notifications | User-approved reminder or release title and time. | Notes, budget, precise location, ratings, provider conflict details. | Preview level supports full title, generic description, or hidden content. Cancellation and recurrence edits reconcile requests. |
| Lock screen and Now Playing | Podcast show/episode and playback controls when playback is active. | Library notes, Planner data, ratings, recommendation source. | Player privacy setting can use generic audio labels while locked. |
| Siri and App Intents | Requested entity identity and explicit result. | Unrequested notes, history, location, ratings, or full library search results. | Confirmation is required for ambiguous, external, bulk, or destructive writes. |
| Share extension, only if separately approved | Incoming shared content, selected destination, and non-sensitive staged/imported status. | Existing library detail beyond duplicate identity hints, account content, notes, credentials, and raw security-scoped locators. | App Group staging uses an atomic minimal manifest and stable operation ID. The main app claims once; save, cancel, failure, expiry, account mismatch, and crash reconciliation release access and delete only operation-owned bytes. |
| CarPlay | Show/episode, queue, playback, and safe artwork. | Planner, import, conflict, rating, note, and deletion data. | Same redaction preference as lock screen; account change clears cached templates. |
| Export and backup share sheet | Chosen file name, format, size, creation time, protection state, and truthful creating/verifying/ready/failed status. | Raw token, secret, private-feed credential, security-scoped bookmark/capability, or provider cache previews. | Temporary files use data protection and are removed after handoff or expiration. A restored/moved recovery file remains unavailable until explicitly reselected and verified; Creating is never announced as ready. |

AX-PRIVACY-001 applies to both visual and assistive output. Redaction is applied
before composing the accessibility label, App Intent dialog, Spotlight item,
widget timeline, notification content, or CarPlay template.

## Accessibility and platform pre-mortem

| Risk | Failure mode | Early signal | Prevention | Blocking proof |
|---|---|---|---|---|
| **RISK-AX-001** | Custom media cards become one unlabeled element or dozens of duplicate elements. | Accessibility Inspector reports missing descriptions or VoiceOver repeats title/artwork/status. | AX-BASE-001 component contract and semantic component tests. | TEST-AX-001, TEST-AX-002 |
| **RISK-AX-002** | Focus returns to the tab bar or disappears after modal commit, deletion, scene restore, size-class transition, interwindow drop, or iPad column change. | Manual runs require searching from the screen root after each action, or another window steals focus. | Central focus lifecycle, account/store-scoped stable routes, and logical focus fallback per composition. | TEST-AX-009 |
| **RISK-AX-003** | Dense grids, conflicts, and imports clip at accessibility text sizes. | Snapshot or audit reports clipping; actions move off screen. | Reflow model, labeled row groups, no fixed card heights. | TEST-AX-006 |
| **RISK-AX-004** | Reorder, interwindow move/copy, bulk actions, progress, or delete are gesture-only. | Keyboard, Voice Control, or Switch Control cannot complete a primary flow or choose the same validated destination. | AX-ACTION-001, destination-picker parity, and command equivalence. | TEST-AX-005, TEST-AX-004 |
| **RISK-AX-005** | Spoiler text is visually blurred but spoken or indexed. | VoiceOver, Spotlight, or notification exposes a hidden episode title. | Redact at the data projection boundary before rendering labels. | TEST-AX-010 |
| **RISK-AX-006** | Widget, Siri, notification, persisted Spotlight, App Group staging, or lock screen leaks private library detail. | A locked-device test or stale extension/index artifact exposes notes, location, rating, credential, or hidden title. | Redact before persistence; per-surface allowlist plus generation-fenced invalidation/cleanup on privacy, lock-policy, account, and store change. | TEST-AX-010, TEST-PRIVACY-003 |
| **RISK-AX-007** | Player announcements fire every position update and make VoiceOver unusable. | Speech queue never settles during playback. | Announce user actions and meaningful state changes, not periodic time ticks. | TEST-AX-002 |
| **RISK-PLATFORM-001** | iPad compact/regular, Stage Manager, restoration, or multiwindow drag-and-drop is treated as a static desktop layout. | Truncated sidebar, lost draft, duplicated route, stale drop, unreachable inspector, or contradictory focus order. | Width-driven composition, compact hierarchy parity, generation-scoped restoration, stale-drop checks, and a non-drag destination path. | TEST-AX-006, TEST-AX-005 |
| **RISK-CARPLAY-001** | Product promises CarPlay before Player scope or entitlement feasibility is known. | CarPlay appears in release marketing without an approved entitlement and physical test. | Keep CarPlay conditional on DEC-SCOPE-001 and an entitlement spike. | TEST-AX-011 and release gate RG-PLATFORM |
| **RISK-MAC-001** | Shared code reintroduces a Mac target or desktop UI assumptions. | Mac scenes, menu requirements, or AppKit types enter the iOS/iPadOS blueprint. | Enforce DEC-PLATFORM-001 and keep only pure-domain packages portable. | Blueprint review at RG-ARCH |

## Required platform test configurations

The detailed test contracts live in
[08 Test and release strategy](08-test-and-release-strategy.md). Accessibility
evidence must cover:

- iPhone compact portrait and supported landscape behavior;
- iPad compact width, regular full width, half-width multitasking, Stage
  Manager, external keyboard, pointer, and multiple windows where supported;
- light and dark appearance;
- every Dynamic Type size, including the largest accessibility categories;
- English plus a long-string locale and a right-to-left locale;
- VoiceOver on physical iPhone and iPad;
- Voice Control, Switch Control, Assistive Access, and Full Keyboard Access;
- Reduce Motion, Reduce Transparency, Increase Contrast, Differentiate Without
  Color, Bold Text, and Button Shapes;
- offline, initial cloud hydration, conflict, error, empty, loading, partial,
  and large-data states;
- Spotlight, App Intents, notifications, lock screen, and any included/approved
  widget, Share extension, or Now Playing privacy behavior;
- protected data unavailable before first unlock and during locked background
  or an approved extension entry, including persisted Spotlight and any
  approved App Group artifacts;
- scene destruction/restoration, compact-to-regular and regular-to-compact size
  transitions, two-window concurrent edits, and same/cross-window drag and drop;
- CarPlay simulator and physical route/accessory behavior when CarPlay is in
  the approved release.

## Accessibility release gate

The accessibility/platform release gate passes only when:

1. Every included AX requirement maps to at least one automated or manual test
   in 08 and has fresh evidence for the release candidate.
2. XCUIApplication accessibility audits run on every primary screen and
   meaningful empty, loading, error, conflict, and destructive-confirmation
   state. Every reported issue is fixed or reviewed with a written explanation
   proving the report does not represent a user barrier.
3. Every primary flow is completed manually with VoiceOver on physical iPhone
   and iPad.
4. Voice Control, Switch Control, Assistive Access, and Full Keyboard Access
   complete their representative flow matrix without an inaccessible action.
5. Largest Dynamic Type, right-to-left layout, contrast settings, Reduce
   Motion, and Reduce Transparency produce no clipped essential text, hidden
   action, overlapping target, privacy leak, or loss of state meaning.
6. Spotlight, App Intent, notification, and lock-screen projections pass the
   privacy allowlist tests; widget, Share-extension, and Now Playing projections
   join this gate only when separately approved and included.
7. If Player and CarPlay are in the approved release, player interruption and
   CarPlay accessibility tests pass on physical hardware. If they are not in
   that release, no product metadata claims they are available.
8. Future Mac behavior is not presented as implemented, tested, or included in
   the mobile release.
9. Scene restoration/size-transition and interwindow drag-and-drop child cases,
   including keyboard/VoiceOver alternatives and stale/cross-account rejection,
   pass on physical iPad hardware.
10. Protected-data-unavailable and persisted Spotlight lock-policy transition
    pass with no false empty/success state or stale visual/spoken disclosure.
    App Group share-staging cleanup joins this gate only after
    `DEC-SYSTEM-EXTENSIONS-001` approval.

## Unresolved decisions and their gate effect

| Decision | Accessibility/platform effect | Gate rule |
|---|---|---|
| DEC-SCOPE-001 | Resolved: release one contains Library, Enjoying, and Logbook; Player and Planner are post-release modules. | Player/Planner/download/CarPlay tests become mandatory only for a release that includes that module. Tracker notifications still require their own included-scope evidence. |
| DEC-SYNC-001 | Resolved: explicit local canonical store plus `CKSyncEngine`; enabled is the disclosed default selection, but binding and replication wait for acknowledgement and no opt-out. | VoiceOver and Dynamic Type coverage is required for every queued, syncing, synced, paused, unavailable, conflict, quarantine, account-change, repair, and opt-out state before sync ships. |
| DEC-SYSTEM-EXTENSIONS-001 | Unresolved and deferred: no widget, control, Share extension, App Group, or related entitlement is approved. | The base release must prove those targets/entitlements are absent. If approved later, every applicable extension, privacy, crash, and accessibility row becomes blocking. |
| DEC-SYNC-OPTOUT-001 | Resolved: opt-out is device-only; another device keeps its own choice. Disabling sync and deleting cloud data are separate actions. | Settings and assistive labels must name this device, preserve local use, and never imply that opt-out deleted remote data or changed another device. |
| DEC-META-001 | Determines artwork, localization, attribution, spoiler, and catalog-error behavior. | No provider is approved without accessible fallback text and regional identity behavior. |
| DEC-DELETE-001 | Determines recovery-window copy, permanent-delete scope, and stale-system-surface invalidation. | Delete flow cannot be implemented until its spoken and visible scope is unambiguous. |
| DEC-BUSINESS-001 | Resolved: every functional capability is free; only separately approved cosmetic themes or supporter purchases may exist later. | No unavailable-feature/paywall state may exist for a functional or accessibility path. Purchase status may affect only a cosmetic asset or supporter acknowledgement. |
| DEC-INTELLIGENCE-001 | Resolved for current scope: Ask DownTimed and Foundation Models integration are deferred. | AI-specific accessibility coverage is conditional on a future approved milestone; deterministic core flows remain fully accessible without it. |

No item in this document proves that the native foundation satisfies this
matrix. Executable and manual evidence remains required for every claim.
