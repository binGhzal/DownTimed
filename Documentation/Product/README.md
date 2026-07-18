# DownTimed Product Specification

Status: normative product requirements; implementation claims require mapped
test evidence.

This is the lean product-document index for the native repository. Target
structure and engineering boundaries are defined in
[Architecture](../Architecture.md); current implementation order is defined in
the [approved release-one foundation plan](../Plans/2026-07-15-approved-release-one-foundation.md).
Current repository and verification state is recorded in the canonical
[agent handoff](../../docs/agent-handoff.md).
The [original native foundation plan](../Plans/native-ios-foundation.md) is
retained as execution history.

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

## Design and implementation authority

Product and domain behavior comes from the locked decisions and normative
contracts in this suite. Apple's current
[Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)
and installed SDK behavior govern native platform semantics. Verified SwiftUI
runtime behavior, executable tests, accessibility evidence, and release gates
prove implementation and release readiness.

Figma is a downstream brainstorming and alignment workbench. It may illustrate
or compare a decided direction, but it cannot resolve a product/domain decision,
override Apple platform behavior, authorize implementation, become a visual
source of truth, or satisfy an implementation or release gate. When Figma
differs from a normative contract or verified native runtime, update the Figma
evidence instead of changing product truth to match it.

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
| [16 Comparator parity evidence ledger](16-comparator-parity-ledger.md) | Atomic comparator outcomes, lifecycle normalization, provenance, and denominator limits |
| [18 iPad experience blueprint](18-ipad-experience-blueprint.md) | Original adaptive iPad composition, workflows, Figma coverage, and validation contract |
| [19 Figma prototype coverage ledger](19-figma-prototype-coverage-ledger.md) | Live Planned/In progress/Verified traceability for required screens, flows, widths, states, accessibility, and open decision gates |
| [20 Sofa and Listy parity gap audit](20-sofa-listy-parity-gap-audit.md) | Current verified contradictions, missing pages, organization/workflow gaps, deliberate exclusions, decision gates, and required parity evidence |
| [21 Approved parity expansion and roadmap placeholders](21-approved-parity-expansion-and-roadmap-placeholders.md) | Approved release-one additions, explicit exclusions, and disconnected later-module records |
| [22 Library organization contract](22-library-organization-contract.md) | Storage-neutral ownership, list, group, Smart List, Pile, tag, and bulk-operation contract |

### Superseded historical decisions

[17 Community architecture and flows](17-community-architecture-and-flows.md)
is a non-normative historical notice. `DEC-COMMUNITY-001` and its requirement,
flow, pseudocode, test, and release-gate namespaces were superseded by
`DEC-PRIVATE-ONLY-001`; they are not destination requirements.

## Locked product boundary

- Apple-native SwiftUI for iPhone and iPad, minimum iOS/iPadOS 26.0.
- One person and one private local-authority library across that person's
  devices. There is no DownTimed account, social graph, community product,
  publication surface, or app-owned backend.
- Personal companions are private contextual references, separate from content
  credits. They work as local names; an optional Contacts association is
  permission-gated and device-local.
- Release one is tracker-first: Library, Enjoying, and Logbook. Player and
  Planner are future projects.
- No widget, control, Share extension, App Group, or related entitlement is
  approved until `DEC-SYSTEM-EXTENSIONS-001` is explicitly resolved.
- Private iCloud uses the approved explicit `CKSyncEngine` adapter, defaults on
  after disclosure, and remains opt-out; the local store is canonical. Opt-out
  is device-only and never changes another device's independently held choice.
- All functional capabilities remain free. Future purchases, if any, are
  cosmetic or voluntary supporter purchases and cannot gate data, sync,
  accessibility, automation, repair, export, or backup behavior.
- Sent lists use versioned recipient-owned packages whose copies never sync.
  An inbound Share Extension/App Group remains deferred.
- The initial custom-field types are text, number, date, link, checkbox,
  single-select, and multi-select. Currency/formula fields, a Pocket-style
  Reader, Ask DownTimed, and Foundation Models integration are deferred.
- Ratings may target an item, tracking session, or LogEvent. Component ratings
  are deferred; `DEC-RATING-001` selects an optional private five-star display
  with half-star increments for the approved targets.
- `DEC-STORE-001` selects Core Data as the local transactional engine. The
  production factory and production schema/private-cloud freeze remain separate
  gates; current V2 evidence is not the final release schema.
- `DEC-LEGACY-STORE-001` treats the prerelease `DownTimedLocal.store` family as
  disposable only after typed detection and explicit deletion review. Its
  presence never triggers migration, deletion, or a replacement first install.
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

The frozen legacy inventories, screenshots, and behavioral models remain in the
[DownTimed-Legacy-Web archive](https://github.com/binGhzal/DownTimed-Legacy-Web)
as historical provenance, not implementation authority.

New evidence gathered specifically for the native product belongs in a dated,
self-contained folder under `Documentation/Research`. It must include its
method, source precedence, evidence limits, contradictions, and product
dispositions. Raw captures do not become normative requirements merely because
they live in this repository.

Current native evidence:

- [2026-07-15 Sofa, Listy, Pocket, and Figma audit](../Research/Competitor-Audit-2026-07-15/README.md)
- [Candidate rundown decision ledger](../Research/Competitor-Audit-2026-07-15/candidate-rundown-decision-ledger.md)
- [Sofa official-source audit](../Research/Competitor-Audit-2026-07-15/sofa-official-source-audit.md)
- [Current Sofa/Listy parity recheck](../Research/Competitor-Audit-2026-07-15/current-parity-recheck/README.md)

The opportunity matrix records coarse dispositions; the parity ledger exposes
atomic evidence and denominator limits. Neither document authorizes copying
competitor trade dress or bypassing an open `DEC-*` gate.
