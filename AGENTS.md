# DownTimed workspace instructions

## Active work — resume contract

- Canonical handoff: `docs/agent-handoff.md`
- Active implementation plan:
  `Documentation/Plans/2026-07-15-approved-release-one-foundation.md`
- Before editing code, compare branch, HEAD, and worktree status with the
  handoff snapshot.
- Continue at the handoff's first exact next action and the plan's first
  unfinished task.
- Update both documents before ending a working session.

- This repository is native Swift/SwiftUI only. Do not add a web runtime,
  JavaScript package manager, generated project system, or cross-platform UI.
- Target iPhone and iPad with a minimum deployment target of iOS/iPadOS 26.0.
- Open and build `DownTimed.xcworkspace` with Xcode 27 and Swift 6.
- Keep the Xcode app target thin. Domain, application, and feature code belongs
  in `DownTimedPackage` with directed dependencies and no persistence types in
  views.
- Use system typography, semantic colors, native navigation/tab controls, and
  system appearance. Lime `#C6FF24` is the only non-neutral interface tint.
- Release-one navigation contains exactly Library, Enjoying, and Logbook. Do
  not introduce Player, Planner, CloudKit, App Groups, or entitlements without
  an explicit architecture decision.
- Follow test-driven development for behavior. Run package tests plus the
  workspace test plan through XcodeBuildMCP before claiming completion.
- Never copy code, fonts, artwork, secrets, databases, caches, or generated
  output from `DownTimed-Legacy-Web` unless an explicit migration inventory
  approves the exact file.
