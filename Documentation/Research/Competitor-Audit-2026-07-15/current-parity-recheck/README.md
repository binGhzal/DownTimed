# Current Sofa and Listy Parity Recheck

<!-- markdownlint-disable MD013 MD060 -->

Audit date: 2026-07-15 (Asia/Dubai)

Status: accepted current-run visual evidence; not implementation proof

Purpose: verify current Sofa/Listy surfaces against the DownTimed specification
and Figma prototype without inferring competitor iPad layouts

## Scope and builds

| Product | Platform | Verified identity | Current-run scope |
|---|---|---|---|
| Sofa | iPhone | Current installed 5.2.1 surface, reconciled with the existing in-app/App Store version evidence | Lists, list kinds, Smart List methods and filters, categories, Ingredients, Settings, data management, imports, and Logbook |
| Sofa | Mac Catalyst | Installed bundle `5.2.1 (828)` | Adaptive Lists shell, Settings, and visible iCloud state |
| Listy | iPhone | Current installed 1.9.3 surface, reconciled with the existing in-app version evidence | Library/Recently Added, list templates, list and item commands, item metadata editing, Logbook, Settings, data, and imports |
| Listy | Mac Catalyst | Installed bundle `1.7.2 (20260330)` | Sidebar/content shell and Settings/integration inventory |
| DownTimed | Figma | File `Y5KzcyAvFffRRKexBgps2b`, page `126:85` | Current whole-page prototype checkpoint |
| Sofa/Listy | iPadOS | Not available through iPhone Mirroring | **Not captured and not inferred** |

The local Mac versions were read directly from each installed bundle. The
iPhone version identities come from the same-day platform recheck and current
official App Store evidence. A visible screen proves only the visible surface;
it does not prove persistence, synchronization, entitlement enforcement, or a
completed consequential operation.

## Method

1. Re-opened the installed iPhone and Mac apps.
2. Followed representative navigation paths using visible native controls.
3. Saved only comparator screens relevant to parity decisions.
4. Inspected every accepted screenshot after capture.
5. Reconciled the captures with current first-party Sofa/Listy documentation.
6. Compared the result with DownTimed's normative requirements and current
   Figma coverage ledger.
7. Classified gaps as contradiction, resolved-prototype,
   specified-but-unprototyped, partial, decision-gated, deliberately
   deferred/rejected, or runtime-only.

The first-party reference set and exact product dispositions are recorded in
[Product 20](../../../Product/20-sofa-listy-parity-gap-audit.md#current-first-party-references).

No destructive action, purchase, public publication, external share, import
commit, restore, or deletion was completed. No screenshot from an unrelated
personal app or page was retained.

## Accepted evidence

### Sofa iPhone

The 18 accepted frames cover:

- Lists and The Pile;
- New List versus New Group;
- Todo versus Collection;
- layout and artwork-shape choices;
- Smart List template, Apple Intelligence, and from-scratch methods;
- current universal filter vocabulary;
- category, Ingredient, Trash, and sort administration;
- Ingredient suggestions;
- Settings families;
- export, import, manual backup, and automatic-backup surfaces; and
- current import-source families.

See [`sofa-iphone/`](sofa-iphone/).

### Sofa Mac Catalyst

The three accepted frames cover the wide three-column Lists composition,
Settings sheet, and visible iCloud setup/sync state.

See [`sofa-mac/`](sofa-mac/).

### Listy iPhone

The 18 accepted frames cover:

- Library and Recently Added;
- iCloud, backup, export, import, Shared With You, inspiration, and integration
  settings;
- the current import catalog, including Pocket;
- custom and category-specific list templates;
- list lifecycle, security, export, refetch, selection, archive, and delete
  commands;
- static-image versus interactive-list sharing;
- item detail, pin, planning, rating, note, refetch, and editable metadata;
- Logbook chronology; and
- Logbook status/category filtering.

See [`listy-iphone/`](listy-iphone/).

### Listy Mac Catalyst

The two accepted frames cover the sidebar/content composition and the Settings
surface. Accessibility inspection additionally exposed Share Extension,
widgets, Shortcuts, guides, inspiration, support, and update-history entries.

See [`listy-mac/`](listy-mac/).

### DownTimed Figma

[`downtimed-figma-page.png`](downtimed-figma-page.png) is a current whole-page
checkpoint. It is useful for coverage orientation, not for reading small copy
or proving Present-mode interactions.

The later [Section K correction evidence](figma-task-3-corrections/README.md)
records the verified source comparisons, 18 connected correction screens, and
the structural audit for Todo ownership, Ingredient types, unaired review,
Files/Open In versus Share Extension staging, and deterministic Smart Lists.
That evidence is also Figma-only and does not establish runtime behavior.

## Evidence boundaries

- No Sofa or Listy iPad screen is claimed. DownTimed's iPad composition remains
  original and width-driven.
- Current live surfaces outrank stale marketing copy for navigation and visible
  controls.
- Current official documentation outranks a live surface for a consequential
  outcome that was intentionally not committed.
- A Mac Catalyst screen cannot upgrade an iPhone or iPad claim.
- Paid or system-integration rows were recorded as visible surfaces only unless
  a result was already established by first-party documentation.
- The captures do not establish a complete Sofa or Listy parity denominator.
  The denominator and gap conclusions are maintained in
  [Product 20](../../../Product/20-sofa-listy-parity-gap-audit.md).
