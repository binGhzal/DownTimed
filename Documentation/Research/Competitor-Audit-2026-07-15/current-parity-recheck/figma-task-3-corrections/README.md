# Figma Task 3 — Contradiction Corrections

<!-- markdownlint-disable MD013 MD060 -->

Evidence date: 2026-07-15 (Asia/Dubai)

Figma: [DownTimed Product Prototype, Section K](https://www.figma.com/design/Y5KzcyAvFffRRKexBgps2b?node-id=233-186578)

Status: structurally and visually verified; not SwiftUI runtime evidence or whole-prototype approval

## Bounded result

Section K now contains 18 connected screen roots and 75 prototype actions. Two
of those actions use Figma's native Back behavior; every other action resolves
to a current destination. The final bounded audit found:

- zero unresolved destinations;
- zero overlapping screen roots;
- zero clipped visible text;
- zero undersized primary mutation targets;
- zero release-one references to global Todo completion, Currency, Formula,
  natural-language Smart List creation, per-list Face ID, hard-blocked unaired
  episodes, or a fake system share interface.

The independent read-only review repeated the 18-root/75-action traversal and
found no blocker. Effective SwiftUI accessibility hit regions, persistence,
idempotent undo, extension lifecycle, and system integration remain runtime
obligations.

The corresponding whole-page recount found 149 screen roots and 1,070 screen
actions. The K00 workbench, chapter-stepper, and Apple-switch harnesses add 35
separate actions, producing 1,105 page actions and 142 unique navigation
destinations, all valid.

## Corrected source surfaces

| Concern | Corrected source evidence | Verified Section K branch |
|---|---|---|
| Todo ownership | `L06`, `L11`, and `L13` now describe completion within the selected Todo List | `K01A`–`K01D` prove sibling isolation, explicit cross-list preview, exact receipt, and undo |
| Ingredient types | `L08` and `ING01` use `Replay Value — Number` | `K02A`–`K02B` show exactly Text, Number, Date, Link, Checkbox, Single Select, and Multi Select, plus the saved Number receipt |
| Unaired episodes | `T04`, `TV02`, `TV03`, and `TV04` use protected-default and reviewed-override language | `K03A`–`K03D` cover default exclusion, explicit inclusion review, committed receipt, changed-provider-date recovery, cancel, and undo |
| Inbound capture | `C07` is explicitly Files/Open In review in the main app | `K04A`–`K04D` separate extension staging, prepared handoff, main-app claim/review, canonical commit, receipt, cancellation, and cleanup |
| Smart Lists | `L07` and `L07B` use templates and inspectable deterministic rules | `K05A`–`K05D` cover method choice, template preview, from-scratch rules, save, receipt, change method, and undo |

## Section K node manifest

| Flow | Screen roots |
|---|---|
| K01 — placement-local Todo completion | `253:85`, `253:156`, `253:750`, `253:832` |
| K02 — approved Ingredient types | `254:509`, `254:602` |
| K03 — protected unaired override | `255:85`, `255:590`, `255:1637`, `255:2053` |
| K04 — Share Extension staging and main-app commit | `257:273`, `257:338`, `257:366`, `257:633` |
| K05 — deterministic Smart List creation | `258:85`, `258:138`, `259:19264`, `258:2520` |

## Visual evidence manifest

- `evidence-section-K.png` is the bounded Section K overview.
- `evidence-K01A.png` through `evidence-K01D.png` cover Todo completion.
- `evidence-K02A.png` and `evidence-K02B.png` cover Ingredient creation.
- `evidence-K03A.png` through `evidence-K03D.png` cover unaired review.
- `evidence-K04A.png` through `evidence-K04D.png` cover the extension/main-app boundary.
- `evidence-K05A.png` through `evidence-K05D.png` cover Smart List creation.
- `compare-L06.png`, `compare-L11.png`, `compare-L13.png`, `compare-L08.png`,
  `compare-ING01.png`, `compare-C07.png`, `compare-L07.png`,
  `compare-L07B.png`, `compare-T04.png`, `compare-TV02.png`,
  `compare-TV03.png`, and `compare-TV04.png` retain the before/after judgments
  at matching source viewports.

The comparison composites contain occasional black canvas artifacts from the
Figma renderer outside the copy being compared. Each corrected source was also
rendered and inspected cleanly on its own before the composite was accepted.
The artifacts are retained and disclosed so the evidence is not silently
retouched.

## Evidence boundary

These files prove current Figma structure, visible copy, layout, and prototype
destinations only. They do not prove native controls, accessibility semantics,
effective hit areas, persistence, cross-device behavior, system extension
entitlements, background execution, or exactly-once runtime mutation.
