# Comparator Parity Evidence Ledger

Status: derived research normalization; not canonical product scope,
implementation status, or release evidence.

Reference date: 2026-07-15 (Asia/Dubai)
Legacy research revision: a7dafba947f77e867a902b17a21964a7e7814fc3

## Purpose

This ledger turns comparator research parents into independently testable
user-observable outcomes. It does not copy screenshots, source prose, trade
dress, or implementation details from the frozen legacy archive. Product
requirements remain in the native specification, and implementation parity
requires executable evidence.

## Atomicity and counting contract

An atomic outcome has:

1. one user-observable result;
2. one authority/lifecycle classification;
3. one platform and entitlement boundary, or an explicit unresolved boundary;
4. one independent pass/fail verification result.

If an action, state, platform, entitlement, lifecycle, or failure branch can
pass while a sibling fails, it receives a separate child ID. Child IDs append
a stable letter suffix to the archived parent, such as SOFA-ORG-002-A.

Only accepted, positive, current atomic outcomes may enter a comparator
denominator. Negative evidence, unknowns, contradictions, historical or
removed behavior, screenshots, duplicate descriptions, and test specifications
do not count as positive parity features. A positive comparator outcome is not
implemented merely because it is listed here.

## Provenance

- [Sofa inventory at the frozen revision](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/01-sofa-feature-inventory.md)
- [Sofa flow atlas at the frozen revision](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/02-sofa-flow-atlas.md)
- [Sofa behavioral models at the frozen revision](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/10-sofa-behavioral-pseudocode.md)
- [Frozen 2026-07-13 Sofa iPhone audit manifest](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/evidence/2026-07-13-sofa-ios-audit/README.md)
- [Comparator inventory at the frozen revision](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/12-comparator-feature-inventory.md)
- [Comparator flow atlas at the frozen revision](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/13-comparator-flow-atlas.md)
- [Comparator behavioral models at the frozen revision](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/14-comparator-behavioral-pseudocode.md)
- [Comparator screenshot manifest at the frozen revision](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/evidence/2026-07-12-comparator-audit/README.md)
- [Current native-repository competitor evidence](../Research/Competitor-Audit-2026-07-15/README.md)
- [Current Sofa official-source audit](../Research/Competitor-Audit-2026-07-15/sofa-official-source-audit.md)
- [Current platform workflow recheck](../Research/Competitor-Audit-2026-07-15/platform-parity-recheck/README.md)
- [Native parent mapping](06-parity-gap-matrix.md)
- [Native comparator dispositions](15-comparator-opportunity-matrix.md)

Evidence labels below are citations into those frozen ledgers plus the current
native audit. They are not claims that every branch was exercised live. Where
the 2026-07-15 live audit or current 5.2 release material contradicts an older
row, the newer evidence controls and the contradiction remains visible.
Every live label is platform/version scoped. Mac Catalyst evidence does not
upgrade iPhone rows or establish iPadOS behavior.

## Coverage snapshot

| Layer | Sofa | TV Time | Konsensus |
|---|---:|---:|---:|
| Archived source parents | 219 | 14 | 14 |
| Persisted flow families | 26 | 6 | 6 |
| Parents decomposed in this ledger | 35 | 14 | 14 |
| Derived atomic children | 208 | 137 | 147 |
| Positive children (TV Time/Konsensus provisional) | 198 | 104 | 96 |
| Negative-evidence children | 9 | 10 | 2 |
| Unknown or specification-only children | 0 | 19 | 49 |
| Historical or business-context children | 0 | 4 | 0 |
| Contradicted children | 1 | 0 | 0 |
| Verification-grade DownTimed outcomes | 0 | 0 | 0 |

The 208 Sofa children are a lower-bound decomposition of 35 known bundled
parents. The remaining 184 Sofa parents have not all passed the same atomicity
audit, so this is not a complete Sofa denominator. All fourteen broad TV Time
parents now have a lower-bound atomic decomposition, but its 104 positive rows
remain provisional: most inherit aggregate evidence, several overlap across
parents, and every service-backed outcome becomes historical after July 15,
2026 unless the official shutdown plan changes. All fourteen Konsensus parents
also have a lower-bound atomic decomposition, but its 96 positive rows are
reference-current only: they inherit the archived 2026-07-12 evidence and have
not been refreshed into a current denominator. Neither TV Time nor Konsensus
has a defensible parity denominator yet.

Listy is not included in this atomic coverage snapshot. Its current evidence is
qualitative and platform scoped; it must not be counted as a parity denominator
until separately decomposed.

## Sofa atomic children: shell, organization, tracking, and TV

Classification values:

- positive — eligible current comparator outcome;
- negative — explicit evidence gap or absence; not countable;
- contradicted — sources conflict; not countable.

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class |
|---|---|---|---|---|---|
| SOFA-SHELL-004-A | Settings independently controls Enjoying visibility. | official+live / current | S50, LIVE-IOS | Standard | positive |
| SOFA-SHELL-004-B | Settings independently controls Player visibility. | official+live / current | S50, LIVE-IOS | Standard | positive |
| SOFA-SHELL-004-C | Settings independently controls Planner visibility. | official+live / current | H-PLANNER, LIVE-IOS | Standard | positive |
| SOFA-SHELL-004-D | Lists cannot be hidden through those visibility settings. | official+live / current | LIVE-IOS | Standard | positive |
| SOFA-SHELL-004-E | Logbook cannot be hidden through those visibility settings. | official+live / current | LIVE-IOS | Standard | positive |
| SOFA-SHELL-004-F | Hiding Player presents a warning that podcast synchronization stops. | live / current observed state | LIVE-IOS | Standard | positive |
| SOFA-SHELL-004-G | Hiding Player does not delete stored Player data. | official / current | S50 | Standard | positive |
| SOFA-SHELL-004-H | Hiding Planner does not delete stored Planner data. | official / current | H-PLANNER | Standard | positive |
| SOFA-SHELL-004-I | The completed hidden-Enjoying state and its data-preservation behavior are not established. | unverified / current gap | LIVE-IOS | unresolved | negative |
| SOFA-ORG-002-A | The user can reorder list groups. | official / current | ORG | Standard | positive |
| SOFA-ORG-002-B | The user can collapse and re-expand a group. | official / current | ORG | Standard | positive |
| SOFA-ORG-002-C | The user can reorder lists. | official / current | ORG | Standard | positive |
| SOFA-ORG-002-D | The user can drag a list into another group. | official / current | ORG | Standard | positive |
| SOFA-ORG-002-E | A non-drag action can move a list into another group. | official / current | H-MOVE | Standard | positive |
| SOFA-ORG-008-A | The user can manually reorder items in The Pile. | official / current | S51, IOS26 | Standard | positive |
| SOFA-ORG-008-B | The Pile exposes Data Card configuration. | official / current | S51, IOS26 | customization may be paid | positive |
| SOFA-ORG-008-C | The child-specific Standard/Super boundary for Pile Data Card settings is not established. | unverified / entitlement gap | S51, IOS26 | unresolved | negative |
| SOFA-ORG-021-A | An item context action completes or logs the item. | official / current | H-ITEM-ACTIONS | Standard basic outcome | positive |
| SOFA-ORG-021-B | An item context action starts tracking the item. | official / current | H-ITEM-ACTIONS, TRACK, S52 | two active Standard; unlimited Super | positive |
| SOFA-ORG-021-C | An item context action pins the item. | official / current | H-ITEM-ACTIONS, ORG, PRICE | Super | positive |
| SOFA-ORG-021-D | An item context action adds or opens the item's private note. | official / current | H-ITEM-ACTIONS, H-STICKY, PRICE | Super item Sticky Notes | positive |
| SOFA-ORG-021-E | An item context action copies the item without removing the source placement. | official / current | H-ITEM-ACTIONS | Standard | positive |
| SOFA-ORG-021-F | An item context action moves the item and removes the source placement. | official / current | H-ITEM-ACTIONS | Standard | positive |
| SOFA-ORG-021-G | An item context action records a repeat. | official / current | H-ITEM-ACTIONS, S52 | Standard | positive |
| SOFA-ORG-021-H | An item context action copies an external deep link to the item. | official / current | H-ITEM-ACTIONS, H-URL | Standard | positive |
| SOFA-ORG-021-I | An item context action sends the item to Trash. | official / current | H-ITEM-ACTIONS | no separate gate documented | positive |
| SOFA-ORG-023-A | One operation completes a multi-selection. | official / current | H-BULK | no separate gate documented | positive |
| SOFA-ORG-023-B | One operation moves a multi-selection. | official / current | H-BULK | Standard | positive |
| SOFA-ORG-023-C | One operation copies a multi-selection. | official / current | H-BULK | Standard | positive |
| SOFA-ORG-023-D | One operation pins a multi-selection. | official / current | H-BULK, ORG, PRICE | Super | positive |
| SOFA-ORG-023-E | One operation unpins a multi-selection. | official / current | H-BULK, ORG, PRICE | Super | positive |
| SOFA-ORG-023-F | One operation applies Remove to a multi-selection. | official / current | H-BULK | no separate gate documented | positive |
| SOFA-ORG-023-G | Select All selects every eligible item in the current section. | official / current | H-BULK | no separate gate documented | positive |
| SOFA-ORG-032-A | Manual capture requires a title. | official / current | ORG | Standard | positive |
| SOFA-ORG-032-B | Manual capture optionally accepts a link. | official / current | ORG | Standard | positive |
| SOFA-ORG-032-C | Manual capture optionally accepts category-appropriate metadata. | official / current | ORG | Standard | positive |
| SOFA-ORG-032-D | Manual capture optionally accepts a description. | official / current | ORG | Standard | positive |
| SOFA-ORG-032-E | Manual capture optionally accepts an image. | official / current | ORG | Standard | positive |
| SOFA-ORG-032-F | A web page can enter capture through the system Share Extension. | official / current | ORG | Standard | positive |
| SOFA-ORG-045-A | One global Search surface returns saved-library and online-catalog content. | official+live / current override | S52, LIVE-IOS | Standard | positive |
| SOFA-ORG-045-B | A catalog result exposes an add action. | official+live / current override | S52, LIVE-IOS | Standard | positive |
| SOFA-ORG-045-C | A catalog result opens a detail surface before being added. | official+live / current override | S52, LIVE-IOS | Standard | positive |
| SOFA-ORG-045-D | Catalog add opens an explicit destination chooser. | official+live / current override | S52, LIVE-IOS | Standard | positive |
| SOFA-ORG-045-E | No current result-ordering or ranking contract is established. | unverified / current gap | LIVE-IOS | not applicable | negative |
| SOFA-ORG-045-F | No offline/provider-failure contract establishes a local-first fallback. | unverified / current gap | S52, LIVE-IOS | not applicable | negative |
| SOFA-ORG-053-A | Search/add saves an item to an existing regular list. | official+live / current | REMEMBER, S51, LIVE-IOS | Standard | positive |
| SOFA-ORG-053-B | Search/add saves an item to The Pile. | official+live / current | REMEMBER, S51, LIVE-IOS | Standard | positive |
| SOFA-ORG-053-C | Search/add adds an item directly to Logbook. | official+live / current | REMEMBER, S51, LIVE-IOS | Standard | positive |
| SOFA-ORG-053-D | The live destination chooser offers a New List path. | live / current observed state | LIVE-IOS | Standard | positive |
| SOFA-ORG-053-E | Direct Logbook add accepts a user-selected past date. | official / current | REMEMBER | Standard | positive |
| SOFA-ORG-058-A | With Super, an imported rating becomes a structured custom property. | official / current | H-IMPORT | Super | positive |
| SOFA-ORG-058-B | With Standard, an imported rating is preserved as note text. | official / current | H-IMPORT | Standard | positive |
| SOFA-TRACK-006-A | Check Things Off stores checkpoints with visible names. | official / current | TRACK | two active Standard; unlimited Super | positive |
| SOFA-TRACK-006-B | The user creates multiple sequentially numbered checkpoints in one operation. | official / current | TRACK | two active Standard; unlimited Super | positive |
| SOFA-TRACK-006-C | The user marks an individual checkpoint skipped. | official / current | TRACK | two active Standard; unlimited Super | positive |
| SOFA-TRACK-006-D | Skipping a checkpoint does not corrupt displayed completion percentage. | official / current | TRACK | two active Standard; unlimited Super | positive |
| SOFA-TRACK-009-A | A Shortcut starts tracking an item. | official / current | H-SHORT-TRACK | Mixed; tracking limit applies | positive |
| SOFA-TRACK-009-B | A Shortcut stops an active tracking session. | official / current | H-SHORT-TRACK | Mixed; per-intent gate unresolved | positive |
| SOFA-TRACK-009-C | A Shortcut resumes a stopped tracking session. | official / current | H-SHORT-TRACK | Mixed; per-intent gate unresolved | positive |
| SOFA-TRACK-009-D | A Shortcut finishes an active tracking session. | official / current | H-SHORT-TRACK | Mixed; per-intent gate unresolved | positive |
| SOFA-TRACK-009-E | Shortcuts exposes lifecycle operations for counter tracking. | official / current | H-SHORT-TRACK | Mixed; verb gates unresolved | positive |
| SOFA-TRACK-009-F | Shortcuts exposes lifecycle operations for Quick Log tracking. | official / current | H-SHORT-TRACK | Mixed; verb gates unresolved | positive |
| SOFA-TRACK-009-G | Shortcuts exposes lifecycle operations for journal tracking. | official / current | H-SHORT-TRACK | Mixed; verb gates unresolved | positive |
| SOFA-TRACK-009-H | Shortcuts exposes lifecycle operations for checkpoint tracking. | official / current | H-SHORT-TRACK | Mixed; verb gates unresolved | positive |
| SOFA-TRACK-009-I | Exact counter, log, journal, and checkpoint verbs and transitions are not enumerated. | unverified / granularity gap | H-SHORT-TRACK | unresolved | negative |
| SOFA-TRACK-013-A | An active-tracking card shows cover artwork. | official / current | TRACK | Mixed; card gate unresolved | positive |
| SOFA-TRACK-013-B | An active-tracking card shows current progress. | official / current | TRACK | Mixed; card gate unresolved | positive |
| SOFA-TRACK-013-C | An active-tracking card shows the next trackable unit. | official / current | TRACK | Mixed; card gate unresolved | positive |
| SOFA-TRACK-013-D | An active-tracking card performs its represented completion update. | official / current | TRACK | Mixed; card gate unresolved | positive |
| SOFA-TRACK-013-E | A tracking widget shows cover artwork. | official / current | H-WIDGETS | Mixed; widget gate unresolved | positive |
| SOFA-TRACK-013-F | A tracking widget shows current progress. | official / current | H-WIDGETS | Mixed; widget gate unresolved | positive |
| SOFA-TRACK-013-G | A tracking widget shows the next trackable unit. | official / current | H-WIDGETS | Mixed; widget gate unresolved | positive |
| SOFA-TRACK-013-H | A tracking widget performs its represented completion update. | official / current | H-WIDGETS | Mixed; widget gate unresolved | positive |
| SOFA-TRACK-014-A | Finishing tracking presents a distinct completion acknowledgement. | official / current | H-CELEBRATION, S51 | same tracking entitlement | positive |
| SOFA-TRACK-014-B | The completion summary shows elapsed duration. | official / current | H-CELEBRATION, S51 | same tracking entitlement | positive |
| SOFA-TRACK-014-C | The completion summary shows the tracking start date. | official / current | H-CELEBRATION, S51 | same tracking entitlement | positive |
| SOFA-TRACK-014-D | The completion summary shows the finish date. | official / current | H-CELEBRATION, S51 | same tracking entitlement | positive |
| SOFA-TRACK-014-E | The completion summary shows completion-relevant statistics. | official / current | H-CELEBRATION, S51 | same tracking entitlement | positive |
| SOFA-TRACK-014-F | Finishing tracking publishes the item to Logbook. | official / current | H-CELEBRATION, S51 | same tracking entitlement | positive |
| SOFA-TRACK-014-G | The exact statistic set and formulas are not established. | unverified / granularity gap | H-CELEBRATION, S51 | unresolved | negative |
| SOFA-TRACK-016-A | A custom category can be assigned to an Enjoying group. | official / current | S52 | Mixed; child gate unresolved | positive |
| SOFA-TRACK-016-B | A custom category defines the default checkpoint type for its items. | official / current | S52 | Mixed; child gate unresolved | positive |
| SOFA-TRACK-016-C | Entitlement allocation between group assignment and checkpoint defaults is not established. | unverified / entitlement gap | S52 | unresolved | negative |
| SOFA-TV-018-A | An entitled user has a TV-episode reminder capability. | official+paywalled / current | PRICE, S504 | Super | positive |
| SOFA-TV-018-B | A Shortcut retrieves TV episode records. | official / current | H-SHORT-TRACK | Mixed; action gate unresolved | positive |
| SOFA-TV-018-C | A Shortcut marks the next TV episode watched. | official / current | H-SHORT-TRACK | Mixed; action gate unresolved | positive |
| SOFA-TV-018-D | A Shortcut marks a selected TV episode watched. | official / current | H-SHORT-TRACK | Mixed; action gate unresolved | positive |
| SOFA-TV-018-E | A Shortcut marks a TV season complete. | official / current | H-SHORT-TRACK, S504 | Mixed; action gate unresolved | positive |
| SOFA-TV-018-F | A distinct retrieve-seasons operation and per-operation entitlement cannot be asserted. | unverified / granularity gap | H-SHORT-TRACK, S504 | unresolved | negative |

## Sofa atomic children: Player, Planner, and import

Player and Planner remain outside release one. Their current comparator
outcomes stay traceable so roadmap parity is not silently discarded.

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class |
|---|---|---|---|---|---|
| SOFA-PLAYER-004-A | The integrated podcast player is usable without a paid entitlement. | official / current override | S52 | Standard | positive |
| SOFA-PLAYER-004-B | Podcast chapters are usable without a paid entitlement. | official / current override | S52 | Standard | positive |
| SOFA-PLAYER-004-C | Per-show playback settings are usable without a paid entitlement. | official / current override | S52 | Standard | positive |
| SOFA-PLAYER-004-D | Voice Boost is usable without a paid entitlement. | official / current override | S52 | Standard | positive |
| SOFA-PLAYER-006-A | A chapter supplies artwork shown while that chapter plays. | official / current | S52 | Standard | positive |
| SOFA-PLAYER-006-B | On iOS 26+, chapter boundaries appear as scrubber markers. | official / current | S52 | Standard; iOS 26+ | positive |
| SOFA-PLAYER-006-C | Chapter boundaries can be parsed from episode show notes. | official / current | S52 | Standard | positive |
| SOFA-PLAYER-015-A | Users drag queued episodes into a manual order. | official / current | PLAY, S52 | Standard | positive |
| SOFA-PLAYER-015-B | Users select every Up Next episode for a bulk operation. | official / current | S52 | Standard | positive |
| SOFA-PLAYER-015-C | Swiping a queued episode skips it. | official / current | PLAY, IOS26 | Standard | positive |
| SOFA-PLAYER-015-D | Users download selected queue episodes in one operation. | official / current | PLAY, IOS26 | Standard | positive |
| SOFA-PLAYER-015-E | Users archive selected queue episodes in one operation. | official / current | PLAY, IOS26 | Standard | positive |
| SOFA-PLAYER-015-F | Users mark selected queue episodes played in one operation. | official / current | PLAY, IOS26 | Standard | positive |
| SOFA-PLAYER-025-A | A Home Screen widget displays the Up Next queue. | official / current | PLAY, H-WIDGETS | Standard | positive |
| SOFA-PLAYER-025-B | A Home Screen widget displays the currently playing episode. | official / current | PLAY | Standard | positive |
| SOFA-PLAYER-025-C | Automation opens podcast-filtered Search, optionally with a query. | official / current | H-URL | Standard | positive |
| SOFA-PLAYER-025-D | A Shortcut queues podcast episodes. | official / current | PLAY | Standard | positive |
| SOFA-PLAYER-025-E | A widget or Shortcut opens Up Next or an episode without starting playback. | official / current | H-WIDGETS, H-URL | Standard | positive |
| SOFA-PLAYER-025-F | A widget or Shortcut starts a global queue, list queue, or selected episode. | official / current | PLAY, H-WIDGETS, H-URL | Standard | positive |
| SOFA-PLAN-007-A | An event represents one calendar day. | official / current | H-EVENTS | Standard core | positive |
| SOFA-PLAN-007-B | An event spans a start and end date. | official / current | H-EVENTS | Standard core | positive |
| SOFA-PLAN-007-C | An event stores a location. | official / current | H-EVENTS | Standard core | positive |
| SOFA-PLAN-007-D | An event has an emoji identifier. | official / current | H-EVENTS | Standard core | positive |
| SOFA-PLAN-007-E | An event displays a user-selected cover image. | official / current | H-EVENTS, PLAN | paid advanced planning | positive |
| SOFA-PLAN-007-F | An event displays a live countdown to its start. | official / current | H-EVENTS, PLAN | paid advanced planning | positive |
| SOFA-PLAN-019-A | A task exists independently in Planner. | official / current | H-TASKS | Standard core | positive |
| SOFA-PLAN-019-B | A task belongs to an event while retaining task behavior. | official / current | H-TASKS | Standard core | positive |
| SOFA-PLAN-019-C | A task stores a work-start date. | official / current | H-TASKS, H-PLANNER | Standard core | positive |
| SOFA-PLAN-019-D | A task stores a due date. | official / current | H-TASKS, H-PLANNER | Standard core | positive |
| SOFA-PLAN-019-E | A task stores a priority. | official / current | H-TASKS, H-PLANNER | Standard core | positive |
| SOFA-PLAN-019-F | A task stores a location. | official / current | H-TASKS | Standard core | positive |
| SOFA-PLAN-019-G | A task has one or more relative or custom reminders. | official / current | H-TASKS, H-PLANNER | Super reminders | positive |
| SOFA-PLAN-019-H | A task has file, photo, or document attachments. | official / current | H-TASKS | paid attachments | positive |
| SOFA-PLAN-019-I | A task recurs. | official / current | H-PLANNER | Standard core | positive |
| SOFA-PLAN-020-A | An incomplete dated task appears in Scheduled chronologically. | official / current | H-TASKS | Standard core | positive |
| SOFA-PLAN-020-B | An incomplete undated task appears in Anytime. | official / current | H-TASKS | Standard core | positive |
| SOFA-PLAN-020-C | A finished task appears in Completed. | official / current | H-TASKS | Standard core | positive |
| SOFA-PLAN-020-D | Users hide or reveal completed tasks. | official / current | H-TASKS | Standard core | positive |
| SOFA-PLAN-020-E | A pinned task remains at the top of its task context. | official / current | H-TASKS, PLAN | Mixed; pin gate unresolved | positive |
| SOFA-PLAN-022-A | A note saves with body text as its only required content. | official / current | H-PLAN-NOTES | Standard core | positive |
| SOFA-PLAN-022-B | A note optionally has a date. | official / current | H-PLAN-NOTES, PLAN | Standard core | positive |
| SOFA-PLAN-022-C | A note optionally has a location. | official / current | H-PLAN-NOTES, PLAN | Standard core | positive |
| SOFA-PLAN-022-D | A note optionally contains a photo attachment. | official / current | H-PLAN-NOTES, PLAN | paid attachments | positive |
| SOFA-PLAN-022-E | A note optionally contains a file attachment. | official / current | H-PLAN-NOTES, PLAN | paid attachments | positive |
| SOFA-PLAN-022-F | A note optionally contains a link attachment. | official / current | PLAN | paid attachments | positive |
| SOFA-DATA-011-A | Imported ratings retain value as a structured property when entitled and note text on Standard. | official / current | H-IMPORT | Mixed; explicit paid/Standard branches | positive |
| SOFA-DATA-011-B | Imported tags or shelves preserve each source value in a tags property. | official / current | H-IMPORT | Mixed; Standard fallback undocumented | positive |
| SOFA-DATA-011-C | Imported notes and reviews remain attached to the matched item with basic formatting. | official / current | H-IMPORT, S52 | Mixed; edit/display gate unresolved | positive |
| SOFA-DATA-011-D | Imported custom lists are recreated with source names. | official / current | H-IMPORT, S52 | Standard | positive |
| SOFA-DATA-011-E | Imported episode watch history remains marked at episode level. | official / current | H-IMPORT, S52 | Standard history | positive |
| SOFA-DATA-011-F | Imported rewatches become separate dated Logbook occurrences. | official / current | H-IMPORT, S52 | Standard | positive |
| SOFA-DATA-011-G | Imported rereads become separate dated Logbook occurrences. | official / current | H-IMPORT | Standard | positive |
| SOFA-DATA-013-A | An Excel-style date such as 9-Feb-14 imports as the intended date. | official / current | S521 | Standard | positive |
| SOFA-DATA-013-B | Old finished history imports without flooding Enjoying; older history remains available. | official / current | S521 | Standard import; tracking limits separate | positive |

## Sofa atomic children: widgets and system integrations

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class |
|---|---|---|---|---|---|
| SOFA-SYS-001-A | A configurable List widget displays one selected list. | official / current | H-WIDGETS | Standard source; widget gate unstated | positive |
| SOFA-SYS-001-B | A Pinned Items widget displays pinned items. | official / current | H-WIDGETS | underlying pin is paid | positive |
| SOFA-SYS-001-C | An Enjoying widget displays tracked items by recent activity. | official / current | H-WIDGETS | Mixed; tracking limits apply | positive |
| SOFA-SYS-001-D | A Single Enjoying widget displays one tracked item and progress. | official / current | H-WIDGETS | Mixed; tracking limits apply | positive |
| SOFA-SYS-001-E | An Up Next widget displays the podcast queue. | official / current | H-WIDGETS | Standard | positive |
| SOFA-SYS-001-F | An Event widget displays upcoming events and countdowns. | official / current | H-WIDGETS | Mixed; event/countdown gates apply | positive |
| SOFA-SYS-001-G | A Single Event widget displays one event and its countdown. | official / current | H-WIDGETS | Mixed; event/countdown gates apply | positive |
| SOFA-SYS-002-A | Every documented Home Screen widget family has a small variant. | official / current | H-WIDGETS | Mixed by family | positive |
| SOFA-SYS-002-B | Every documented Home Screen widget family has a medium variant. | official / current | H-WIDGETS | Mixed by family | positive |
| SOFA-SYS-002-C | List, Pinned, Enjoying, Single Enjoying, Up Next, and Event have large variants. | official / current | H-WIDGETS | Mixed by family | positive |
| SOFA-SYS-002-D | A Single Event widget has a large variant. | official / contradicted | H-WIDGETS | Mixed | contradicted |
| SOFA-SYS-002-E | List and Pinned Items have extra-large iPad variants. | official / current | H-WIDGETS | Mixed; iPad only | positive |
| SOFA-SYS-003-A | A TV or book widget shows percentage progress. | official / current | H-WIDGETS | Mixed; tracking limits apply | positive |
| SOFA-SYS-003-B | A game or music journal/quick-log widget shows a count badge. | official / current | H-WIDGETS | Mixed; tracking limits apply | positive |
| SOFA-SYS-003-C | A current TV-show widget displays Caught Up. | official / current | H-WIDGETS | Mixed; TV tracking limits apply | positive |
| SOFA-SYS-003-D | A show with new content displays a sparkle and new-episode count. | official / current | H-WIDGETS | Mixed; TV tracking limits apply | positive |
| SOFA-SYS-004-A | Tapping a widget list item opens item detail. | official / current | H-WIDGETS | Standard source | positive |
| SOFA-SYS-004-B | Tapping a widget tracked item opens progress. | official / current | H-WIDGETS | Mixed; tracking limits apply | positive |
| SOFA-SYS-004-C | Tapping a widget podcast episode opens the player. | official / current | H-WIDGETS | Standard | positive |
| SOFA-SYS-004-D | Tapping a widget event opens event detail. | official / current | H-WIDGETS | Mixed; event gate applies | positive |
| SOFA-SYS-005-A | Pinned Items has a circular Lock Screen presentation. | official / current | H-LOCK | underlying pin is paid | positive |
| SOFA-SYS-005-B | Pinned Items has a rectangular Lock Screen presentation. | official / current | H-LOCK | underlying pin is paid | positive |
| SOFA-SYS-005-C | Up Next has a circular Lock Screen presentation. | official / current | H-LOCK | Standard | positive |
| SOFA-SYS-005-D | Up Next has a rectangular Lock Screen presentation. | official / current | H-LOCK | Standard | positive |
| SOFA-SYS-005-E | Enjoying has a rectangular Lock Screen presentation. | official / current | H-LOCK | Mixed; tracking limits apply | positive |
| SOFA-SYS-005-F | Single Enjoying has a circular Lock Screen presentation. | official / current | H-LOCK | Mixed; tracking limits apply | positive |
| SOFA-SYS-005-G | Single Enjoying has a rectangular Lock Screen presentation. | official / current | H-LOCK | Mixed; tracking limits apply | positive |
| SOFA-SYS-005-H | Single Enjoying has an inline Lock Screen presentation. | official / current | H-LOCK | Mixed; tracking limits apply | positive |
| SOFA-SYS-005-I | Single Event has a circular Lock Screen presentation. | official / current | H-LOCK | Mixed; event gate applies | positive |
| SOFA-SYS-005-J | Single Event has a rectangular Lock Screen presentation. | official / current | H-LOCK | Mixed; event gate applies | positive |
| SOFA-SYS-005-K | Single Event has an inline Lock Screen presentation. | official / current | H-LOCK | Mixed; event gate applies | positive |
| SOFA-SYS-007-A | Shortcuts exposes actions over lists. | official / current | S50, H-SHORT | Mixed where gated state is touched | positive |
| SOFA-SYS-007-B | Shortcuts exposes actions over list items. | official / current | S50, H-SHORT | Mixed where gated state is touched | positive |
| SOFA-SYS-007-C | Shortcuts exposes actions over Logbook items. | official / current | S50, H-SHORT | Standard core | positive |
| SOFA-SYS-007-D | Shortcuts exposes actions over Planner events, tasks, and notes. | official / current | S50, H-SHORT | Mixed; Planner gates apply | positive |
| SOFA-SYS-007-E | Shortcuts exposes progress and tracking lifecycle actions. | official / current | S50, H-SHORT | Mixed; tracking limits apply | positive |
| SOFA-SYS-007-F | Shortcuts exposes catalog-search actions. | official / current | S50, H-SHORT | Standard | positive |
| SOFA-SYS-007-G | Shortcuts exposes Ingredient-value actions. | official / current | S50, H-SHORT | Super | positive |
| SOFA-SYS-009-A | Shortcuts passes and returns a typed List value. | official / current | H-SHORT-DATA | Standard type | positive |
| SOFA-SYS-009-B | Shortcuts passes and returns a typed List Item value. | official / current | H-SHORT-DATA | Standard type; some properties gated | positive |
| SOFA-SYS-009-C | Shortcuts passes and returns a typed Logbook Item value. | official / current | H-SHORT-DATA | Standard type | positive |
| SOFA-SYS-009-D | Shortcuts passes and returns a typed Event value. | official / current | H-SHORT-DATA | Standard core | positive |
| SOFA-SYS-009-E | Shortcuts passes and returns a typed Task value. | official / current | H-SHORT-DATA | Standard core | positive |
| SOFA-SYS-009-F | Shortcuts passes and returns a typed Note value. | official / current | H-SHORT-DATA | Standard core | positive |
| SOFA-SYS-009-G | Shortcuts passes and returns a typed Episode value. | official / current | H-SHORT-DATA | Mixed; tracking state may be gated | positive |
| SOFA-SYS-009-H | Shortcuts passes and returns a typed Checkpoint value. | official / current | H-SHORT-DATA | Mixed; tracking limits apply | positive |
| SOFA-SYS-009-I | Shortcuts passes and returns a typed Search Result value. | official / current | H-SHORT-DATA | Standard | positive |
| SOFA-SYS-009-J | Shortcuts passes and returns a typed Tracked Item value. | official / current | H-SHORT-DATA | Mixed; tracking limits apply | positive |
| SOFA-SYS-010-A | Siri opens a specific item from the library. | official / current | H-SIRI | Standard source | positive |
| SOFA-SYS-010-B | Siri opens and starts the global or list-specific Up Next queue. | official / current | H-SIRI | Standard | positive |
| SOFA-SYS-010-C | Siri prompts for or executes content search. | official / current | H-SIRI | Standard | positive |
| SOFA-SYS-010-D | Siri creates a manual item. | official / current | H-SIRI | Standard | positive |
| SOFA-SYS-010-E | Siri creates a list. | official / current | H-SIRI | Standard | positive |
| SOFA-SYS-010-F | Siri adds an item to Logbook. | official / current | H-SIRI | Standard | positive |
| SOFA-SYS-010-G | Siri reports currently tracked items. | official / current | H-SIRI | Mixed; tracking limits apply | positive |
| SOFA-SYS-010-H | Siri marks the next unwatched episode generally or for a named show. | official / current | H-SIRI | Mixed; TV tracking limits apply | positive |
| SOFA-SYS-011-A | Sofa Siri phrases can be invoked through Apple Watch. | official / current | H-SIRI | compatible Watch and Siri required | positive |
| SOFA-SYS-011-B | Sofa Siri phrases can be invoked through HomePod. | official / current | H-SIRI | compatible HomePod and Siri required | positive |
| SOFA-SYS-011-C | Sofa Siri phrases can be invoked through CarPlay. | official / current | H-SIRI | compatible CarPlay and Siri required | positive |
| SOFA-SYS-011-D | Sofa Siri phrases can be invoked through AirPods. | official / current | H-SIRI | compatible AirPods and Siri required | positive |
| SOFA-SYS-011-E | No standalone watchOS Sofa app is documented; Watch evidence proves Siri invocation only. | current absence snapshot | H-SIRI, APP | no watchOS client | negative |
| SOFA-SYS-018-A | On iOS 26, Sofa adopts the platform's Liquid Glass treatment. | official / current | IOS26 | iOS 26+ platform presentation | positive |
| SOFA-SYS-018-B | Users manually order entries in regular lists and The Pile. | official / current | IOS26 | Mixed; customization gate unresolved | positive |
| SOFA-SYS-018-C | Voice Boost improves speech clarity and reduces background noise. | official / current | IOS26 | Standard after 5.2 override | positive |
| SOFA-SYS-018-D | Trim Silence skips silent portions during playback. | official / current | IOS26 | Standard | positive |

## Unresolved Sofa decomposition limits

- SOFA-SHELL-004 does not establish the completed hidden-Enjoying state or
  Enjoying-data preservation.
- SOFA-ORG-008, SOFA-TRACK-013, SOFA-TRACK-016, SOFA-PLAN-020,
  SOFA-SYS-001, and SOFA-SYS-005 do not isolate every child entitlement.
- SOFA-ORG-032 leaves category-appropriate metadata as an unenumerated bucket.
- SOFA-ORG-045 does not establish ranking or offline/provider-failure behavior.
- SOFA-TRACK-009 does not enumerate every verb and state transition.
- SOFA-TRACK-014 does not enumerate the statistic set or formulas.
- SOFA-TV-018 does not establish reminder delivery detail, every Shortcut gate,
  or a distinct retrieve-seasons operation.
- SOFA-PLAYER-015 names swipe-to-skip but not a complete generic swipe-action
  set.
- SOFA-SYS-002 has a direct internal contradiction about the Single Event large
  widget.
- SOFA-DATA-011 does not fully document Standard tag/note fallback behavior.
- SOFA-SYS-007's “40+” marketing count is not an atomic outcome.
- SOFA-SYS-018-A is platform-adaptation evidence, not permission to reproduce
  Sofa trade dress.

## TV Time atomic evidence children

This is a lower-bound decomposition of the fourteen frozen TV Time parents.
The 137 rows comprise 104 provisional positives, 10 negatives, 19 unknown or
specification-only branches, four historical/business-context rows, and no
contradictions. A provisional positive means only that the referenced source
supports the statement; it is not denominator-ready without child-level
provenance, cross-parent de-duplication, and current-device verification.

Evidence and admission keys:

- `C12`, `C13`, and `C14` refer to the frozen comparator inventory, flow atlas,
  and behavioral model listed in Provenance.
- `M01` through `M04` refer to the TV Time images in the frozen screenshot
  manifest. `M03` is explicitly rejected as compact-layout evidence.
- `O1` is the current first-party [TV Time shutdown notice](https://whipmedia.freshdesk.com/support/solutions/articles/68000029988);
  `O2` is its linked [GDPR self-service export endpoint](https://gdpr.tvtime.com/gdpr/self-service),
  both refreshed on 2026-07-13 without authenticating.
- `observed` means directly visible in an accepted capture; `official` means
  directly stated on a current first-party surface; `aggregate` means the
  frozen research asserts official/live support but attaches no atomic raw
  source; `inferred` means a synthesis rather than a direct observation; and
  `spec-only` means a behavioral model or DownTimed safety rule, not comparator
  evidence.
- `observed 2026-07-12 -> terminal` means the child was visible in the captured
  Mac-hosted iOS window and is subject to the service-wide July 15 deadline.
  `deadline-bound` means officially available only through July 15;
  `post-deadline` means an announced state after July 15; and `unresolved`
  means the audit cannot establish availability.

Common limitations used below:

- `L1`: no child-level raw first-party page or screenshot;
- `L2`: Mac-hosted iOS window at the exact captured size only;
- `L3`: the terminal service deadline applies;
- `L4`: no comment, follow, share, or group post was submitted;
- `L5`: specification-only and excluded from comparator counts;
- `L6`: overlaps another parent and must be de-duplicated;
- `L7`: login-dependent workflow was not exercised;
- `L8`: exact failure, entitlement, or persistence semantics remain unknown;
- `L9`: scheduled future state, not yet observed;
- `L10`: a visible debug affordance does not prove a vulnerability.

### TVTIME-IDENTITY-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-IDENTITY-001-A | A person can sign in to the account-backed service. | aggregate+official / deadline-bound | C12; C13 Account step 1; O2 | account required; deadline-bound | positive | medium | L1, L3, L7 |
| TVTIME-IDENTITY-001-B | Profile is an independently reachable surface. | aggregate / deadline-bound | C12; C13 Account step 2 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-IDENTITY-001-C | Profile displays a following count. | aggregate / deadline-bound | C13 Account step 2 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-IDENTITY-001-D | Profile displays a follower count. | aggregate / deadline-bound | C13 Account step 2 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-IDENTITY-001-E | Profile displays a comment count. | aggregate / deadline-bound | C13 Account step 2 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-IDENTITY-001-F | Profile displays viewing statistics. | aggregate / deadline-bound | C13 Account step 2 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-IDENTITY-001-G | Settings is an independently reachable surface. | aggregate / deadline-bound | C12; C13 Account step 3 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-IDENTITY-001-H | Settings displays account identity. | aggregate / deadline-bound | C13 Account step 3 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-IDENTITY-001-I | Settings displays subscription state or controls. | aggregate / deadline-bound | C13 Account step 3 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3, L8 |
| TVTIME-IDENTITY-001-J | Settings displays linked-network controls. | aggregate / deadline-bound | C13 Account step 3 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3, L8 |
| TVTIME-IDENTITY-001-K | Settings displays privacy controls. | aggregate / deadline-bound | C13 Account step 3 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3, L8 |
| TVTIME-IDENTITY-001-L | An authenticated account exposes personal viewing history. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |

### TVTIME-LIBRARY-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-LIBRARY-001-A | The account library includes shows. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-LIBRARY-001-B | The account library includes movies. | aggregate+observed / deadline-bound | C12; M01/M02 bottom tab | account required; observed 2026-07-12 -> terminal | positive | medium-high | L2, L3 |
| TVTIME-LIBRARY-001-C | The account library includes anime. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-LIBRARY-001-D | The library exposes watch lists. | aggregate+observed / deadline-bound | C12; C13 Track; M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-LIBRARY-001-E | The library exposes viewing history. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-LIBRARY-001-F | Shows opens directly onto a Watch List view. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-LIBRARY-001-G | The Watch List exposes a Haven't Started grouping or status. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3; filter semantics untested |
| TVTIME-LIBRARY-001-H | The Watch List exposes a Browse All Shows action. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3; action not followed |

### TVTIME-TRACK-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-TRACK-001-A | A next episode can be marked watched from its row. | observed+aggregate / deadline-bound | M01/M02 check control; C13 Track step 4 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3; mutation receipt not captured |
| TVTIME-TRACK-001-B | A movie or title can be marked watched. | aggregate / deadline-bound | C12; C13 Track step 4 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-TRACK-001-C | A tracked item can be rated. | aggregate / deadline-bound | C12; C13 Track step 4 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3; scale unknown |
| TVTIME-TRACK-001-D | A person can choose an emotion reaction. | aggregate / deadline-bound | C13 Track step 4 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-TRACK-001-E | A person can choose a character reaction. | aggregate / deadline-bound | C13 Track step 4 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-TRACK-001-F | A person can leave a comment on tracked content. | aggregate / deadline-bound | C12; C13 Track step 4 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3, L4 |
| TVTIME-TRACK-001-G | Accepted tracking changes update viewing statistics. | aggregate / deadline-bound | C13 Track step 5 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3; causality untested |
| TVTIME-TRACK-001-H | Accepted tracking changes update badges. | aggregate / deadline-bound | C13 Track step 5 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3; causality untested |
| TVTIME-TRACK-001-I | Accepted tracking changes influence future recommendations. | aggregate / deadline-bound | C13 Track step 5 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3; algorithm unknown |
| TVTIME-TRACK-001-J | Cancelling a tracking proposal leaves the item unchanged. | spec-only | C14 tvTimeTrack | specification only | unknown | none | L5; no comparator cancel test |

### TVTIME-DISCOVER-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-DISCOVER-001-A | Explore is a bottom-level destination. | observed / deadline-bound | M01/M02/M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-DISCOVER-001-B | Explore exposes search. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3; search not executed |
| TVTIME-DISCOVER-001-C | Explore exposes Feed. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-DISCOVER-001-D | Explore exposes Discover. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-DISCOVER-001-E | Explore exposes Groups. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-DISCOVER-001-F | Explore exposes Activity. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-DISCOVER-001-G | Explore can display group discovery cards. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3, L6 |
| TVTIME-DISCOVER-001-H | Discovery can search or browse shows. | aggregate / deadline-bound | C13 Discover step 3 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-DISCOVER-001-I | Discovery can search or browse movies. | aggregate / deadline-bound | C13 Discover step 3 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-DISCOVER-001-J | Discovery can search or browse anime. | aggregate / deadline-bound | C13 Discover step 3 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-DISCOVER-001-K | Discovery can browse genres. | aggregate / deadline-bound | C13 Discover step 3 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-DISCOVER-001-L | Discovery can browse trends. | aggregate / deadline-bound | C13 Discover step 3 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-DISCOVER-001-M | Selecting a discovery result opens its candidate or detail surface. | aggregate / deadline-bound | C13 Discover step 4; C14 Discover | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-DISCOVER-001-N | A discovery candidate can be added to tracking or a watch list. | aggregate / deadline-bound | C13 Discover step 4 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3; destination semantics unknown |
| TVTIME-DISCOVER-001-O | Community content has a spoiler-aware reveal policy. | aggregate / deadline-bound | C13 Discover step 5 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3; exact policy and defaults unknown |

### TVTIME-LISTS-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-LISTS-001-A | A person can create a custom list. | aggregate / deadline-bound | C13 Organize step 1 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-LISTS-001-B | A person can open an existing custom list. | aggregate / deadline-bound | C13 Organize step 1 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-LISTS-001-C | Titles can be added to a custom list. | aggregate / deadline-bound | C13 Organize step 2 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-LISTS-001-D | A custom list can use customized posters. | aggregate / deadline-bound | C13 Organize step 2 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3; scope unknown |
| TVTIME-LISTS-001-E | Profile statistics can be reviewed as an organization surface. | aggregate / deadline-bound | C12; C13 Organize step 3 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3, L6 |
| TVTIME-LISTS-001-F | Profile favorites can be reviewed. | aggregate / deadline-bound | C13 Organize step 3 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-LISTS-001-G | Earned badges can be reviewed. | aggregate / deadline-bound | C13 Organize step 3 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3, L6 |
| TVTIME-LISTS-001-H | TV Time provides widgets. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3; sizes, content, configuration, and cadence unknown |

### TVTIME-RELEASES-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-RELEASES-001-A | The Shows surface exposes an Upcoming segment. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3; empty and content states untested |
| TVTIME-RELEASES-001-B | Upcoming projects future episodes. | aggregate / deadline-bound | C12; C13 Track | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-RELEASES-001-C | Upcoming projects future titles or movies. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-RELEASES-001-D | Release information includes availability-style projections. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3; provider and region semantics unknown |
| TVTIME-RELEASES-001-E | Release information includes reminder-style projections. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | low | L1, L3; notification delivery not evidenced |

### TVTIME-METADATA-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-METADATA-001-A | Catalogue detail exists for a show. | aggregate / deadline-bound | C12; C13 Discover | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-METADATA-001-B | Catalogue detail exists for a movie. | aggregate / deadline-bound | C12; C13 Discover | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-METADATA-001-C | Catalogue detail exists for anime. | aggregate / deadline-bound | C12; C13 Discover | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-METADATA-001-D | Catalogue detail exists for a season. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-METADATA-001-E | Catalogue detail exists for an episode. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-METADATA-001-F | Catalogue detail exists for a person. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3 |
| TVTIME-METADATA-001-G | Catalogue detail can display community reactions. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3, L6 |
| TVTIME-METADATA-001-H | A Watch List row displays poster artwork. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-METADATA-001-I | A Watch List row displays its show title. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-METADATA-001-J | A Watch List row displays a season number. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-METADATA-001-K | A Watch List row displays an episode number. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-METADATA-001-L | A Watch List row displays the episode title. | observed / deadline-bound | M01/M02 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |

### TVTIME-SOCIAL-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-SOCIAL-001-A | A person can view a community feed. | aggregate+observed-navigation / deadline-bound | C12; M04 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L2, L3 |
| TVTIME-SOCIAL-001-B | A person can view public activity. | aggregate+observed-navigation / deadline-bound | C12; M04 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L2, L3 |
| TVTIME-SOCIAL-001-C | A person can browse a group directory. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3, L6 |
| TVTIME-SOCIAL-001-D | A group card displays the group name. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-SOCIAL-001-E | A group card displays its member count. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-SOCIAL-001-F | A group card displays its topic count. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-SOCIAL-001-G | A group card displays descriptive or trending copy. | observed / deadline-bound | M04 | account required; observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-SOCIAL-001-H | A person can comment on content. | aggregate / deadline-bound | C12; C13 Organize | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3, L4 |
| TVTIME-SOCIAL-001-I | A person can follow another account. | aggregate / deadline-bound | C12; C14 Organize | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3, L4 |
| TVTIME-SOCIAL-001-J | The social surface includes memes. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium-low | L1, L3 |
| TVTIME-SOCIAL-001-K | The social surface includes reactions. | aggregate / deadline-bound | C12 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3, L6 |
| TVTIME-SOCIAL-001-L | A person can participate in a group or comment thread. | aggregate / deadline-bound | C13 Organize step 4 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3, L4 |
| TVTIME-SOCIAL-001-M | A custom list can be shared. | aggregate / deadline-bound | C13 Organize step 4 | account required; observed 2026-07-12 -> terminal | positive | medium | L1, L3, L4 |
| TVTIME-SOCIAL-001-N | A representational social submission requires immediate explicit invocation. | spec-only | C13 Organize step 5; C14 Organize | specification only | unknown | none | L5; safety requirement, not observed behavior |
| TVTIME-SOCIAL-001-O | Cancelling an organization or social draft publishes nothing. | spec-only | C13 Organize step 6; C14 Organize | specification only | unknown | none | L5; no cancel test |

### TVTIME-IMPORT-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-IMPORT-001-A | The reviewed paths did not establish a general first-party inbound migration surface. | aggregate audit result | C12; C13 Portability step 6 | unresolved | unknown | high as a gap; none for absence | Absence is explicitly not proven; do not count as a negative feature |

### TVTIME-EXPORT-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-EXPORT-001-A | A self-service personal-data export endpoint exists. | official / deadline-bound | O1; O2 | account required; deadline-bound | positive | high | L3, L7 |
| TVTIME-EXPORT-001-B | The export endpoint accepts TV Time credentials. | official / deadline-bound | O1; O2 | account required; deadline-bound | positive | high | L3, L7 |
| TVTIME-EXPORT-001-C | An authenticated person can request personal data. | official / deadline-bound | O2 | account required; deadline-bound | positive | high | L3, L7 |
| TVTIME-EXPORT-001-D | Export preparation may take several minutes depending on tracked volume. | official / deadline-bound | O1 | account required; deadline-bound | positive | high | L3; no measured duration |
| TVTIME-EXPORT-001-E | A prepared copy can be downloaded before deletion. | official / deadline-bound | O1 | account required; deadline-bound | positive | high | L3, L7; no archive inspected |
| TVTIME-EXPORT-001-F | A forgotten password can be reset before export. | official / deadline-bound | O1; O2 | account required; deadline-bound | positive | high | L3; email delivery untested |
| TVTIME-EXPORT-001-G | The export page offers reset-email handling for Facebook or Google users without a password. | official / deadline-bound | O2 | account required; deadline-bound | positive | high | L3; delivery untested |
| TVTIME-EXPORT-001-H | Export must be completed before the shutdown and deletion deadline. | official / terminal | O1 | account required; deadline-bound | positive | high | Exact cutoff time and timezone absent |
| TVTIME-EXPORT-001-I | A support form is available for account or export help before the deadline. | official / deadline-bound | O1 | deadline-bound | positive | high | Response time and resolution untested |
| TVTIME-EXPORT-001-J | Preparation shows progress without falsely claiming completion. | spec-only | C14 Rescue Export | specification only | unknown | none | L5; O2 only showed Checking status while signed out |
| TVTIME-EXPORT-001-K | A failed export request returns a safe failure reason. | spec-only | C14 Rescue Export | specification only | unknown | none | L5; failure never exercised |
| TVTIME-EXPORT-001-L | The downloaded archive is verified before migration. | spec-only DownTimed recommendation | C13 Portability steps 4-5; C14 | specification only | unknown | none | L5; not a TV Time capability |
| TVTIME-EXPORT-001-M | The public export page visibly exposes a development JWT paste and use-token affordance. | official / current web observation | O2 | current deadline-bound web surface | negative | high | L10; no token was entered and no vulnerability is inferred |

### TVTIME-SYNC-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-SYNC-001-A | Personal state appears to be account and service-backed across devices. | inferred from aggregate / deadline-bound | C12 | unresolved and terminal | unknown | low | No two-device test; service dependence is an architectural inference |
| TVTIME-SYNC-001-B | Offline write behavior is undocumented. | documented gap | C13 Track step 6 | unresolved | unknown | high as a gap | No queued-write or recovery test |
| TVTIME-SYNC-001-C | Sync-conflict resolution is undocumented. | documented gap | C13 Track step 6 | unresolved | unknown | high as a gap | No simultaneous-edit test |
| TVTIME-SYNC-001-D | No live external synchronization contract was reviewed. | documented gap | C13 Portability step 6 | unresolved | unknown | high as a gap | Does not prove no connector exists |
| TVTIME-SYNC-001-E | No standalone local canonical authority was evidenced. | inferred documented gap | C12 | unresolved | unknown | medium as a gap | Does not prove implementation architecture |

### TVTIME-BUSINESS-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-BUSINESS-001-A | TV Time operated as a free app and service. | official / ending lifecycle | O1 | available through 2026-07-15 | historical | high | Business context, not a parity feature |
| TVTIME-BUSINESS-001-B | The operator declared continued free operation unsustainable. | official / decision context | O1 | historical context | historical | high | Business rationale, not independently audited |
| TVTIME-BUSINESS-001-C | The operator declared demand for a paid app insufficient. | official / decision context | O1 | historical context | historical | high | Business rationale, not independently audited |
| TVTIME-BUSINESS-001-D | The operator decided to discontinue TV Time. | official / terminal | O1 | deadline-bound -> post-deadline | negative | high | L9 |
| TVTIME-BUSINESS-001-E | The service is officially scheduled to remain available through July 15, 2026. | official / ending lifecycle | O1 | deadline-bound | historical | high | Feature-level availability was not retested |
| TVTIME-BUSINESS-001-F | The service is scheduled to end after July 15. | official / terminal | O1 | post-deadline | negative | high | L9 |
| TVTIME-BUSINESS-001-G | The iOS app is scheduled for App Store removal. | official / terminal | O1 | post-deadline | negative | high | L9; removal timing within the day unknown |
| TVTIME-BUSINESS-001-H | The Android app is scheduled for Google Play removal. | official / terminal | O1 | post-deadline | negative | high | L9 |
| TVTIME-BUSINESS-001-I | The TV Time website is scheduled to become unavailable. | official / terminal | O1 | post-deadline | negative | high | L9 |
| TVTIME-BUSINESS-001-J | The service is scheduled to become inaccessible. | official / terminal | O1 | post-deadline | negative | high | L9; no post-cutoff observation yet |

### TVTIME-PRIVACY-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-PRIVACY-001-A | All personal TV Time account data is scheduled for deletion after July 15. | official / terminal | O1 | post-deadline | negative | high | L9; exact deletion completion time unknown |
| TVTIME-PRIVACY-001-B | Consumer data collected through TV Time will not continue to be used commercially after shutdown. | official / post-shutdown commitment | O1 | post-deadline | positive | high | Enforcement and runtime evidence unavailable |
| TVTIME-PRIVACY-001-C | Aggregated non-personal information may be retained for internal business purposes. | official / retention disclosure | O1 | post-deadline | positive | high | Aggregation threshold unspecified |
| TVTIME-PRIVACY-001-D | Aggregated non-personal information may be retained for legal purposes. | official / retention disclosure | O1 | post-deadline | positive | high | Scope and retention duration unspecified |
| TVTIME-PRIVACY-001-E | Aggregated non-personal information may be retained for regulatory purposes. | official / retention disclosure | O1 | post-deadline | positive | high | Scope and retention duration unspecified |
| TVTIME-PRIVACY-001-F | A person can request a copy before personal data is deleted. | official / deadline-bound | O1; O2 | account required; deadline-bound | positive | high | L6, L7; same outcome as Export A-E |
| TVTIME-PRIVACY-001-G | Export schema, completeness, and fidelity are undocumented in the reviewed source. | documented gap | O1; O2 | unresolved | unknown | high as a gap | No archive downloaded |
| TVTIME-PRIVACY-001-H | The exact deletion cutover time and timezone are undocumented. | documented gap | O1 | unresolved | unknown | high as a gap | Do not translate the date into midnight semantics |
| TVTIME-PRIVACY-001-I | The notice does not establish third-party processor or backup-retention behavior. | documented gap | O1 | unresolved | unknown | medium as a gap | Requires broader policy and runtime audit |

### TVTIME-PLATFORM-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| TVTIME-PLATFORM-001-A | The archived research identifies the product as an iPhone and iPad app. | aggregate / deadline-bound | C12 | deadline-bound | positive | medium | No directly linked App Store page in the frozen source ledger |
| TVTIME-PLATFORM-001-B | The bottom bar exposes Shows. | observed / deadline-bound | M01/M02/M04 | observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-PLATFORM-001-C | The bottom bar exposes Movies. | observed / deadline-bound | M01/M02 | observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-PLATFORM-001-D | The bottom bar exposes Explore. | observed / deadline-bound | M01/M02/M04 | observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-PLATFORM-001-E | The bottom bar exposes Profile. | observed / deadline-bound | M01/M02/M04 | observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-PLATFORM-001-F | The four-item tab structure remains at 768x1049 portrait. | observed / captured layout | M01 | observed 2026-07-12 -> terminal | positive | high | L2, L3; this is iPad-class, not iPhone proof |
| TVTIME-PLATFORM-001-G | The four-item tab structure remains at 998x768 landscape. | observed / captured layout | M02 | observed 2026-07-12 -> terminal | positive | high | L2, L3 |
| TVTIME-PLATFORM-001-H | Watch-list density changes between the two observed dimensions. | observed comparison+aggregate | M01/M02; C13 Adaptive step 3 | observed 2026-07-12 -> terminal | positive | medium | L2, L3; no quantitative density contract |
| TVTIME-PLATFORM-001-I | No persistent iPad sidebar appears at either accepted size. | observed negative / captured layout | M01/M02 | observed 2026-07-12 -> terminal | negative | high | Only these two Mac-hosted sizes are covered |
| TVTIME-PLATFORM-001-J | True iPhone-width behavior is untested. | manifest gap | M01/M03; C13 Adaptive step 5 | unresolved | unknown | high as a gap | M03 remains iPad-class |
| TVTIME-PLATFORM-001-K | Physical-iPad behavior is untested. | manifest gap | M01/M02; C13 Adaptive step 6 | unresolved | unknown | high as a gap | No split-screen, Stage Manager, pointer, or keyboard proof |
| TVTIME-PLATFORM-001-L | Selection is preserved across orientation. | spec-only | C13 Adaptive step 4 | specification only | unknown | none | L5; no rotation test |
| TVTIME-PLATFORM-001-M | Tracking state is preserved across orientation. | spec-only | C13 Adaptive step 4 | specification only | unknown | none | L5; no rotation or mutation test |
| TVTIME-PLATFORM-001-N | The 768x1052 compact capture cannot be admitted as iPhone evidence. | observed negative / rejected probe | M03 and manifest rejection | observed 2026-07-12 only | negative | high | Filename intent does not change the actual form factor |

### TV Time normalization findings

1. The 104 positive rows are provisional statements, not a parity denominator.
   Child-level provenance is missing for most aggregate rows, and Groups,
   statistics, reactions, and export include cross-parent aliases that must be
   de-duplicated.
2. The only accepted raw app evidence consists of two Watch List layouts and
   one social/Explore capture. The third portrait image is explicitly rejected
   as compact evidence.
3. The behavioral pseudocode adds safety contracts that were never observed.
   Cancellation integrity, truthful export progress, safe failures, and
   archive verification remain specification-only.
4. The export endpoint was reachable on 2026-07-13 and exposed credential and
   password-reset flows, but no authenticated request or archive inspection
   occurred.
5. The export page's visible JWT developer control is negative product-hygiene
   evidence only. No token was supplied, and no exploitability or security
   vulnerability was tested or established.
6. Every service-backed positive transitions to historical after July 15,
   2026 unless fresh first-party evidence changes the shutdown plan.

### Unresolved TV Time evidence gaps

- No true iPhone viewport or physical-iPad run exists.
- Split-screen, Stage Manager, multiwindow, keyboard, pointer, drag/drop,
  VoiceOver, Dynamic Type, contrast, Reduce Motion, and localization are
  untested.
- Notification delivery, background refresh, and offline writes are untested.
- No child-level first-party feature pages support profile, lists, reactions,
  ratings, widgets, metadata, discovery, or social behavior.
- No representational social action was submitted.
- The audit does not prove that first-party inbound import is absent.
- No two-device synchronization, conflict, deletion propagation, disconnect
  retention, or local-authority test exists.
- No export schema, counts, hashes, completion receipt, expiration rule, retry
  behavior, or restore/import validation exists.
- Exact deletion cutoff, timezone, backup retention, processor retention, and
  account-erasure receipt are unknown.
- Subscription entitlements, price, widget sizes and refresh, spoiler policy,
  moderation, blocking, reporting, and parental-safety contracts remain
  unresolved.
- Accepted captures prove only Mac-hosted iOS hierarchy at exact sizes, not
  physical-device lifecycle.

## Konsensus atomic evidence children

This section decomposes all fourteen archived Konsensus parents. It contains
147 child assertions: 96 provisional positive outcomes, two negative-evidence
outcomes, and 49 unknown or specification-only outcomes. There are no
contradicted, removed, or historical product outcomes in the frozen sources.

Reference-current means current according to the archived 2026-07-12 research,
not independently refreshed current evidence. None of these rows constitutes a
current parity denominator, a physical-device result, or a verified DownTimed
implementation.

| Konsensus child classification | Count |
|---|---:|
| Provisional positive | 96 |
| Negative evidence | 2 |
| Unknown or specification-only | 49 |
| Contradicted | 0 |
| Historical or removed | 0 |
| Total | 147 |

Evidence keys:

- I12 — comparator inventory.
- F13 — comparator flow atlas.
- P14 — comparator behavioral pseudocode.
- M — screenshot manifest.
- C1 — accepted 515×800 capture, frozen blob
  0b474925e9fc0edfaa4a18561e3f1aef94fd194c.
- C2 — accepted 1284×768 capture, frozen blob
  df5e0d76c4abac279932330837e71762228cda2c.
- AS — archived App Store source summary at I12 line 208.
- PP — archived privacy-policy source summary at I12 line 209.

Admission-confidence keys:

- accepted/high — the exact visible outcome appears in an accepted artifact;
- accepted/medium — the frozen synthesis records official and/or live evidence,
  but no accepted artifact proves the exact child;
- provisional/medium — an archived first-party summary exists, but its raw page
  was not preserved;
- spec-only/low — the statement appears only as a desired flow/model branch;
- unknown/low — the behavior was not documented or exercised.

### KONSENSUS-IDENTITY-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-IDENTITY-001-A | An account-backed profile and settings surface is available. | official+live / reference-current | I12:50; F13:139–141; P14:161–165; C2 | authenticated account | positive | accepted/high | Sign-out and first-run paths were not captured. |
| KONSENSUS-IDENTITY-001-B | Settings exposes an Apple account or sign-in section. | official+live / reference-current | F13:139–141; P14:164 | account-backed session | positive | accepted/medium | Authentication was not repeated. |
| KONSENSUS-IDENTITY-001-C | The current PRO entitlement state is visible. | official+live / reference-current | F13:139,142–143; P14:164 | account; tier-specific | positive | accepted/medium | Purchase and restore were not exercised. |
| KONSENSUS-IDENTITY-001-D | Settings exposes an email or account-contact section. | live-derived / observed 2026-07-12 | F13:141; P14:165 | account | positive | accepted/medium | The relay address was deliberately not captured. |
| KONSENSUS-IDENTITY-001-E | Settings exposes external-service connection controls. | official+live / reference-current | I12:50; F13:141; P14:165 | mixed; provider gates apply | positive | accepted/medium | Connection success was not exercised. |
| KONSENSUS-IDENTITY-001-F | Cancelling connection setup leaves the connection unchanged. | flow/model only / unknown | F13:144; P14:211–214 | unresolved | unknown | spec-only/low | No cancel branch was captured. |
| KONSENSUS-IDENTITY-001-G | Offline authority, stale-entitlement behavior, and account conflicts have defined outcomes. | undocumented / unknown | F13:145–146 | unresolved | unknown | unknown/low | This is an explicit archive gap. |

### KONSENSUS-LIBRARY-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-LIBRARY-001-A | The account library has a Movies destination. | official+live / reference-current | I12:51; F13:169–170; C2 | account; core tier indicated | positive | accepted/high | Empty and offline states were not captured. |
| KONSENSUS-LIBRARY-001-B | The account library has a TV Shows destination. | official+live / reference-current | I12:51; F13:169–170; C2 | account; core tier indicated | positive | accepted/high | Empty and offline states were not captured. |
| KONSENSUS-LIBRARY-001-C | The account library has an Episodes destination. | official+live / reference-current | I12:51; F13:169–170; C2 | account; core tier indicated | positive | accepted/high | Episode mutation was not exercised. |
| KONSENSUS-LIBRARY-001-D | The account library has a History destination. | official+live / reference-current | I12:51; F13:169–170; C2 | account; core tier indicated | positive | accepted/high | Correction and deletion semantics are unknown. |
| KONSENSUS-LIBRARY-001-E | The account library has a Watchlist destination. | official+live / reference-current | I12:51; F13:169–170; C2 | account; core tier indicated | positive | accepted/high | Add and remove behavior was not captured. |
| KONSENSUS-LIBRARY-001-F | The account library has a Ratings destination. | official+live / reference-current | I12:51; F13:169–170; C2 | account; exact gate unresolved | positive | accepted/high | Rating edits were not exercised. |
| KONSENSUS-LIBRARY-001-G | The account library has a Streaming Services destination. | official+live / reference-current | I12:51,54; F13:169–170; C2 | account; exact gate unresolved | positive | accepted/high | Region and provider behavior are unknown. |
| KONSENSUS-LIBRARY-001-H | The account library has a Collections destination. | official+live / reference-current | I12:51,54; F13:169–170; C2 | account; exact gate unresolved | positive | accepted/high | Collection membership behavior was not captured. |

### KONSENSUS-TRACK-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-TRACK-001-A | Home presents an actionable Up Next rail. | official+live / reference-current | I12:52; F13:150; C1; C2 | account | positive | accepted/high | A completion action was not submitted. |
| KONSENSUS-TRACK-001-B | An Up Next item shows episode progress and remaining context. | official+live / reference-current | I12:52; F13:151; P14:173–175; C1 | account | positive | accepted/high | The exact progress formula is unknown. |
| KONSENSUS-TRACK-001-C | A user can mark an episode's tracking state. | official+live / reference-current | F13:152; P14:173–179 | account | positive | accepted/medium | Mutation success was not independently captured. |
| KONSENSUS-TRACK-001-D | A user can mark a title's tracking state. | official+live / reference-current | F13:152; P14:173–179 | account | positive | accepted/medium | Mutation success was not independently captured. |
| KONSENSUS-TRACK-001-E | Watched history is projected in History or Recently Watched. | official+live / reference-current | I12:52; F13:153,169; C2 | account | positive | accepted/high | Edit and deletion semantics are unknown. |
| KONSENSUS-TRACK-001-F | A tracked item can carry a favorite state. | official+live / reference-current | I12:52 | account; gate unresolved | positive | accepted/medium | Private versus published semantics are unclear. |
| KONSENSUS-TRACK-001-G | A tracked item has a review capability. | official+live / reference-current | I12:52 | account; gate unresolved | positive | accepted/medium | No review was submitted. |
| KONSENSUS-TRACK-001-H | Ratings support fractional values. | official+live / reference-current | I12:52 | account; entitlement unresolved | positive | accepted/medium | The scale and increments are undocumented. |
| KONSENSUS-TRACK-001-I | An entitled user can apply an advanced rating. | official+live / reference-current | I12:52; F13:152 | entitlement-gated | positive | accepted/medium | The exact entitlement and formula are unknown. |
| KONSENSUS-TRACK-001-J | A successful mutation recomputes every affected Home lane. | flow/model only / unknown | F13:153; P14:179 | unresolved | unknown | spec-only/low | No before-and-after mutation capture exists. |
| KONSENSUS-TRACK-001-K | A failed write preserves intent and offers a truthful retry. | explicitly undocumented / unknown | I12:52; F13:155; P14:178 | unresolved | unknown | unknown/low | The pseudocode is desired behavior, not comparator proof. |

### KONSENSUS-DISCOVER-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-DISCOVER-001-A | Search is a distinct destination. | official+live / reference-current | I12:53; F13:159; C2 | account-backed session | positive | accepted/high | Signed-out availability is unknown. |
| KONSENSUS-DISCOVER-001-B | Search accepts a text query. | official+live / reference-current | F13:160,164; P14:185–190 | account-backed session | positive | accepted/medium | Ranking and debounce behavior are unknown. |
| KONSENSUS-DISCOVER-001-C | Explore is a distinct destination. | official+live / reference-current | I12:53; F13:159; C2 | account-backed session | positive | accepted/high | The exact modules were not captured. |
| KONSENSUS-DISCOVER-001-D | Explore browses curated collections or services. | official+live / reference-current | F13:160 | account-backed session | positive | accepted/medium | Personalization and refresh rules are unknown. |
| KONSENSUS-DISCOVER-001-E | A movie result opens movie detail. | official+live / reference-current | F13:161 | account-backed session | positive | accepted/medium | No detail screenshot exists. |
| KONSENSUS-DISCOVER-001-F | A show result opens show detail. | official+live / reference-current | F13:161 | account-backed session | positive | accepted/medium | No detail screenshot exists. |
| KONSENSUS-DISCOVER-001-G | A person result opens person detail. | official+live / reference-current | I12:53; F13:161 | account-backed session | positive | accepted/medium | No detail screenshot exists. |
| KONSENSUS-DISCOVER-001-H | A company result opens company detail. | official+live / reference-current | I12:53; F13:161 | account-backed session | positive | accepted/medium | No detail screenshot exists. |
| KONSENSUS-DISCOVER-001-I | A network result opens network detail. | official+live / reference-current | I12:53; F13:161 | account-backed session | positive | accepted/medium | No detail screenshot exists. |
| KONSENSUS-DISCOVER-001-J | A service result opens service detail. | official+live / reference-current | I12:53; F13:161 | account-backed session | positive | accepted/medium | Region behavior is unknown. |
| KONSENSUS-DISCOVER-001-K | A collection result opens collection detail. | official+live / reference-current | I12:53; F13:161 | account-backed session | positive | accepted/medium | No detail screenshot exists. |
| KONSENSUS-DISCOVER-001-L | A list result opens list detail. | official+live / reference-current | I12:53; F13:161 | account-backed session | positive | accepted/medium | Visibility rules are unknown. |
| KONSENSUS-DISCOVER-001-M | A discovered result exposes an add action. | flow-derived / reference-current | F13:163 | account; exact gate unresolved | positive | accepted/medium | The action was not exercised. |
| KONSENSUS-DISCOVER-001-N | A discovered result exposes a tracking action. | flow-derived / reference-current | F13:163 | account; exact gate unresolved | positive | accepted/medium | The action was not exercised. |
| KONSENSUS-DISCOVER-001-O | A discovered result exposes a rating action. | flow-derived / reference-current | F13:163 | account; entitlement unresolved | positive | accepted/medium | The action was not exercised. |
| KONSENSUS-DISCOVER-001-P | Cancelling discovery returns without mutation. | flow/model only / unknown | F13:163; P14:191 | unresolved | unknown | spec-only/low | The cancel branch was not captured. |
| KONSENSUS-DISCOVER-001-Q | The audited Severance query produced no visible result rows. | live / observed 2026-07-12 | I12:53; F13:164–165; P14:188–190 | exact audited session | negative | accepted/high | One query does not prove general search failure. |
| KONSENSUS-DISCOVER-001-R | Search has established offline, error, and general empty-state behavior. | undocumented / unknown | P14:185–192 | unresolved | unknown | unknown/low | Only one zero-row observation exists. |

### KONSENSUS-LISTS-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-LISTS-001-A | Regular width presents persistent library destinations. | official+live / reference-current | I12:54; F13:169–170; C2 | regular-width account session | positive | accepted/high | Compact navigation differs. |
| KONSENSUS-LISTS-001-B | A Lists destination is available. | official+live / reference-current | I12:54; F13:169–170; C2 | account; exact gate unresolved | positive | accepted/high | CRUD is not proven. |
| KONSENSUS-LISTS-001-C | Streaming services can organize or browse library content. | official+live / reference-current | I12:54; F13:169–170; C2 | account; region and gate unresolved | positive | accepted/high | Provider-filtering semantics are unknown. |
| KONSENSUS-LISTS-001-D | Collections can organize or browse library content. | official+live / reference-current | I12:54; F13:169–170; C2 | account; gate unresolved | positive | accepted/high | Membership edits were not captured. |
| KONSENSUS-LISTS-001-E | A Statistics destination is available. | official+live / reference-current | I12:54; C2 | account; entitlement unresolved | positive | accepted/high | Metrics and formulas were not captured. |
| KONSENSUS-LISTS-001-F | A year-specific Konsensus Wrapped destination is available. | official+live / reference-current | I12:54; F13:169–170; C2 | account; year and gate dependent | positive | accepted/high | Generation and historical access are unknown. |
| KONSENSUS-LISTS-001-G | Organized content supports a grid presentation. | live-derived / reference-current | F13:171 | exact gate unresolved | positive | accepted/medium | No accepted artifact shows the control. |
| KONSENSUS-LISTS-001-H | Organized content supports a row presentation. | live-derived / reference-current | F13:171 | exact gate unresolved | positive | accepted/medium | No accepted artifact shows the control. |
| KONSENSUS-LISTS-001-I | Section presentation can be changed. | live-derived / reference-current | F13:171 | exact gate unresolved | positive | accepted/medium | The options are not enumerated. |
| KONSENSUS-LISTS-001-J | A list can be opened as its own surface. | official+live / reference-current | F13:172; P14:197–202 | account | positive | accepted/medium | List detail was not captured. |
| KONSENSUS-LISTS-001-K | An empty destination can remain visible but non-actionable. | live-derived / observed 2026-07-12 | F13:175; P14:198–200 | account | positive | accepted/medium | The exact explanation and empty copy were not captured. |
| KONSENSUS-LISTS-001-L | List create, edit, delete, reorder, collaboration, and privacy rules are established. | undocumented / unknown | I12:54; F13:167–175 | unresolved | unknown | unknown/low | The word lists does not prove these operations. |

### KONSENSUS-RELEASES-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-RELEASES-001-A | Home presents an Upcoming lane. | official+live / reference-current | I12:55; F13:153; C1; C2 | account | positive | accepted/high | Source freshness is unknown. |
| KONSENSUS-RELEASES-001-B | Home presents next actionable releases through Up Next. | official+live / reference-current | I12:55; F13:150,153; C1; C2 | account | positive | accepted/high | This overlaps the tracking projection, not a separate mutation. |
| KONSENSUS-RELEASES-001-C | Home presents a Recently Released or Aired lane. | official+live / reference-current | I12:55; F13:153; C1; C2 | account | positive | accepted/high | The released-versus-aired split is unknown. |
| KONSENSUS-RELEASES-001-D | Home presents a To Be Announced lane. | official+live / reference-current | I12:55; F13:153; C2 | account | positive | accepted/high | TBA resolution rules are unknown. |
| KONSENSUS-RELEASES-001-E | Release information is advertised through widgets. | official / reference-current | I12:55; AS | gate and device unresolved | positive | provisional/medium | No widget was captured. |
| KONSENSUS-RELEASES-001-F | Release notifications are advertised. | official / reference-current | I12:55; AS | permission and gate unresolved | positive | provisional/medium | Delivery was not exercised. |
| KONSENSUS-RELEASES-001-G | Upcoming cards show relative release timing. | live / observed 2026-07-12 | F13:151; C1; C2 | account | positive | accepted/high | Locale and time-zone handling are unknown. |
| KONSENSUS-RELEASES-001-H | Notification authorization, denial, scheduling, delivery, and retry behavior are established. | undocumented / unknown | M:16–21 | unresolved | unknown | unknown/low | Mac-hosted evidence cannot prove notification delivery. |
| KONSENSUS-RELEASES-001-I | Widget families, sizes, interactions, and refresh behavior are established. | undocumented / unknown | I12:55 | unresolved | unknown | unknown/low | Widgets appear only as an aggregate marketing noun. |
| KONSENSUS-RELEASES-001-J | Release-source freshness, region, time zone, and TBA replacement rules are established. | undocumented / unknown | I12:55 | unresolved | unknown | unknown/low | No provenance contract was captured. |

### KONSENSUS-METADATA-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-METADATA-001-A | Title detail exposes ratings from multiple sources. | official+live / reference-current | I12:56; F13:162 | account; source gates unresolved | positive | accepted/medium | The sources are not enumerated. |
| KONSENSUS-METADATA-001-B | Episode or title cards show a rating value. | live / observed 2026-07-12 | F13:151; P14:174; C1; C2 | account | positive | accepted/high | The rating source is not labelled uniformly. |
| KONSENSUS-METADATA-001-C | Episode or title cards show a vote count. | live / observed 2026-07-12 | F13:151; P14:174; C1; C2 | account | positive | accepted/high | Vote source and freshness are unknown. |
| KONSENSUS-METADATA-001-D | Title detail exposes trailers. | official+live / reference-current | I12:56; F13:162 | account | positive | accepted/medium | Playback and provider behavior were not captured. |
| KONSENSUS-METADATA-001-E | A title exposes cast detail. | official+live / reference-current | I12:56 | account | positive | accepted/medium | No cast-detail artifact exists. |
| KONSENSUS-METADATA-001-F | A title or entity exposes company detail. | official+live / reference-current | I12:56; F13:161 | account | positive | accepted/medium | No company-detail artifact exists. |
| KONSENSUS-METADATA-001-G | Title detail exposes where-to-watch information. | official+live / reference-current | I12:56; F13:162 | account; region dependent | positive | accepted/medium | Deep-link and freshness behavior are unknown. |
| KONSENSUS-METADATA-001-H | Episode cards show duration. | live / observed 2026-07-12 | F13:151; P14:174; C1; C2 | account | positive | accepted/high | Source and rounding are unknown. |
| KONSENSUS-METADATA-001-I | Provider provenance is exposed consistently for metadata. | explicit evidence deficiency / reference-current | I12:56 | not uniformly available | negative | accepted/medium | The archived source explicitly says provenance is inconsistent. |
| KONSENSUS-METADATA-001-J | Metadata freshness, region, source priority, and provider-failure behavior are established. | undocumented / unknown | I12:56 | unresolved | unknown | unknown/low | No provider contract was captured. |

### KONSENSUS-SOCIAL-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-SOCIAL-001-A | A profile surface exists. | official+live / reference-current | I12:57; F13:172; C2 | account | positive | accepted/high | Public and private defaults are unknown. |
| KONSENSUS-SOCIAL-001-B | An activity surface exists. | official / reference-current | I12:57; F13:172 | account | positive | provisional/medium | No activity artifact exists. |
| KONSENSUS-SOCIAL-001-C | A review surface or action exists in the social context. | official / reference-current | I12:57; F13:173 | account | positive | provisional/medium | No review was submitted. |
| KONSENSUS-SOCIAL-001-D | Favorites can appear as social or profile state. | official / reference-current | I12:57 | account | positive | provisional/medium | Audience semantics are unknown. |
| KONSENSUS-SOCIAL-001-E | A follow action exists. | official / reference-current | I12:57; F13:173 | account | positive | provisional/medium | No follow was submitted. |
| KONSENSUS-SOCIAL-001-F | Lists have a social or profile-facing surface. | official / reference-current | I12:57; F13:172–173 | account | positive | provisional/medium | Collaboration and visibility are unknown. |
| KONSENSUS-SOCIAL-001-G | A list exposes a like action. | flow-derived / reference-current | F13:173 | account | positive | accepted/medium | No like was submitted. |
| KONSENSUS-SOCIAL-001-H | A user can generate a share image. | official / reference-current | I12:57; F13:173 | account; gate unresolved | positive | provisional/medium | No generated artifact was captured. |
| KONSENSUS-SOCIAL-001-I | Title detail exposes community activity. | flow-derived / reference-current | F13:162 | account | positive | accepted/medium | No community-detail artifact exists. |
| KONSENSUS-SOCIAL-001-J | Review, follow, and like writes succeed with truthful terminal states. | unexercised / unknown | M:79–80 | unresolved | unknown | unknown/low | The safety boundary forbade submission. |
| KONSENSUS-SOCIAL-001-K | Public actions are separated from private tracking by a confirmed comparator UI boundary. | flow prescription / unknown | F13:174; P14:200 | unresolved | unknown | spec-only/low | This may be a recommended rule, not observed behavior. |
| KONSENSUS-SOCIAL-001-L | Audience, visibility, moderation, block, report, deletion, and edit semantics are established. | undocumented / unknown | I12:57 | unresolved | unknown | unknown/low | No social-governance evidence exists. |

### KONSENSUS-IMPORT-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-IMPORT-001-A | Settings contains a dedicated TV Time import option. | official+live / reference-current | I12:58; F13:179–180; P14:209–210; AS | account; exact gate unresolved | positive | accepted/medium | No settings artifact exists. |
| KONSENSUS-IMPORT-001-B | A user can navigate to Import and select the TV Time source. | live-derived / reference-current | F13:179–180; P14:208–213 | account; exact gate unresolved | positive | accepted/medium | Import was not committed. |
| KONSENSUS-IMPORT-001-C | A TV Time import reaches a verified completed state. | unexercised / unknown | I12:58 | unresolved | unknown | unknown/low | An entry and release note do not prove completion. |
| KONSENSUS-IMPORT-001-D | Import presents source scope and direction before writing. | flow/model only / unknown | F13:181; P14:211 | unresolved | unknown | spec-only/low | This is a prescriptive flow with no capture. |
| KONSENSUS-IMPORT-001-E | Import has documented matching and reconciliation rules. | explicitly undocumented / unknown | I12:58 | unresolved | unknown | unknown/low | Duplicate and conflict handling are absent. |
| KONSENSUS-IMPORT-001-F | Import supports documented rollback. | explicitly undocumented / unknown | I12:58 | unresolved | unknown | unknown/low | No compensating action is evidenced. |
| KONSENSUS-IMPORT-001-G | Partial failure, retry, resume, and idempotency behavior are established. | flow/model only / unknown | F13:183 | unresolved | unknown | spec-only/low | These are desired branches, not comparator proof. |
| KONSENSUS-IMPORT-001-H | Cancelling an import guarantees no mutation and retains prior state. | model only / unknown | P14:211–214 | unresolved | unknown | spec-only/low | The cancel branch was not captured. |

### KONSENSUS-EXPORT-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-EXPORT-001-A | A standalone complete account-export capability is established. | not found / unknown | I12:59,125; F13:184; AS | unresolved | unknown | unknown/low | Absence is explicitly not proven. |
| KONSENSUS-EXPORT-001-B | Export format and schema are documented. | undocumented / unknown | I12:59 | unresolved | unknown | unknown/low | No export source or artifact exists. |
| KONSENSUS-EXPORT-001-C | Export fidelity and round-trip restoration are documented. | undocumented / unknown | I12:59 | unresolved | unknown | unknown/low | No field-loss or restore evidence exists. |
| KONSENSUS-EXPORT-001-D | Export execution exposes a truthful ready or failure receipt. | unexercised / unknown | I12:59; P14:214 | unresolved | unknown | unknown/low | No entry or execution was captured. |

### KONSENSUS-SYNC-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-SYNC-001-A | Settings exposes a Trakt connection entry. | official+live / reference-current | F13:141,179–180; P14:165,210 | account | positive | accepted/medium | A connection was not made. |
| KONSENSUS-SYNC-001-B | Settings exposes a Letterboxd connection entry. | official+live / reference-current | F13:141,179–180; P14:165,210 | account | positive | accepted/medium | A connection was not made. |
| KONSENSUS-SYNC-001-C | PRO advertises Trakt synchronization. | official / reference-current | I12:60; AS | PRO | positive | provisional/medium | End-to-end behavior is unverified. |
| KONSENSUS-SYNC-001-D | PRO advertises Letterboxd synchronization. | official / reference-current | I12:60; AS | PRO | positive | provisional/medium | End-to-end behavior is unverified. |
| KONSENSUS-SYNC-001-E | An actual Trakt or Letterboxd sync completed in the audit. | unexercised / unknown | I12:60; M:81–82 | unresolved | unknown | unknown/low | No provider mutation was submitted. |
| KONSENSUS-SYNC-001-F | Sync direction is documented per provider and field. | explicitly undocumented / unknown | I12:60,125–126; F13:181–184; AS | unresolved | unknown | unknown/low | Inbound, outbound, or two-way behavior cannot be inferred. |
| KONSENSUS-SYNC-001-G | Supported field and history scope are documented per provider. | undocumented / unknown | I12:60 | unresolved | unknown | unknown/low | No mapping table was captured. |
| KONSENSUS-SYNC-001-H | Delete propagation is documented. | explicitly undocumented / unknown | I12:60,125–126; F13:184 | unresolved | unknown | unknown/low | This remains required follow-up at I12:228–229. |
| KONSENSUS-SYNC-001-I | Conflict resolution is documented. | explicitly undocumented / unknown | I12:60,125–126; F13:184 | unresolved | unknown | unknown/low | No winner or merge semantics are known. |
| KONSENSUS-SYNC-001-J | Disconnect retention behavior is documented. | undocumented / unknown | F13:183; I12:228–229 | unresolved | unknown | unknown/low | No disconnect was exercised. |
| KONSENSUS-SYNC-001-K | Partial failure and retry behavior are documented. | flow/model only / unknown | F13:183; P14:213–214 | unresolved | unknown | spec-only/low | The model is not observed behavior. |
| KONSENSUS-SYNC-001-L | Second-device credential recovery is documented. | undocumented / unknown | I12:228–229 | unresolved | unknown | unknown/low | This is an explicit follow-up requirement. |

### KONSENSUS-BUSINESS-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-BUSINESS-001-A | A free core tier is offered. | official / reference-current | I12:61; AS | free | positive | provisional/medium | The exact core feature set is not enumerated. |
| KONSENSUS-BUSINESS-001-B | A monthly paid choice is offered. | official / reference-current | I12:61; AS | paid | positive | provisional/medium | The price was not refreshed. |
| KONSENSUS-BUSINESS-001-C | An annual paid choice is offered. | official / reference-current | I12:61; AS | paid | positive | provisional/medium | The price was not refreshed. |
| KONSENSUS-BUSINESS-001-D | A lifetime paid choice is offered. | official / reference-current | I12:61; AS | paid | positive | provisional/medium | Current availability was not refreshed. |
| KONSENSUS-BUSINESS-001-E | A Family choice is offered. | official+live / reference-current | I12:61; F13:142 | paid/family | positive | accepted/medium | Sharing and recovery semantics are unknown. |
| KONSENSUS-BUSINESS-001-F | A Patron choice is offered. | official+live / reference-current | I12:61; F13:142 | paid | positive | accepted/medium | Benefits are not isolated. |
| KONSENSUS-BUSINESS-001-G | A PRO entitlement is offered and represented in-app. | official+live / reference-current | I12:61; F13:139,142; P14:164 | paid | positive | accepted/medium | Purchase and restore were not exercised. |
| KONSENSUS-BUSINESS-001-H | The core private library remains visible without optional paid entitlements. | official+live / reference-current | F13:142–143 | free core/account | positive | accepted/medium | Exact capability gates are unresolved. |
| KONSENSUS-BUSINESS-001-I | Current prices, introductory terms, entitlement mapping, restore, and lapse behavior are established. | time-sensitive / unknown | I12:61; AS | unresolved | unknown | unknown/low | Checkout was not opened. |

### KONSENSUS-PRIVACY-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-PRIVACY-001-A | The first party tells users it does not sell their data. | official policy summary / reference-current | I12:62; PP | all users | positive | provisional/medium | The raw policy snapshot and runtime verification are absent. |
| KONSENSUS-PRIVACY-001-B | The exact service-backed authority of account data is established. | inferred / unknown | I12:62 | unresolved | unknown | unknown/low | No storage or network inspection occurred. |
| KONSENSUS-PRIVACY-001-C | The exact service-backed authority of social data is established. | inferred / unknown | I12:62 | unresolved | unknown | unknown/low | No storage or network inspection occurred. |
| KONSENSUS-PRIVACY-001-D | The exact service-backed authority of provider-linked data is established. | inferred / unknown | I12:62 | unresolved | unknown | unknown/low | No provider or runtime inspection occurred. |
| KONSENSUS-PRIVACY-001-E | Policy publication and effective-date recency are verified. | explicitly unresolved / unknown | I12:62; PP | unresolved | unknown | unknown/low | The first-party page was linked, not archived. |
| KONSENSUS-PRIVACY-001-F | Current SDK and runtime data collection are mapped to the policy. | explicitly unresolved / unknown | I12:62; PP | unresolved | unknown | unknown/low | No binary, packet, or SDK audit occurred. |
| KONSENSUS-PRIVACY-001-G | Retention, deletion, local or offline ownership, and account-closure behavior are documented. | undocumented / unknown | I12:62; F13:145–146 | unresolved | unknown | unknown/low | No complete privacy lifecycle evidence exists. |

### KONSENSUS-PLATFORM-001

| Child ID | Atomic user-observable outcome | Authority / lifecycle | Evidence | Availability | Class | Admission confidence | Limitation |
|---|---|---|---|---|---|---|---|
| KONSENSUS-PLATFORM-001-A | The App Store listing supports iPhone. | official / reference-current | I12:63; AS | iPhone listing | positive | provisional/medium | No physical-iPhone capture exists. |
| KONSENSUS-PLATFORM-001-B | The App Store listing supports iPad. | official / reference-current | I12:63; AS | iPad listing | positive | provisional/medium | No physical-iPad capture exists. |
| KONSENSUS-PLATFORM-001-C | The product is listed for Mac. | official / reference-current | I12:63; AS | Mac listing | positive | provisional/medium | The exact binary mode was not independently established. |
| KONSENSUS-PLATFORM-001-D | At 515×800, Home uses one content column. | live-Mac-iOS / observed 2026-07-12 | F13:188; M:27; C1 | exact hosted window | positive | accepted/high | This is not a physical-iPhone result. |
| KONSENSUS-PLATFORM-001-E | At 515×800, navigation is behind a sidebar-reveal control. | live-Mac-iOS / observed 2026-07-12 | I12:63; F13:188; P14:221–222; M:27; C1 | exact hosted window | positive | accepted/high | The reveal interaction itself was not captured. |
| KONSENSUS-PLATFORM-001-F | At 1284×768, a persistent source sidebar is visible. | live-Mac-iOS / observed 2026-07-12 | I12:63; F13:189; P14:223–224; M:28; C2 | exact hosted window | positive | accepted/high | This is not physical-iPad or Stage Manager proof. |
| KONSENSUS-PLATFORM-001-G | At 1284×768, Home uses a wide content region beside the sidebar. | live-Mac-iOS / observed 2026-07-12 | F13:189; M:28; C2 | exact hosted window | positive | accepted/high | Split-view behavior is untested. |
| KONSENSUS-PLATFORM-001-H | Regular width exposes more cards and sections simultaneously. | live-Mac-iOS / observed 2026-07-12 | F13:191; C1; C2 | exact two captures | positive | accepted/high | This is a static comparison, not a resize trace. |
| KONSENSUS-PLATFORM-001-I | Both accepted captures show the same Home hierarchy and corresponding lane counts. | live-Mac-iOS / observed 2026-07-12 | F13:190–191; C1; C2 | exact two captures | positive | accepted/high | State continuity during resize was not exercised. |
| KONSENSUS-PLATFORM-001-J | Physical-iPhone layout and lifecycle behavior are verified. | unverified / unknown | M:16–21; F13:192–193 | unresolved | unknown | unknown/low | Only a Mac-hosted window was captured. |
| KONSENSUS-PLATFORM-001-K | Physical-iPad layout and lifecycle behavior are verified. | unverified / unknown | M:16–21; F13:192–193 | unresolved | unknown | unknown/low | Only a Mac-hosted window was captured. |
| KONSENSUS-PLATFORM-001-L | iPad split-screen behavior is verified. | unverified / unknown | M:18–20 | unresolved | unknown | unknown/low | This is an explicit manifest limitation. |
| KONSENSUS-PLATFORM-001-M | Stage Manager behavior is verified. | unverified / unknown | M:18–20; F13:192–193 | unresolved | unknown | unknown/low | This is an explicit limitation. |
| KONSENSUS-PLATFORM-001-N | Hardware-keyboard behavior is verified. | unverified / unknown | M:19–20; F13:192–193 | unresolved | unknown | unknown/low | This is an explicit limitation. |
| KONSENSUS-PLATFORM-001-O | Pointer behavior is verified. | unverified / unknown | M:19–20; F13:192–193 | unresolved | unknown | unknown/low | This is an explicit limitation. |
| KONSENSUS-PLATFORM-001-P | Drag-and-drop behavior is verified. | unverified / unknown | M:19–20; F13:192–193 | unresolved | unknown | unknown/low | This is an explicit limitation. |
| KONSENSUS-PLATFORM-001-Q | Accessibility beyond the macOS accessibility tree is verified. | unverified / unknown | M:20–21 | unresolved | unknown | unknown/low | VoiceOver, Dynamic Type, contrast, and switch testing are absent. |
| KONSENSUS-PLATFORM-001-R | Background execution, notification delivery, and interruption lifecycle are verified. | unverified / unknown | M:17–20 | unresolved | unknown | unknown/low | Hosted screenshots cannot prove lifecycle behavior. |
| KONSENSUS-PLATFORM-001-S | Compact and regular layouts invoke the same mutation command path. | behavioral-model assertion / unknown | P14:225–226 | unresolved | unknown | spec-only/low | Internal command identity is not externally observable from screenshots. |

### Konsensus normalization findings

1. The 96 positive rows are reference-current at the archived 2026-07-12
   research point. They are provisional and do not form a current parity
   denominator.
2. The first-party App Store and privacy pages were linked and summarized but
   not preserved as raw snapshots; their exact archived contents cannot be
   reconstructed from the repository.
3. The only accepted raw Konsensus artifacts are the two Home layouts. Settings,
   detail, social, import, export, sync, notification, and widget outcomes rely
   on aggregate prose or behavioral models.
4. No comparator mutation has a captured before-and-after state. Tracking,
   rating, import, provider sync, purchase, restore, review, follow, and like
   success remain unverified.
5. The 515×800 and 1284×768 captures prove only hierarchy at those exact
   Mac-hosted sizes. They do not prove physical-iPhone or physical-iPad behavior.

### Highest-risk unresolved Konsensus gaps

- No standalone export entry, schema, artifact, fidelity result, or restore
  proof exists.
- TV Time import was not completed; matching, duplicate handling,
  reconciliation, retry, idempotency, and rollback remain unknown.
- Trakt and Letterboxd synchronization were not executed; direction, scope,
  deletes, conflicts, disconnect retention, and credential recovery remain
  unknown.
- No tracking, rating, review, follow, like, or list mutation has a verified
  terminal state.
- Search has one accepted zero-row observation but no ranking, empty, error,
  offline, or retry contract.
- Notification authorization and delivery, widget families and refresh,
  metadata provenance and freshness, release regions, and TBA replacement are
  unverified.
- Social audience, privacy, confirmation, moderation, block, report, editing,
  and deletion rules are absent.
- Pricing, entitlement allocation, purchase restore, lapse, Family sharing, and
  Patron benefits are time-sensitive or unresolved.
- The privacy policy was not frozen, and no SDK, binary, packet, retention,
  deletion, or account-closure audit exists.
- Physical iPhone/iPad, split-screen, Stage Manager, multiwindow, keyboard,
  pointer, drag and drop, accessibility, background execution, notification
  delivery, and interruption behavior remain unverified.

## TV Time and Konsensus normalization state

The frozen comparator inventory contains fourteen broad parents and six journey
models for each app. It contains no source-authored atomic child ledger,
per-outcome source mapping, or executable comparator fixtures. This document
now supplies lower-bound TV Time and Konsensus decompositions derived from
those frozen sources.

Persisted screenshots are limited to:

- Konsensus: two accepted layout captures at 515×800 and 1284×768;
- TV Time: two accepted layout captures, one accepted social-navigation
  capture, and one rejected/limited capture.

For both apps, most account, tracking, rating, synchronization, offline,
interruption, and failure outcomes still inherit prose claims or behavioral
models; the rows above therefore retain aggregate, inferred, unknown, or
specification-only admission instead of claiming direct proof. The twelve
TVT-GOLD entries in the native pseudocode are specifications only; no fixture
files or runner exist. Konsensus's 96 provisional positives are likewise
reference-current at the archived 2026-07-12 research point, not refreshed
current evidence and not a parity denominator.

## Required child trace fields

Every future TV Time, Konsensus, or additional Sofa child, and every refinement
of the provisional children above, must record:

| Field | Required value |
|---|---|
| Parent | Existing frozen comparator parent ID. |
| Journey and branch | Success, cancel, offline, interruption, failure, absence, or lifecycle branch. |
| Outcome | One precondition/action/result predicate. |
| Authority | Current, override, historical, contradicted, removed/terminal, or unknown. |
| Admission | Official, live, inferred, or unknown plus accepted/provisional/rejected/uncaptured. |
| Evidence | Commit-pinned source row, manifest row, artifact ID, and first-party source ID. |
| Availability | Free, paid, account-required, mixed, unavailable, or unresolved. |
| Classification | Positive, negative, historical, contradiction, lifecycle warning, or unknown. |
| Limitation | Exact device/window and every untested branch. |
| Native disposition | Adopt, Adapt, Rescue, Spike, or Reject. |
| Native trace | Requirement, flow, data owner, pseudocode, accessibility rule, and executable test. |
| Verification | Research-only, specified, implemented, or verification-grade. |

Parity remains unproven until every positive current child has a native trace
and passing phone/iPad evidence for every applicable branch.
