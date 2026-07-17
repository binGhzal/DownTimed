# Superseded Community Architecture — Historical Notice

- Status: **superseded and non-normative**
- Superseded: 2026-07-15
- Current authority: `DEC-PRIVATE-ONLY-001`

This file formerly specified an optional DownTimed community account and
service under `DEC-COMMUNITY-001`. That proposal is no longer part of the
product architecture, roadmap, parity target, or release plan. The decision ID
is retained for traceability and must not be reused for a different meaning.

## Decision lineage

- `DEC-COMMUNITY-001` was superseded by `DEC-PRIVATE-ONLY-001`.
- `DT-COMMUNITY-*`, `FLOW-DT-COMMUNITY-*`, `PS-COMMUNITY-*`,
  `TEST-COMMUNITY-*`, and `RG-COMMUNITY` are retired namespaces. Their former
  requirements, flows, pseudocode, tests, and gates are non-normative.
- Historical detail remains available through repository history and dated
  research evidence. It must not be copied into implementation as latent
  account, publication, moderation, relationship, or backend capability.

## Current boundary

DownTimed is a private, single-person, local-first app. It has no DownTimed
account, social graph, community product, publication surface, shared library,
or app-owned service backend. Private iCloud replication, replaceable metadata
or Trakt adapters, and recipient-owned file transfer remain permitted because
they do not create DownTimed social authority or synchronized cross-person
state.

Personal companions are private contextual references governed by
`DEC-COMPANION-001`; they are not accounts, content credits, or shared
participants. A sent list is an independent recipient-owned copy governed by
`DEC-LIST-PACKAGE-001`; sender and recipient copies never synchronize.

Any future proposal to reverse this boundary requires a new explicit product
decision. It may not silently reactivate this superseded decision or any retired
identifier.
