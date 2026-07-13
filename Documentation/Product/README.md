# DownTimed Product Specification

Status: normative product requirements; implementation claims require mapped
test evidence.

This is the lean product-document index for the native repository. Target
structure and engineering boundaries are defined in
[Architecture](../Architecture.md); implementation order is defined in the
[native foundation plan](../Plans/native-ios-foundation.md).

The suite is traceable by design:

```mermaid
flowchart LR
  Requirement["DT-* requirement"] --> Flow["FLOW-* journey"]
  Requirement --> Data["DATA-* owner or invariant"]
  Requirement --> Logic["PS-* pseudocode"]
  Requirement --> Access["AX-* accessibility rule"]
  Requirement --> Test["TEST-* acceptance evidence"]
  Test --> Gate["Release gate"]
```

A screenshot, mockup, or compiling screen is not completion evidence.

## Migrated product documents

Only the product documents intentionally carried into the native repository are
indexed here.

| Document | Authority |
|---|---|
| [00 Scope and decisions](00-scope-and-decisions.md) | Locked, rejected, open, prototype-first, and release-blocking product choices |
| [03 Information architecture](03-downtimed-information-architecture.md) | Native surfaces, hierarchy, requirements, and primary journeys |
| [04 Domain and sync](04-downtimed-domain-and-sync.md) | Fact ownership, identity, lifecycle, local authority, and convergence rules |
| [05 Pseudocode](05-downtimed-pseudocode.md) | Use-case algorithms, failures, cancellation, interruption, and recovery |
| [06 Parity and gap matrix](06-parity-gap-matrix.md) | Requirement coverage, exclusions, decisions, and mapped tests |
| [07 Accessibility and platform matrix](07-accessibility-and-platform-matrix.md) | iPhone/iPad adaptation and assistive-technology acceptance rules |
| [08 Test and release strategy](08-test-and-release-strategy.md) | Required automated, manual, privacy, performance, migration, and release evidence |
| [09 DownTimed flow atlas](09-downtimed-flow-atlas.md) | Happy, alternate, failure, offline, cancellation, and recovery flows |
| [15 Comparator opportunity matrix](15-comparator-opportunity-matrix.md) | Adopt/adapt/rescue/spike/reject decisions distilled from comparator research |

## Locked product boundary

- Apple-native SwiftUI for iPhone and iPad, minimum iOS/iPadOS 26.0.
- One person and one private local-authority library across that person's
  devices; no household, roles, shared spaces, or public social graph.
- Release one is tracker-first: Library, Enjoying, and Logbook. Player and
  Planner are future projects.
- Private iCloud and providers are optional adapters, never canonical owners.
- System appearance and native controls are required; lime `#C6FF24` is the
  only interface accent.
- Human-readable export, interoperability files, diagnostic archives, and
  lossless restorable backups are distinct capabilities and must be labeled as
  such.

## Master invariants

1. Stable `LibraryItem` identity is distinct from metadata, placement,
   tracking sessions, and history events.
2. Work, edition/release, season, episode, and media unit identities are
   distinct. External IDs require provider, namespace, entity kind, region, and
   value.
3. Pile/list entries are placements. Filing, completing, hiding, or removing a
   placement does not silently mutate tracking, history, or canonical content.
4. Logbook is a projection of immutable semantic events. Corrections preserve
   lineage; repeats create new sessions/events instead of rewriting old ones.
5. Completion never silently forces 100 percent progress. Partial completion
   and fill-and-finish are explicit separate choices.
6. Every external operation has a stable idempotency key and provenance. A
   retry returns the original logical receipt.
7. Provider metadata is replaceable. User-authored values, accepted identity
   decisions, and history are not overwritten by refresh.
8. Offline edits are first-class. UI success means the local transaction
   committed, not that cloud/provider delivery completed.
9. Import is staged, bounded, reviewable, resumable, count-reconciled,
   cancellation-fenced, and rollback-aware before publication.
10. Archive/Trash preserves history; permanent deletion uses a separate
    Tombstone lifecycle and anti-resurrection barrier.
11. Date semantics—instant, local date, floating date, range, and timezone—are
    represented explicitly rather than converted implicitly.
12. Canonical data remains readable, editable, exportable, and recoverable when
    an adapter is disconnected, unavailable, deprecated, or shut down.
13. Protected-data unavailability is deferred readiness, never proof of an
    empty, corrupt, or migration-failed store.
14. Destructive bulk work previews exact scope, supports cancellation, records
    partial completion, and never claims recovery without a currently verified
    compatible lossless recovery point.
15. Primary tasks remain operable with VoiceOver, Voice Control, Switch
    Control, Full Keyboard Access, largest Dynamic Type, Reduce Motion, Reduce
    Transparency, and Increase Contrast.

## Identifier and traceability rule

Stable prefixes include `DT-*` requirements, `FLOW-*` journeys, `DATA-*`
entities/invariants, `PS-*` pseudocode contracts, `AX-*` accessibility rules,
`TEST-*` acceptance cases, `DEC-*` decisions, and `RISK-*` pre-mortem risks.
Identifiers do not change when headings or implementation names change.

No capability is complete unless its requirement, domain ownership, flow,
pseudocode, accessibility behavior, failure/recovery behavior, and executable
test evidence reconcile. Open `DEC-*` gates remain open; implementation must not
replace them with plausible defaults.

## Archived research policy

Raw Sofa/comparator inventories, screenshots, site captures, and repository
sanity evidence were intentionally not copied into this lean native repository.
They remain quarantined in the sibling `DownTimed-Legacy-Web` archive and are
research provenance, not implementation authority.

The comparator opportunity matrix is the only migrated comparator synthesis.
It retains two provenance pointers to the omitted comparator inventory and Sofa
audit manifest; those references are intentionally non-local and should be
resolved in the legacy archive when auditing the underlying evidence. Do not
copy the raw evidence into this repository merely to make those links local.
