# Library Organization Contract

<!-- markdownlint-disable MD013 MD060 -->

Status: approved Section L product clarification; storage-implementation
neutral. Figma is downstream representation, never implementation or release
authority.

Decision date: 2026-07-15 (Asia/Dubai)  
Applies to: release-one Library organization on iPhone and iPad  
Prototype: [DownTimed Product Prototype](https://www.figma.com/design/Y5KzcyAvFffRRKexBgps2b?node-id=126-85)

## Purpose and precedence

The approved Section L outcomes exposed command and ownership gaps that would
otherwise force the Figma prototype to invent behavior. This contract resolves
those gaps before more screens are drawn. It does not choose Core Data, SwiftData,
CloudKit schema, or any other storage implementation.

For Section L, this document is the controlling clarification for global pins,
Pile presentation, list/group lifecycle, list-kind mutability, group metadata,
presentation fields, Recently Added, grouping order, bulk failure semantics, and
archive discoverability. Existing privacy, ownership, and three-root navigation
decisions remain unchanged. The normative product suite will absorb these
clarifications during final alignment.

## Locked outcomes

### Global pins

- A pinned item targets one `LibraryItem`, not one `ListEntry` or `PileEntry`.
  The item therefore appears once in Pinned Items even when it has several list
  placements.
- A pinned list targets one `DowntimeList`.
- Pinned Items and Pinned Lists are separate account-scoped ordered collections.
  Each pin has a stable identity and fractional rank. Reordering one collection
  never changes the other.
- Pinning is independent from Todo priority, completion, tracking, archive state,
  and Logbook history.
- Pinning an item from Pile, a list, search, or item detail changes the same global
  item pin. The invoking placement is context only.
- A pinned group remains a Library-sidebar organization preference. It sorts
  within the Groups source and never appears in Pinned Lists or Pinned Items.
- Offline pin mutations commit locally and use the ordinary private-sync outbox.
  Receipts distinguish the local commit from queued propagation.

The existing list-scoped `itemPinChanges` wording does not back the release-one
Pinned Items destination. A future list-local featured-item feature would require
a separate name and decision.

### Pile ownership and presentation

- Pile remains an undeletable system inbox over `PileEntry`; it never becomes a
  `DowntimeList`.
- Pile entry order uses the same deterministic rank command as other ordered
  collections.
- Pile presentation is an account-scoped `PilePresentationPreference`, changed
  through a dedicated command rather than `changeListPresentation`.
- Pile pin/unpin actions target the global `LibraryItem` pin. They do not pin a
  `PileEntry` or change its rank.
- Pile can be configured and reordered, but it cannot be renamed, duplicated,
  moved, archived, trashed, or deleted.

### List and group lifecycle

- `PS-LIST-001` is the sole command family for create, move, duplicate, archive,
  trash, and restore of `DowntimeList` and `ListGroup` owners.
- Generic item archive/trash commands do not decide structural list/group
  destinations.
- Structural restore never falls back to Pile. A missing previous group requires
  an explicit choice between Library root and an active group. Title and rank
  conflicts are previewed and explicitly resolved.
- Archive and Trash are different recoverable states and different destinations.
  UI copy promises only that Trash is recoverable while retained; it promises no
  duration or permanent-delete recovery until the retention decision closes.
- List/group archive and trash never cascade into `LibraryItem`, progress,
  ratings, notes, attachments, or Logbook history.

For a group with child lists, the preview requires one explicit outcome:

| Group action | Explicit child-list outcomes |
|---|---|
| Archive | Archive the group and its named child lists; or move the child lists to Library root/an active group and archive only the group. |
| Trash | Move the child lists to Library root/an active group and trash only the group; archive the named child lists and trash the group; or trash the named child lists with the group. |
| Restore | Restore child lists that entered the lifecycle in the same reviewed operation, or restore an empty group when its lists were moved elsewhere. |

Every choice shows exact group, list, and placement counts before commit. No
option deletes or duplicates the underlying LibraryItems.

### List kind is immutable

- Todo, Collection, or Smart is selected when a list is created.
- Edit List displays the kind as read-only explanatory metadata.
- Duplicating a list preserves its kind. Smart duplication copies the versioned
  rule and creates no materialized membership.
- Todo/Collection/Smart conversion is not a release-one command. It requires a
  separate migration decision because entry completion, rule ownership, and
  placement semantics differ.

### Group metadata

`changeListGroupPresentation` accepts a versioned patch containing:

- title;
- sanitized Markdown note;
- optional SF Symbol identifier plus accessible label;
- title visibility;
- pinned-within-Groups state; and
- collapsed state for the real Library group.

Group order uses the shared rank command, not the presentation patch. Stale
revisions write nothing and return the draft for review.

### Versioned list and Pile presentation

The release-one presentation schema explicitly supports:

- layout: Large, Medium, Compact, or Data;
- adaptive column policy appropriate to the current width;
- artwork shape and `fill` or `naturalAspect` fit;
- ordered visible metadata field identifiers;
- title and cover visibility;
- grouping definition;
- sorting definition;
- manual-order enablement without discarding stored manual ranks;
- Todo completed-item visibility;
- persistent filter; and
- list cover artwork and sanitized Markdown description where applicable.

Presentation validation rejects missing or incompatible fields without deleting
the saved configuration. Inline typed-field edits route through the field-value
command; they are never smuggled into a presentation event.

### Recently Added and category visibility

- Recently Added is a derived projection over active LibraryItems, never a
  physical list and never a second placement.
- Default ordering uses the effective displayed Date Added: the auditable user
  correction when present, otherwise immutable capture time. Immutable capture
  time remains visible as provenance and is never rewritten.
- Stable ties sort by immutable capture time and then stable item identity.
- All and Recently Added continue to surface existing items in disabled
  categories with a `Category hidden` explanation and an Enable Category route.
  Disabling a category hides its entry points; it does not make existing data
  unreachable.
- Hiding the Recently Added lane changes only Library presentation and reports
  zero affected items.

### Projection and grouping order

Every regular-list projection follows this order:

1. start from active canonical placements;
2. apply lifecycle and access visibility;
3. apply the persistent and temporary filters;
4. derive groups, including `No Property`;
5. sort inside each group, using manual rank when selected; and
6. render the selected presentation.

A multi-value item may appear in more than one derived group, but selection and
bulk commands deduplicate by canonical item/placement owner. Collapsing a derived
section is device-local scene state. Dragging across derived sections never
silently edits the grouped property; changing that property uses the typed-field
editor and an explicit preview.

### Bulk mutation and partial failure

- A single bulk tag command is atomic across its validated item set. It either
  commits all assignment deltas or writes nothing.
- Already-matching or ineligible items are previewed as `unchanged`/`skipped`,
  not mislabeled as failures.
- A partial-success receipt appears only for a command explicitly modeled as a
  stable child-operation batch. It lists succeeded, skipped, failed, and
  unchanged child counts, and Undo targets only committed child operations.
- Local atomic validation/storage failure preserves the selection and draft and
  never claims partial success.
- Queued or failed private-sync propagation does not retroactively relabel a
  successful local commit as a failed organization mutation.

### Archive discoverability

The Archive source contains separate Lists, Groups, and Items browsers. Task 4
therefore adds `ARCH05 — Archived Items` and `ARCH06 — Restore Archived Item`
alongside `ARCH01` through `ARCH04`. An archived item always has a discoverable
restore route; item archive is not exposed from a command menu until that route
is connected.

### Duplicate correction

Duplicate receipts offer Open Duplicate, Edit, and a separately confirmed Trash
Duplicate correction. They do not show instant Undo until an exact compensating
command is defined.

## Command boundary pseudocode

```text
FUNCTION setLibraryPin(target, pinned, neighbors?, baseRevision, envelope)
  REQUIRE target is active LibraryItem or DowntimeList
  REQUIRE target belongs to envelope.accountNamespace
  collection = pinned ? pinCollection(for target.kind) : existingPinCollection(target)
  VALIDATE base revision and exact adjacent neighbors for insertion/reorder
  COMMIT one stable pin add/remove/reorder event
  RETURN exact local receipt plus queued private-sync state
END

FUNCTION changePilePresentation(patch, baseRevision, envelope)
  REQUIRE patch uses the approved versioned presentation fields
  REQUIRE Pile remains the fixed system inbox over PileEntry
  VALIDATE referenced metadata fields and compatibility
  COMMIT PilePresentationChanged without list or placement mutation
  RETURN exact receipt
END

FUNCTION restoreListStructure(ownerID, destination, conflictChoices, preview, envelope)
  REQUIRE owner is DowntimeList or ListGroup
  REQUIRE destination is Library root or an active account-scoped ListGroup
  REQUIRE preview is fresh and every title/rank/descendant conflict is resolved
  COMMIT only through PS-LIST-001
  NEVER route structural ownership to Pile
END
```

## Ownership and routing diagram

```mermaid
flowchart TD
  LI["LibraryItem"] --> PI["Global item pin + item pin rank"]
  DL["DowntimeList"] --> PL["Global list pin + list pin rank"]
  LG["ListGroup"] --> PG["Pinned within Groups only"]
  LI --> PE["PileEntry placement"]
  LI --> LE["ListEntry placement"]
  PE --> PP["Pile presentation preference"]
  LE --> LP["List presentation"]
  PI --> PIN2["Pinned Items"]
  PL --> PIN1["Pinned Lists"]
  PG --> GROUPS["Library Groups source"]
  PE --> PILE["Pile source"]
  DL --> STRUCT["PS-LIST-001 structure lifecycle"]
  LG --> STRUCT
  STRUCT --> ROOT["Library root or active group"]
  STRUCT -. "never" .-> PILE
```

## Figma-specific acceptance

This section governs only downstream workbench alignment. Product/domain
contracts, Apple platform behavior, and verified SwiftUI runtime/tests determine
native conformance and release truth.

- Release-one routes remain inside Library and preserve the invoking list/item,
  filters, scroll position, and focus on cancel, error, receipt, and return.
- `PIN01` and `PIN02` show separate manual orders. Group pins never appear there.
- `PILE03` is clearly a system-inbox presentation editor, not Edit List.
- `LIST02` shows read-only kind.
- `GROUP02` supports note and icon; `GROUP05` names every child-list outcome.
- `RECENT01` shows corrected-date and capture provenance when they differ.
- `LIST12` demonstrates multi-value visual duplication with one canonical bulk
  target and the locked projection order.
- `TAG06` shows atomic changed/skipped behavior; a failure writes nothing.
- Archive provides reachable Lists, Groups, and Items browsers.
- No screen promises a Trash duration, generic structural Pile fallback,
  per-list Face ID, a fourth tab, or an interactive roadmap route.

## Roadmap preservation

Player (V2), Planner (V3), Trips, Reader, Intelligence, Advanced Ingredients,
Component Ratings, Mac, Expanded Recommendations, and Expanded Provider
Integrations remain documented for the disconnected `03 — Roadmap Placeholders`
page. Section L adds no release-one route, tab, entitlement, or persistence
promise for them. Per-list Face ID remains permanently excluded rather than
becoming a roadmap placeholder.
