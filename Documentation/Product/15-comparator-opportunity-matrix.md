# Comparator Opportunity Matrix

Status: product decision input, not implementation status
Reference date: 2026-07-15 (Asia/Dubai)
DownTimed boundary: private local-authority app on iPhone/iPad with no
DownTimed account, social graph, community service, or app-owned backend

## Decision vocabulary

| Disposition | Meaning |
|---|---|
| Adopt | The user value fits the current DownTimed boundary and should enter the native roadmap. |
| Adapt | Preserve the task, replace account/privacy/sync/persistence semantics with DownTimed contracts. |
| Rescue | Prioritize as a migration/continuity path because source loss or shutdown is material. |
| Spike | Verify feasibility, terms, device behavior, or data fidelity before promising it. |
| Reject | Do not copy; it conflicts with the private/local boundary or creates disproportionate risk. |

## Complete coarse-parent disposition

Every broad comparator parent from the
[frozen comparator feature inventory](https://github.com/binGhzal/DownTimed-Legacy-Web/blob/a7dafba947f77e867a902b17a21964a7e7814fc3/docs/product/12-comparator-feature-inventory.md)
receives exactly one disposition here. This is not an atomic feature count; the
[parity evidence ledger](16-comparator-parity-ledger.md) records decomposition
and evidence limits.

| Comparator capability ID | Disposition | DownTimed authority | Decision and acceptance boundary |
|---|---|---|---|
| `SIMKL-IDENTITY-001` | Reject | `DT-SHELL-003`, `DT-SYNC-001` | Do not require a product account or public profile; launch into the local library. |
| `SIMKL-LIBRARY-001` | Adapt | `DT-LIB-001`–`DT-LIB-010` | Keep cross-media tracking, but separate content identity, list placement, and consumption events. |
| `SIMKL-TRACK-001` | Adopt | `DT-TRACK-001`–`DT-TRACK-008`, `DT-TV-001`–`DT-TV-005` | One-tap episode/status work is valuable; preserve corrections, rewatches, and offline mutation identity. |
| `SIMKL-DISCOVER-001` | Adapt | `DT-SHELL-002`, `DEC-SEARCH-001` | Show local results first and label provider discovery; do not make remote search the library gate. |
| `SIMKL-LISTS-001` | Adopt | `DT-LIB-005`–`DT-LIB-009` | Keep rich sorted views and custom lists with inspectable rules and no duplicate canonical entries. |
| `SIMKL-RELEASES-001` | Adopt | `DT-PLAN-001`–`DT-PLAN-003`, `DT-PLAN-007` | Next episode/release calendar and reminders are high-value private engagement features. |
| `SIMKL-METADATA-001` | Adapt | `DEC-META-001`, `DATA-PROVIDER-SNAPSHOT-001` | Cache replaceable ratings/releases with provenance; user history remains independent. |
| `SIMKL-SOCIAL-001` | Reject | `DEC-PRIVATE-ONLY-001` | Public profiles, followers, public reviews, and activity feeds conflict with the private-only product boundary. |
| `SIMKL-IMPORT-001` | Rescue | `DT-DATA-002`, `DT-DATA-003` | Add a versioned Simkl adapter with dry-run, confidence, exceptions, idempotency, and rollback. |
| `SIMKL-EXPORT-001` | Adopt | `DT-DATA-004`–`DT-DATA-007` | Full documented export and lossless backup stay free; avoid web-only/tier-conflicting portability. |
| `SIMKL-SYNC-001` | Adapt | `DT-SYNC-001`, `DT-SYNC-003`, `DT-SYNC-010` | Optional adapter only; declare direction, provenance, coordinator, conflicts, and exit path. |
| `SIMKL-BUSINESS-001` | Adapt | `DEC-BUSINESS-001`, `DT-SYS-008` | Preserve sustainable supporter and cosmetic options without gating any functional capability. |
| `SIMKL-PRIVACY-001` | Reject | `DT-SYNC-002`, `DT-NOTE-001` | Reject public-by-default and private-profile paywall; keep local/private as the default. |
| `SIMKL-PLATFORM-001` | Spike | `DT-SHELL-001`–`DT-SHELL-006`, `TEST-SHELL-001`–`TEST-SHELL-008` | Do not copy an unverified old layout; prove current physical-device compact/regular behavior. |
| `KONSENSUS-IDENTITY-001` | Reject | `DEC-PRIVATE-ONLY-001` | DownTimed has no product account; private iCloud continuity follows the person's Apple account without a DownTimed identity. |
| `KONSENSUS-LIBRARY-001` | Adopt | `DT-LIB-001`–`DT-LIB-010`, `DT-TV-001`–`DT-TV-005` | Dense counts, Up Next, history, ratings, services, collections, and Wrapped are useful projections. |
| `KONSENSUS-TRACK-001` | Adopt | `DT-TRACK-001`–`DT-TRACK-008`, `DT-TV-001`–`DT-TV-005`, `DT-RATING-001`–`DT-RATING-003` | Adopt fast episode completion and fractional ratings with explicit events and correction. |
| `KONSENSUS-DISCOVER-001` | Adapt | `DT-SHELL-002`, `DEC-SEARCH-001` | Separate Search from Explore and preserve local-first failure behavior. |
| `KONSENSUS-LISTS-001` | Adopt | `DT-LIB-005`–`DT-LIB-009` | Persistent library destinations and counts work well at regular width. |
| `KONSENSUS-RELEASES-001` | Adopt | `DT-PLAN-001`–`DT-PLAN-003`, `DT-PLAN-007` | Upcoming, recently aired, and TBA lanes map cleanly to replaceable release projections. |
| `KONSENSUS-METADATA-001` | Adapt | `DEC-META-001`, `DATA-PROVIDER-SHADOW-001` | Keep ratings, trailers, and availability as provider data with timestamp and region. |
| `KONSENSUS-SOCIAL-001` | Reject | `DEC-PRIVATE-ONLY-001` | Profiles, follows, public reviews, and activity feeds are intentionally outside DownTimed. |
| `KONSENSUS-IMPORT-001` | Rescue | `DT-DATA-001`–`DT-DATA-003` | TV Time import validates the need for a dedicated Migration Center and exact loss report. |
| `KONSENSUS-EXPORT-001` | Adopt | `DT-DATA-004`–`DT-DATA-007` | Differentiate with standalone documented export and verified round-trip backup. |
| `KONSENSUS-SYNC-001` | Adapt | `DT-SYNC-007`–`DT-SYNC-010` | Trakt/Letterboxd-style connectors need explicit direction, delete policy, verification, and disconnect retention. |
| `KONSENSUS-BUSINESS-001` | Adapt | `DEC-BUSINESS-001`, `DT-SYS-008` | Optional supporter or cosmetic purchases may signal trust; StoreKit may never gate behavior or alter canonical meaning. |
| `KONSENSUS-PRIVACY-001` | Reject | `DEC-PRIVATE-ONLY-001`, `DT-SYNC-002`, `TEST-PRIVACY-001`–`TEST-PRIVACY-013` | Do not copy stale policy/SDK ambiguity; publish a current data map, prohibit sale, and keep private history private. |
| `KONSENSUS-PLATFORM-001` | Adopt | `DT-SHELL-004`, `TEST-SHELL-001`–`TEST-SHELL-008` | Use a true compact reveal and regular persistent sidebar; add keyboard, pointer, drag/drop, and multiwindow proof. |
| `TVTIME-IDENTITY-001` | Reject | `DT-SHELL-003`, `DT-DATA-004` | A server account must never be the only usable copy or the only exit path. |
| `TVTIME-LIBRARY-001` | Adapt | `DT-LIB-001`–`DT-LIB-010`, `DT-TV-001`–`DT-TV-005` | Keep unified shows/movies/anime tracking while making the local event ledger authoritative. |
| `TVTIME-TRACK-001` | Adopt | `DT-TV-002`–`DT-TV-005`, `DT-RATING-001`–`DT-RATING-003` | Episode completion, emotions, and character reactions can inform private annotations; only semantic history is canonical. |
| `TVTIME-DISCOVER-001` | Adapt | `DEC-SEARCH-001`, `DT-SHELL-002` | Trending/genre/status discovery is useful but must fail independently of local tracking. |
| `TVTIME-LISTS-001` | Adopt | `DT-LIB-005`–`DT-LIB-009`, `DEC-LIST-PACKAGE-001`, `DEC-SYSTEM-EXTENSIONS-001` | Unlimited private lists and posters are useful. Sharing means only a versioned independent-copy list package; widgets remain separately decision-gated. |
| `TVTIME-RELEASES-001` | Adopt | `DT-PLAN-001`–`DT-PLAN-007` | Upcoming and availability alerts are strong retention features without requiring social infrastructure. |
| `TVTIME-METADATA-001` | Adapt | `DEC-META-001`, `DATA-EXTERNAL-ID-001` | Preserve multiple IDs and reconcile episode changes instead of binding history to one catalogue. |
| `TVTIME-SOCIAL-001` | Reject | `DEC-PRIVATE-ONLY-001` | Groups, comments, follows, reactions, and feeds require a social service that DownTimed intentionally does not have. |
| `TVTIME-IMPORT-001` | Rescue | `DT-DATA-001`, `FLOW-DT-IMPORT-TV-001` | Treat the official GDPR archive as urgent rescue input and retain source evidence. |
| `TVTIME-EXPORT-001` | Rescue | `DT-DATA-004`, `DT-DATA-005` | Add in-app validation guidance and a shutdown deadline warning without fabricating availability. |
| `TVTIME-SYNC-001` | Reject | `DT-SYNC-001`–`DT-SYNC-003` | Reject cloud-only authority; optional sync replicates a usable local store. |
| `TVTIME-BUSINESS-001` | Adapt | `DEC-BUSINESS-001` | Avoid server-heavy operating obligations; all functionality remains free and only separately approved cosmetics or supporter purchases may be sold later. |
| `TVTIME-PRIVACY-001` | Reject | `DT-SYNC-002`, `TEST-PRIVACY-001`–`TEST-PRIVACY-013` | No ad/audience-enrichment model, tracking IDs, or public activity by default. |
| `TVTIME-PLATFORM-001` | Spike | `TEST-SHELL-001`–`TEST-SHELL-008`, `TEST-AX-001`–`TEST-AX-012` | The live portrait/landscape shell is not enough; verify real device, accessibility, and multitasking behavior. |
| `SOFATIME-IDENTITY-001` | Adapt | `DT-SHELL-003`, `DT-SYNC-001`–`DT-SYNC-011` | Local/account/iCloud choices are useful, but DownTimed keeps one local authority and optional adapters. |
| `SOFATIME-LIBRARY-001` | Adopt | `DT-LIB-001`–`DT-LIB-010`, `DT-TV-001`–`DT-TV-005` | Watch, lists, archive, notes, ratings, and rewatches align with the current domain. |
| `SOFATIME-TRACK-001` | Adopt | `DT-TV-001`–`DT-TV-005`, `DT-TRACK-001`–`DT-TRACK-008` | Fast Up Next, watched state, notes, reminders, and stats should share one event command layer. |
| `SOFATIME-DISCOVER-001` | Adapt | `DEC-SEARCH-001`, `DT-SHELL-002` | Rich rails and filters are useful; remote editorial payloads remain replaceable while community payloads are rejected. |
| `SOFATIME-LISTS-001` | Adopt | `DT-LIB-005`–`DT-LIB-009` | Personal lists, saved filters, service views, and automatic lists map to physical/derived list ownership. |
| `SOFATIME-RELEASES-001` | Adopt | `DT-PLAN-001`–`DT-PLAN-007` | Weekly calendar and reminders should be private, locally schedulable projections. |
| `SOFATIME-METADATA-001` | Adapt | `DEC-META-001`, `DATA-PROVIDER-SNAPSHOT-001` | Keep streaming availability, trailers, cast, seasons, and reviews replaceable and region-tagged. |
| `SOFATIME-SOCIAL-001` | Reject | `DEC-PRIVATE-ONLY-001` | Follows, comments, reactions, and public activity require a social service and are intentionally excluded. Independent list-copy files are data transfer, not social publication. |
| `SOFATIME-IMPORT-001` | Rescue | `DT-DATA-001`–`DT-DATA-003` | Support its documented TV Time/Letterboxd/IMDb/Sofa archive inputs through one adapter manifest. |
| `SOFATIME-EXPORT-001` | Adapt | `DT-DATA-004`–`DT-DATA-007` | Provide explicit schema, progress, result receipt, verification, and round-trip distinction. |
| `SOFATIME-SYNC-001` | Adapt | `DT-SYNC-001`–`DT-SYNC-011` | Multiple simultaneous providers require provenance, one coordinator, preview, conflict resolution, and undo. |
| `SOFATIME-BUSINESS-001` | Adapt | `DEC-BUSINESS-001`, `DT-SYS-008` | Optional cosmetics or supporter purchases may build trust; tracking, organization, automation, Stats, import/export, and restore all remain free. |
| `SOFATIME-PRIVACY-001` | Reject | `DEC-PRIVATE-ONLY-001`, `TEST-PRIVACY-008` | Do not add accounts or social behavior, and do not rely on stale policy or unverified App Store labels. |
| `SOFATIME-PLATFORM-001` | Adapt | `DT-SHELL-004`, `TEST-SHELL-001`–`TEST-SHELL-008` | Keep responsive content density, replace the stretched floating tab bar with regular-width source/detail navigation. |
| `LETTERBOXD-IDENTITY-001` | Reject | `DT-SHELL-003`, `DT-SYNC-002` | Do not require a public/search-indexed profile to use the library. |
| `LETTERBOXD-LIBRARY-001` | Adapt | `DT-LIB-001`–`DT-LIB-010`, `DATA-LOG-EVENT-001` | Combine catalog identity with a private immutable diary/event ledger. |
| `LETTERBOXD-TRACK-001` | Adopt | `DT-TRACK-001`–`DT-TRACK-008`, `DT-RATING-001`–`DT-RATING-003`, `DT-NOTE-001` | Watched date, rewatch, half-step ratings, tags, notes, and corrections are a strong history model. |
| `LETTERBOXD-DISCOVER-001` | Adapt | `DEC-SEARCH-001`, `DT-SHELL-002` | Films/reviews/lists/editorial can be optional remote discovery, never the local library gate. |
| `LETTERBOXD-LISTS-001` | Adopt | `DT-LIB-005`–`DT-LIB-009` | Unlimited private lists, cloning as duplication, filters, and watchlist availability are useful. |
| `LETTERBOXD-RELEASES-001` | Adopt | `DT-PLAN-001`–`DT-PLAN-003`, `DT-PLAN-007` | Availability notifications and service filters fit provider-tagged release projections. |
| `LETTERBOXD-METADATA-001` | Adapt | `DEC-META-001`, `DATA-EXTERNAL-ID-001` | Retain Letterboxd/TMDB/IMDb IDs and match confidence without making Letterboxd authoritative. |
| `LETTERBOXD-SOCIAL-001` | Reject | `DEC-PRIVATE-ONLY-001` | Public profiles, follows, feeds, comments, and synchronized social lists are outside DownTimed. A sent list is an independent recipient-owned file copy. |
| `LETTERBOXD-IMPORT-001` | Adapt | `DT-DATA-002`, `DT-DATA-003` | Remove the 1 MB/no-undo limitations with resumable dry-run, field-loss report, and rollback. |
| `LETTERBOXD-EXPORT-001` | Adopt | `DT-DATA-004`, `DT-DATA-005` | Export deleted/history records where policy allows and distinguish human-readable from lossless backup. |
| `LETTERBOXD-SYNC-001` | Reject | `DT-SYNC-001`–`DT-SYNC-003` | Do not use server/account sync as the canonical store; any connector is optional and reversible. |
| `LETTERBOXD-BUSINESS-001` | Adapt | `DEC-BUSINESS-001`, `DT-SYS-008` | Keep unlimited tracking, Stats, and functional customization free; only separately approved cosmetic themes or supporter purchases may be offered, with no third-party ads. |
| `LETTERBOXD-PRIVACY-001` | Reject | `DT-NOTE-001`, `TEST-PRIVACY-001`–`TEST-PRIVACY-013` | Default local/private; no public watched status leak or partial privacy mode that still exposes diary facts. |
| `LETTERBOXD-PLATFORM-001` | Adopt | `DT-SHELL-004`, `TEST-SHELL-001`–`TEST-SHELL-008` | Target true phone-like narrow split and expanded regular grids, proven on current physical devices. |

## Sofa baseline refreshed in the native repository

The [2026-07-15 competitor evidence report](../Research/Competitor-Audit-2026-07-15/README.md),
its [official-source audit](../Research/Competitor-Audit-2026-07-15/sofa-official-source-audit.md),
and the [platform workflow recheck](../Research/Competitor-Audit-2026-07-15/platform-parity-recheck/README.md)
now control current Sofa claims. The legacy 219-row inventory, 26-flow atlas,
and behavioral pseudocode remain frozen historical research, not current-app
proof or implementation authority.

The refreshed audit used the subscribed iPhone app through iPhone Mirroring
and retained 214 state captures. It establishes these current visible outcomes:

- Lists → Enjoying → Player → Planner → Logbook is Sofa's observed tab order;
  Search is a transient global surface, not a tab.
- Pile, groups, Todo/Collection/Smart Lists, custom categories, Ingredients,
  layouts, sort/group/filter, item detail, and bulk actions are live-visible.
- five tracking modes, Enjoying smart views, partial finish, repeat/log-again,
  TV seasons/episodes, dates, spoilers, configuration, Up Next, non-contiguous
  watches, and grouped TV history are live-visible. A successful
  watched-through-here result is not proven.
- Logbook filters, backdating, notes, repeat occurrences, Stats, insights, and
  category views were inspected under the subscribed account. The earlier
  paywall-blocked Stats claim is superseded.
- Data Management visibly separates third-party import, readable export,
  backup import, manual/automatic backup, and backup history. None of those
  controls proves file fidelity or recovery by visibility alone.

The broad iPhone capture does not expose its exact patch. A fresh App Store
state showed 5.2.1 and `Open`, while the installed Mac Catalyst bundle is
exactly 5.2.1 (828). Neither establishes iPhone/Mac parity, and comparator
iPadOS behavior was not captured. `DEC-IPAD-DESIGN-001` makes that a closed
evidence boundary rather than a product-design dependency. Entitlement behavior under a genuinely free
account, cross-device convergence, destructive restore, import fidelity,
podcast playback, external Share Extension capture, widgets, and Shortcuts/Siri
also remain unverified. Current 5.2 release notes override older pricing/help
where they conflict; the report retains every known contradiction instead of
choosing whichever source is convenient.

## Product thesis after comparison

DownTimed should be the tracker that continues to work when every comparator is
offline, sold, shut down, rate-limited, logged out, or changes its catalogue.
The differentiator is not fewer features; it is trustworthy ownership wrapped
around the strongest daily-use patterns.

```mermaid
flowchart LR
  A["Local library and immutable events"] --> B["Up Next and Enjoying"]
  A --> C["Lists, Planner, Logbook, stats"]
  A --> D["Free export and verified backup"]
  E["Optional provider adapters"] --> A
  A --> F["Private iCloud replication"]
  E --> G["Provenance and conflict journal"]
  D --> H["Migration Center and shutdown exit"]
  A --> COPY["Versioned independent list-copy files"]
  REJECT["Rejected architecture"]:::reject --> J
  REJECT --> K
  REJECT --> SOCIAL
  J["Cloud-only canonical private state"]:::reject
  K["Paywalled functionality"]:::reject
  SOCIAL["Accounts, profiles, follows, comments, and feeds"]:::reject
  classDef reject fill:#3a2020,stroke:#b55,color:#fff,stroke-dasharray:5 5
```

## Approved tracker-first implementation order

`DEC-SCOPE-001` is decided as Approach A. Player and Planner remain modeled
roadmap products, not release-one implementation dependencies.

1. **Release-one durable vertical slice:** local library, The Pile and regular
   lists, one end-to-end tracking mode, Enjoying, immutable Logbook event,
   readable export, lossless backup/restore contract, local persistence, and
   protected-data lifecycle.
2. **Release-one Migration Center:** TV Time rescue first, then Sofa, Letterboxd, Trakt,
   Simkl, IMDb, generic CSV/text; dry-run and rollback are mandatory.
3. **Release-one tracker completion:** Enjoying/Up Next, corrections, rewatches,
   ratings, notes, category/list filters, and local-first search.
4. **Provider abstraction:** metadata IDs/snapshots, region-aware availability,
   Trakt adapter, provenance, one elected provider-sync device, conflicts, and
   disconnect retention.
5. **Native iPad proof:** source/content/detail, multiwindow scene state,
   keyboard, pointer, drag/drop, multi-selection, bulk actions, and Stage
   Manager tests.
6. **Ecosystem completion:** private iCloud replication, system search,
   Shortcuts/App Intents, widgets, and independent list-package transfer enter
   only after their own privacy, durability, accessibility, and recovery gates.
7. **Optional support:** separately approved cosmetic themes or supporter
   purchases may arrive later; every functional capability remains free.
8. **Post-release roadmap:** sequence Planner and Player only after the tracker
   slice passes its data, sync, migration, accessibility, and iPad release gates.

## Explicit non-goals retained

- any DownTimed account, public profile, social graph, Community service,
  implicit publication, comments, follows, reactions, or activity feed;
- ads, cross-company tracking, audience enrichment, or sale of activity data;
- a DownTimed email/password account for the private library;
- cloud/provider availability as a prerequisite for browsing or editing;
- undocumented one-way/two-way sync, silent delete propagation, or hidden
  provider authority;
- compatibility badges as substitutes for physical-device/accessibility proof.
