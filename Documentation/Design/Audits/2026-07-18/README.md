# 2026-07-18 Product UI, Apple Framework, and Dependency Audit

## Status

This audit is current-run evidence for a product-level redesign. It does not
claim that DownTimed V1 is complete or release-ready. Structural UI work is
paused until the owner selects one of the three generated visual directions.

## Design brief

DownTimed is a private, self-contained personal media-continuity app for people
who want to capture, organize, resume, and remember books, shows, films, games,
music, and other experiences. Release one remains native Swift and SwiftUI on
iPhone and iPad, targets iOS and iPadOS 27 primarily, supports iOS and iPadOS 26
completely, and keeps exactly Library, Enjoying, and Logbook as root
destinations. System typography, semantic colors, native controls, and lime
`#C6FF24` as the only non-neutral interface tint remain hard constraints.

## Accepted current-state evidence

1. [iPhone empty Library](01-iphone-empty-library.jpg)
2. [iPad empty Library, dark](02-ipad-empty-library.jpg)
3. [iPad empty Library, light](03-ipad-empty-library-light.png)
4. [iPad manual capture](04-ipad-manual-capture.png)
5. [iPad item detail](05-ipad-item-detail.png)

The screenshots establish visible layout and hierarchy only. They cannot prove
contrast ratios, VoiceOver behavior, focus order, keyboard and pointer support,
hit regions, RTL, Dynamic Type, rotation, Stage Manager, loading, validation,
failure recovery, persistence, or motion. The bottom-right arcs in several
captures are simulator/capture artifacts, not app UI.

## Product-level findings

### Critical

- The iPad shell combines a top-level adaptive tab container, custom
  `availableWidth >= 820` logic, `GeometryReader`, a nested
  `NavigationSplitView`, and accessibility-size navigation changes. Two systems
  are attempting to own adaptation.
- The current iPad Library repeats the same hierarchy through the selected
  Library tab, sidebar title, Home selection, and main Library title while the
  useful content occupies a small part of the canvas.
- Bright lime foreground text on a pale selected surface is visibly weak in
  light mode. Lime must become a small indicator or a filled control with dark
  content, not low-contrast small text.
- Capture is not atomic. Title and category alone defer destination, duplicate
  review, artwork, metadata, and optional Start or Quick Log decisions until
  after saving.
- Item detail duplicates the title and omits visible editing, personal metadata,
  placements, notes/history depth, provenance detail, and destructive actions.

### High

- Library and Pile apply fixed 900-point content caps that waste large-window
  space for collection surfaces.
- Enjoying and Logbook do not use the same coherent iPad content/detail model as
  Library.
- Add, Search, and Settings are not consistently discoverable across roots.
- Empty states describe absence but do not teach the product's value or the
  first complete workflow.
- `ShellRouteView` still exposes incomplete list, data, and settings surfaces.
- Generic `List` and `LabeledContent` composition makes detail screens read as
  scaffolding instead of a finished product.

### Retain

- Typed routing and persistence-neutral view boundaries.
- Core Data recovery behavior until a replacement passes every current gate.
- Native controls, system type, semantic colors, Dynamic Type, RTL, and
  localization contracts.
- Tracker artwork, Quick Log, and the three approved root destinations.
- The black-on-lime primary action treatment when lime is used as a filled
  surface.

## Native UI architecture choices

The current hybrid must not remain. Both coherent choices use Apple containers
and remove custom breakpoints, icon-only accessibility tabs, and
`GeometryReader`-driven navigation selection.

### Choice A, recommended for the selected product model

- Use a normal three-root `TabView`.
- Let Library own one `NavigationSplitView` containing Home, Pile, and Lists.
- Let compact devices collapse it naturally.
- Use `inspector` for contextual item metadata and actions on wide iPad.
- Use `Table` where Logbook or import review needs dense sortable data.

### Choice B

- Keep a top-level `.sidebarAdaptable` tab hierarchy.
- Move Library sources into that top-level hierarchy.
- Do not create a second permanent Library sidebar.

Apple references:

- [Sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars)
- [Layout](https://developer.apple.com/design/human-interface-guidelines/layout)
- [Designing for iPadOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ipados)
- [`inspector`](https://developer.apple.com/documentation/swiftui/view/inspector%28ispresented%3Acontent%3A%29/)
- [`Table`](https://developer.apple.com/documentation/swiftui/table)
- [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)

No custom blur or hand-painted Liquid Glass is approved. Standard SwiftUI
controls should receive the current system appearance.

## Apple framework decisions

| Product area | Decision | Native framework | Reason |
| --- | --- | --- | --- |
| Adaptive shell | Adopt | `TabView`, `NavigationSplitView`, `inspector`, `Table` | Removes duplicated adaptation and supplies compact collapse, keyboard, pointer, sorting, and native selection behavior. |
| Search | Adopt | `.searchable`, scopes/suggestions, Core Spotlight | Core Data remains authoritative; Spotlight is a rebuildable full-library derived index instead of the bounded home snapshot. |
| Artwork | Adopt | `PhotosPicker`, `Transferable` | Out-of-process user selection avoids broad photo-library access. |
| Import/export | Adopt | `UTType`, `Transferable`, `ShareLink`, file importer/exporter | Supplies one versioned self-contained DownTimed package without an App Group or hosted service. |
| File thumbnails | Adopt with import | Quick Look Thumbnailing | Replaces custom preview generation. |
| Scene restoration | Adopt after owner scope decision | `SceneStorage`, `NSUserActivity` | Restore selected tab, source, item ID, and route, never sensitive or unsaved content. |
| Diagnostics | Adopt | `Logger`, `OSSignposter` | Instrument bootstrap, migration, search, import/export, and sync without an external SDK or server. |
| Long user-started work | Adopt when needed | `BGContinuedProcessingTask` | Appropriate for cancellable iOS 26+ import/export work; still requires checkpoints. |
| Maintenance | Conditional | `BGProcessingTask` | Deferrable index maintenance only, never exact timing. |
| Reminders | Conditional on semantics | User Notifications | System-owned local delivery; request permission in context. |
| Barcode/text capture | Conditional | VisionKit `DataScannerViewController` | Native capture UI, but it is not a universal media metadata provider. |
| URL capture | Conditional | Link Presentation | Useful for explicit URL capture, not canonical cross-media metadata. |
| App shortcuts | Later | App Intents | Add Item, Start/Resume, and Quick Log only after routes and writes stabilize. |
| Multiple windows | Later | Multiple `WindowGroup` scenes | Requires proven store concurrency and scene invalidation first. |
| Hosted backend | Reject | Appwrite, Supabase, custom server | Violates the self-contained, no-hosting, no-operations requirement. |
| Custom glass/UI kits | Reject | Third-party or hand-drawn replacements | Duplicates native behavior and increases iPad, accessibility, and lifecycle risk. |
| Runtime analytics SDK | Reject | External analytics/crash service | Native Organizer, TestFlight diagnostics, and OSLog fit the product constraints. |

## Private iCloud choice still requiring proof

Private iCloud is approved as a product capability. Its transport must be chosen
from production-shaped evidence rather than assumption:

1. Current repository direction: explicit `CKSyncEngine` mapping, outbox,
   tombstones, conflicts, account changes, opt-out, and recovery.
2. Apple-managed comparison: `NSPersistentCloudKitContainer` mirroring for the
   existing Core Data store when granular transport control is unnecessary.

Run the same signed-in, signed-out, offline, concurrent-edit, conflict,
deletion, account-switch, device-erase, restore, and opt-out matrix against both
before freezing the schema or production entitlement topology. The current
nonshipping `CKSyncEngine` proof remains the next documented foundation task;
this audit does not silently change that architecture decision.

References:

- [Deciding whether CloudKit is right for your app](https://developer.apple.com/documentation/cloudkit/deciding-whether-cloudkit-is-right-for-your-app)
- [`CKSyncEngine`](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5)

## awesome-ios dependency decisions

The live [awesome-ios](https://github.com/vsouza/awesome-ios) audit compared
candidate source, licensing, maintenance, platform support, native overlap, and
local build/test evidence. The shipping package currently has zero external
dependencies; that remains the default.

| Candidate | Verified result | Decision |
| --- | --- | --- |
| GRDB.swift 7.11.1 | MIT, zero runtime dependencies, active in 2026, iOS 26 simulator build passed. It supplies typed SQLite records, WAL pools, observations, snapshots, migrations, and online backup, but not DownTimed's atomic projection/outbox, protected store-family, recovery, or CloudKit contracts. | One bounded proof before schema freeze only if the owner authorizes reopening the selected Core Data engine. Never replace Core Data without every existing gate passing. |
| CSV.swift 2.5.2 | MIT, zero dependencies, Swift 6 release, host and iOS 26 builds passed, 118 of 118 tests passed. | Adopt only when V1 CSV import/export starts. Pin it and wrap it behind the importer boundary. |
| ZIPFoundation | MIT, zero Apple-platform dependencies, active source, host and iOS 26 builds passed; 129 relevant tests passed and two environment-only filesystem tests could not run. | Adopt only if a standard interoperable ZIP is required. Re-test pinned release 0.9.20 because current validation used newer source. It has no encrypted-ZIP support. |
| AppleArchive | Native compression and encryption in Apple's archive format, not ZIP. | Prefer for private Apple-only backup after encryption and key-recovery policy is decided. |
| Nuke 13.0.6 | MIT, active, zero dependencies, strong remote-image pipeline. | Defer until remote provider artwork, rights, caching, and retention are approved. Current user-selected artwork needs only PhotosPicker and Transferable. |

Rejected or deferred without a proven gap: Realm, SQLite.swift, CoreStore,
CloudCore, FMDB, WCDB, ObjectBox, Alamofire, Moya, Get, Pulse, hosted analytics,
DGCharts, SwiftDate, SFSafeSymbols, Defaults, SwiftQueue, TCA, router/DI kits,
third-party form/tab/layout/animation libraries, ViewInspector, and broad
snapshot-testing adoption.

## Persistence decision requiring owner confirmation

The custom Core Data physical-store subsystem exceeds 12,000 lines and directly
queries private SQLite implementation detail `Z_METADATA.Z_UUID`. That private
schema read must be removed regardless of the selected engine.

Verified choices:

1. Keep Core Data, replace unsupported physical-store inspection with public
   metadata and coordinator APIs, then use staged migration where it satisfies
   the existing recovery contract.
2. Authorize a time-boxed GRDB proof, then switch only if it materially reduces
   code and passes every atomic-write, query, snapshot/export, migration,
   interruption, crash, file-protection, restore/corruption, and iCloud-outbox
   test.

Alpha-data handling is independent and also requires an explicit choice:

1. Preserve every current alpha store through staged migration.
2. Permit one development-store reset only after verified lossless export and
   recovery. No store deletion is authorized by this audit.

Reference: [Performing staged migrations](https://developer.apple.com/videos/play/wwdc2023/10186/).

## Generated visual directions

The first concept set incorrectly assumed portrait as the primary iPad
orientation. The owner rejected that premise because it does not use iPad's
advantage over iPhone. Those portrait concepts are superseded.

The Product Design workflow then generated exactly three screenshot-grounded
`1194 x 834` landscape iPad directions. Landscape is the primary iPad design
target; portrait is an adaptive fallback. The order below is the displayed order
in the owner conversation:

1. Quiet Library: `/Users/binghzal/.codex/generated_images/019f7191-169b-7640-950e-34475e56d4e2/exec-e1e01e49-57df-41be-8043-44023cf33c2e.png`
2. Dense Catalog: `/Users/binghzal/.codex/generated_images/019f7191-169b-7640-950e-34475e56d4e2/exec-63220547-b033-4809-b39c-aa8c85c4d598.png`
3. Continuity First: `/Users/binghzal/.codex/generated_images/019f7191-169b-7640-950e-34475e56d4e2/exec-ea52b80b-9536-4c0c-986d-a657213f302f.png`

These images are concept targets, not implementation evidence. Text, dates,
rights-sensitive artwork, native-control fidelity, exact contrast, accessibility,
and responsive iPhone behavior must be corrected in the selected-direction
specification before implementation.

## Owner decisions before structural implementation

1. Select visual direction 1, 2, or 3, or request a refined hybrid.
2. Select native shell choice A or B after the visual direction is locked.
3. Decide whether global Add defaults to Pile with an editable destination or
   always asks for a destination.
4. Decide Core Spotlight fields and whether any result is visible in system
   Spotlight.
5. Decide scene-restoration scope.
6. Decide launch languages.
7. Decide Trash, deletion, export, backup encryption, and key-recovery policy.
8. Decide alpha-data preservation versus a verified one-time development reset.
9. Decide whether to authorize a bounded GRDB proof or retain Core Data now.
10. Compare managed Core Data mirroring with the current CKSyncEngine direction
    before production topology is frozen.

## Verification state at audit close

- Visible production iPad app relaunched in normal LTR and default text size
  after the isolated accessibility test host was stopped.
- Current package baseline: 687 of 687 tests passed.
- Current complete iPad workspace baseline: 663 logical tests passed, 0 failed,
  0 skipped.
- Current iPhone non-UI workspace baseline: 644 tests passed.
- One current iPhone UI journey remains failing:
  `testManualCaptureCanBecomeEnjoyingAndAQuickLog`.
- A focused accessibility-XXXL iPad screenshot run produced evidence, then the
  Xcode tool timed out after its UI-test runners exited. Exact stale
  `xcodebuild` PID 53512 was terminated; its result bundle was preserved.
