# Inductive Leaf/Branch Term-Formers

> **Release:** patch
> **Landed:** _assigned at land_
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`#inductive` and `#inductiveWritable` already expand to a concrete factory IIFE
(`InductiveKeyPath.leaf` / `.branch` and the writable twins), but they are **declared** as
`any …Element`. Two macros share the name `#inductive` (KeyPath and CasePath), which
defeats type-directed re-expansion (bug `176e874`, learning 2026-07-26). Unannotated
`let` bindings are existentials; protocol-extension `~=` does not apply when the left-hand
side is `any`; parameters of type `InductiveKeyPath.Branch<Blog, Author, some …>` reject
`any Induction`.

This plan replaces those existentials with uniquely named term-formers that **declare
concrete GADT result types**, diagnose hop-count **after** expansion-time identity
cut-elimination, delete the old names in the same land, and leave **zero**
`any InductiveKeyPath*` / `any InductiveWritable*` / `any InductiveCasePath*` in
`Sources/` and `Tests/`. Phase 1 is a load-bearing inference spike: if unannotated
`#inductiveBranch` cannot infer `Next` / `Tail` from the IIFE, the plan **stops**.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Lenses | `#inductive` / `#inductiveWritable` declared `any …Element`; factories only at declared-`Branch` sites | `#inductiveLeaf` / `#inductiveBranch` / writable twins declare `Leaf` / `Branch`; old names gone; no `any InductiveKeyPath*` / `any InductiveWritable*` in `Sources/` or `Tests/` |
| Prisms | CasePath overload of `#inductive` declared `any InductiveCasePathElement` | `#inductiveCaseLeaf` only; CasePath `#inductive` deleted in the same land; no `any InductiveCasePath*` in `Sources/` or `Tests/` |
| Traversals | `#inductiveTraversal` already concrete `Leaf` | unchanged |
| Mixed algebra | `~=` fails when lhs is `any` | extensional operators apply to unannotated concrete formers |

### Unchanged behaviors

- `InductiveKeyPath.leaf(_:)` / `.branch(_:tail:)` and writable twins remain the IIFE spine.
- `@GADT` memberwise `Leaf` / `Branch` constructors (`step:hopID:` / `step:hopID:tail:`) stay.
- `@Lens` attached expansion stays on the token-type spine (`isFreestanding: false`).
- `@Prism` / `@Prism(casePath:)` Layer 1 / Layer 2 output stays.
- `#inductiveTraversal` stays a concrete `InductiveTraversal.Leaf`.
- Extensional `~=` / `>=~` / `<=~` / `>~` / `<~` on **concrete** paths stay.
- `hopID` remains a non-requirement extension on `DependentHop` / `DependentWritableHop`.
- Copyable families stay Copyable. Comparison-time (`HopSequence`) identity cut-elim stays
  deferred (not this plan).
- The labeled manual `step:` / `hopID:` contrast in `BasicExamples.swift` stays.
- Parked example stash (`stash@{0}`) is **not** part of this plan.

---

## Non-Goals

- `#inductiveCaseBranch` and any CasePath multi-hop freestanding former.
- Token-free / IIFE rewrite of `InductiveCasePath` identity (separate future plan).
- `@GADT`-generated `leaf` / `branch` factories.
- Changing the `@Lens` token-type spine.
- Changing `#inductiveTraversal`.
- Comparison-time identity cut-elimination on `components`.
- A deprecation shim that keeps existential `#inductive` shipping.
- `Package.swift` dependency or target changes.
- Unstashing the parked example rewrite.
- Closing classify / prism-operator / example `no-top-level-func` bugs (`848106fa`,
  `09362b22`, `4c96ebfd`).
- A new `CLAUDE.md` hard law for `any InductiveKeyPath*` (Phase 4 is a test gate).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Unannotated `#inductiveBranch` does not infer `Next` / `Tail` (generic skeleton) | High | Phase 1 spike with `InductiveBranchInferenceTests`. Red on the kill rows → **stop the plan**; do not land hop-count or migrations on a dead inference path |
| Hidden `any` in generated helpers, snapshots, or test utilities | Med | Phase 4 repo grep is the gate. Recover by rewriting the helper, never by weakening the grep |
| Snapshot flood when names and declared types change | Med | Re-record only via the documented MacroTesting path (`coding-standards` snapshot rules) |
| Hop-counting CasePath before `Cases` drain treats every 1-hop as 2-hop | Med | Drain uppercase prefix **before** cut-elim and hop-count (spec §3). Fixture: `#inductiveCaseLeaf(\Root1.Cases.direct)` is legal |
| Treating unresolved CasePath hop tokens (`LeftHop`) as a KeyPath inference kill | Med | Classify spike failures. Unresolved hop token is **not** `Next` / `Tail` failure (D10) |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async` / `await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets (see `coding-standards`).
- No unapproved `Package.swift` dependency edits.
- No `nonisolated(unsafe)` / `@unchecked Sendable` unless a step documents why (existing
  IIFE `_H{n}` structs may keep the documented `@unchecked Sendable` they already emit).
- Freestanding expression macros must have **unique** names. Never overload
  `@freestanding(expression)` `#inductive`.
- Factory methods stay lowercase `leaf` / `branch`. No new `AnyInductive*` types.
- Typealiases `InductiveKeyPathElement` / `InductiveWritableKeyPathElement` /
  `InductiveCasePathElement` may remain if never used as existentials.
- Feature branch never stages `plans/INDEX.md`.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Unique concrete term-formers, not an overloaded `#inductive` | Overloading a freestanding name defeats type-directed re-expansion; declared `any` boxes unannotated lets | (a) keep one `#inductive` and change only the declared result; (b) unique names + concrete `Leaf` / `Branch` results | (b) — same pattern as `#inductiveTraversal`; closes `176e874` |
| D2 | Hard-delete old names in the same land | A CasePath-only leftover `#inductive` is the same foot-gun | (a) deprecation shim returning `any`; (b) delete KeyPath first, CasePath later; (c) delete both names in one land | (c) — no existential former remains; no intermediate `master` with CasePath-only `#inductive` |
| D3 | Expansion-time identity cut-elim, then hop-count | The expander does **not** cut-elim today; Vision claims it does | (a) hop-count raw `KeyPathExprSyntax` components; (b) drop `self`, restore one `self` if empty, then count | (b) — `\Root.self` and `\Root.self.prop` are Leafs; IIFE is built from the cut-elim list |
| D4 | CasePath is Leaf-only this plan | Multi-hop CasePath needs hop tokens the freestanding expander cannot invent | (a) ship `#inductiveCaseBranch`; (b) Leaf only; multi-hop stays `@Prism` / manual `Branch` | (b) — hop-token failure is not `Next` / `Tail` inference |
| D5 | Zero `any` in `Sources/` and `Tests/` | User scope: remove use of `any InductiveKeyPath` (and writable / case-path twins) | (a) constructors only; (b) public API only; (c) whole `Sources/` + `Tests/` | (c) — grep gate; typealiases may remain unused as existentials |
| D6 | Phase 1 is a hard stop | If inference fails, later phases ship a worse API than factories | (a) fold spike into Phase 2; (b) spike first, stop on red | (b) |

### D1 — Unique concrete term-formers

`#inductiveTraversal` already proves the working shape: unique name plus declared
`Leaf<Root, Value>`. `#inductiveLeaf` follows that. `#inductiveBranch` adds `Next` /
`Tail` that are **not** parameters of `KeyPath<Root, Value>` — those must come from
type-directed re-expansion of a unique name into the IIFE.

```swift
@freestanding(expression)
public macro inductiveLeaf<Root, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> InductiveKeyPath.Leaf<Root, Value> =
    #externalMacro(module: "OpticsMacros", type: "InductiveLeafMacro")

@freestanding(expression)
public macro inductiveBranch<Root, Next, Value, Tail: InductiveKeyPath.Induction>(
    _ keyPath: KeyPath<Root, Value>
) -> InductiveKeyPath.Branch<Root, Next, Tail>
where Tail.Root == Next, Tail.Value == Value =
    #externalMacro(module: "OpticsMacros", type: "InductiveBranchMacro")
```

Writable twins take `WritableKeyPath` and return `InductiveWritableKeyPath.Leaf` /
`.Branch`, bound with `#externalMacro(module: "OpticsMacros", type: "InductiveWritableLeafMacro")`
and `InductiveWritableBranchMacro`. CasePath this plan is Leaf-only:

```swift
@freestanding(expression)
public macro inductiveCaseLeaf<Root, Value>(
    _ casePath: CasePath<Root, Value>
) -> InductiveCasePath.Leaf<Root, Value> =
    #externalMacro(module: "OpticsMacros", type: "InductiveCaseLeafMacro")
```

### D2 — Same-land deletion

Delete all of:

```swift
public macro inductive<Root, Value>(…) -> any InductiveKeyPathElement<…>
public macro inductiveWritable<Root, Value>(…) -> any InductiveWritableKeyPathElement<…>
public macro inductive<Root, Value>(…) -> any InductiveCasePathElement<…>
```

Leaving any of these keeps an `any Induction` former or leaves the name `#inductive`
alive as a CasePath-only trap.

### D3 — Cut-elim then hop-count

The expander treats `self` as an ordinary component today (`\Blog.self.owner` is a
2-hop Branch). This plan **adds** expansion-time cut-elim; it does not pretend the
IIFE already does it.

| Written literal | After cut-elim | Former |
|---|---|---|
| `\Blog.name` | `[name]` | Leaf |
| `\Blog.self` | `[self]` | Leaf |
| `\Blog.self.owner` | `[owner]` | Leaf |
| `\Blog.owner.displayName` | `[owner, displayName]` | Branch |

CasePath drain of uppercase prefix (`Cases`) runs **before** cut-elim and hop-count.
`\Root1.Cases.direct` is hop-count 1. Empty remainder after drain is today's `SelfHop`
identity Leaf, not an error.

### D4 — No `#inductiveCaseBranch`

A 2+-hop CasePath literal on `#inductiveCaseLeaf` is a diagnostic pointing at `@Prism`
`*Path.value` or a manual `InductiveCasePath.Branch`. Snapshot
`#inductive(\Root1.Cases.branch.left)` emitting `PathHopID(LeftHop.self)` is
**unresolved hop token**, not a KeyPath-style inference kill.

### D5 — Zero existential uses

Phase 4 greps `Sources/` and `Tests/` for `any InductiveKeyPath`,
`any InductiveKeyPathElement`, `any InductiveWritable`, and `any InductiveCasePath`.
A hit is a failed phase, not a Should-fix. Vision / DocC wait for Phase 5.

### D6 — Spike can kill the plan

Phase 1 red on the kill rows (generic skeleton, annotation required, lhs still
existential) means stop. Do not implement hop-count gates or example migration on
that path.

---

## Architectural Notes

Freestanding KeyPath / Writable pipeline: parse (`KeyPathLiteralParsingPass`) →
`cutEliminateIdentityHops` (drop `self`; empty → restore one `self`) → hop-count gate →
`InductiveKeyPathExprBuildPass` (`isFreestanding: true`) on the **cut-eliminated** list.

Freestanding CasePath pipeline: argument walk → `drainUppercasePrefix` (existing helper,
not the `@Lens` `SelfHop` identity-branch) → `cutEliminateIdentityHops` → hop-count
(expected `.leaf` only) → emit from the already-drained remainder.

Plugin types (names illustrative): `InductiveLeafMacro`, `InductiveBranchMacro`,
`InductiveWritableLeafMacro`, `InductiveWritableBranchMacro`, `InductiveCaseLeafMacro`.
No `InductiveCaseBranchMacro`. Existing `InductiveMacro` / `InductiveWritableMacro` /
`InductiveCasePathMacro` become shared helpers or are deleted with the old names.

Omit-the-result-type and `some Protocol` on the freestanding declaration were already
tried and failed (spec "Experiments already run"). Do not re-propose them.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Unannotated `#inductiveBranch` infers `Next` / `Tail` | 1 | File-local `Blog` / `Author` + `readAuthorField` | `InductiveBranchInferenceTests` |
| Five concrete macros exist | 2 | Declare + expand; cut-elim; hop-count | snapshots + hop-count diagnostics |
| Old names gone; call sites renamed | 3 | Delete macros; rewrite `#inductive(` / `#inductiveWritable(` | compile + snapshots |
| Zero `any` in `Sources/` + `Tests/` | 4 | Sweep + grep gate | `ZeroAnyInductiveExistentialTests` or script |
| Docs / skills / CHANGELOG | 5 | Vision, DocC, skill prose, close `176e874` | `/context-review` |
| Land-ready commit | 6 | Commit & Tag | no feature-branch tag |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [ ] not-started |
| phase-2 | [ ] not-started |
| phase-3 | [ ] not-started |
| phase-4 | [ ] not-started |
| phase-5 | [ ] not-started |
| phase-6 | [ ] not-started |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

### Goal

Superseded. The inference spike is Phase 1. This node is not implemented.

> Judge: exempt — housekeeping phase has no testable unit.

### Checklist

- [x] No work on this node (spike lives in Phase 1)

---

## Phase `phase-1` — [ ]

> **Depends on:** phase-0

### Goal

Prove that unannotated `#inductiveBranch` infers `Next` / `Tail` from the IIFE; stop the
plan if it does not.

### Interfaces

- **Consumes:** existing `#inductive` expander IIFE; `InductiveKeyPath.leaf` / `.branch`
- **Produces:** `InductiveBranchInferenceTests` (and a temporary `#inductiveBranch`
  declaration if the spike cannot hook the existing expander otherwise)

### Prerequisites

Prior plan `2026-08-11-keyed-hop-identity-metatype-factories` landed (`0.4.26`).

### Judge

- `unannotatedLet_infersBranchBlogAuthorLeaf` — `let p = #inductiveBranch(\Blog.owner.displayName)`
  has type `InductiveKeyPath.Branch<Blog, Author, InductiveKeyPath.Leaf<Author, String>>`
- `readAuthorField_acceptsUnannotatedBranch` — copied from
  `TypeConstrainedFunctionExamples.swift`; compiles without a type annotation
- `threeHop_infersNestedBranch` — unannotated 3-hop infers nested `Branch`
- `unannotatedLets_supportExtensionalMatch` — `p ~= q` compiles for two unannotated lets

These must fail (RED) before the spike implementation and pass (GREEN) after. A red
**generic skeleton** or **annotation required** on the first two rows **stops the plan**.

> Classify a CasePath hop-token failure separately. It is not a KeyPath kill (D4).

### Steps

1. Add `Tests/InductiveMacroTests/InductiveBranchInferenceTests.swift` with a **file-local**
   `Blog` / `Author` (do not depend on `ExampleModels` layout) and a
   `readAuthorField(_:)` constraint matching the example helper.
2. Declare a spike `#inductiveBranch` (unique name, concrete `Branch` result) wired to the
   existing freestanding IIFE. Do **not** delete `#inductive` yet. Do **not** add hop-count
   gates yet.
3. Run the Judge rows. If the kill rows stay red, write the stop reason in the phase
   handoff and **do not start Phase 2**.
4. Optional in this spike only: writable Branch sibling; `#inductiveCaseLeaf` 1-hop.
   Neither is a KeyPath kill criterion.

### Checklist

- [ ] `InductiveBranchInferenceTests` exists and the four Judge rows are GREEN
- [ ] Kill-row classification recorded (inference vs hop-token)
- [ ] Old `#inductive` / `#inductiveWritable` still present (deletion is Phase 3)
- [ ] Verified by — `InductiveBranchInferenceTests`
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-2` — [ ]

> **Depends on:** phase-1

### Goal

Ship the five unique macros with concrete `Leaf` / `Branch` results, expansion-time
identity cut-elim, and hop-count diagnostics.

### Interfaces

- **Consumes:** Phase 1 inference result; `KeyPathLiteralParsingPass`;
  `InductiveKeyPathExprBuildPass`; `drainUppercasePrefix`
- **Produces:** `#inductiveLeaf`, `#inductiveBranch`, `#inductiveWritableLeaf`,
  `#inductiveWritableBranch`, `#inductiveCaseLeaf`; `cutEliminateIdentityHops`;
  hop-count diagnostics

### Prerequisites

Phase 1 checklist all `[x]`. Phase 1 kill rows GREEN.

### Judge

- Snapshot: `#inductiveLeaf(\Blog.title)` expands to `InductiveKeyPath.leaf(_H0.self)`
- Snapshot: `#inductiveBranch(\Blog.owner.displayName)` expands to
  `branch(_H0.self, tail: leaf(_H1.self))`
- Snapshot: `#inductiveLeaf(\Blog.self.owner)` equals `#inductiveLeaf(\Blog.owner)`
  (one `_H0`)
- Diagnostic: `#inductiveLeaf` on a 2-hop path after cut-elim points at `#inductiveBranch`
- Diagnostic: `#inductiveBranch` on a 1-hop path after cut-elim points at `#inductiveLeaf`
- Diagnostic: `#inductiveCaseLeaf(\Root1.Cases.branch.left)` after drain is 2-hop → error
- Compile: `#inductiveCaseLeaf(\Root1.Cases.direct)` is a legal Leaf

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. Declare the five `public macro`s in `Sources/InductiveKeyPath/Macros.swift` and
   `Sources/InductiveCasePath/Macros.swift`. Register plugin types. Do not delete old
   names in this phase if that would break in-repo call sites (Phase 3 owns deletion).
   Prefer adding the new names beside the old ones for one phase if the build requires it.
2. Implement `cutEliminateIdentityHops`: drop components named `self`; if the list is
   empty, restore a single `self`.
3. KeyPath / Writable: parse → cut-elim → hop-count → IIFE from the cut-elim list.
4. CasePath: walk → `drainUppercasePrefix` → cut-elim → hop-count (`.leaf` only) → emit.
   Empty-after-drain remains today's `SelfHop` identity Leaf.
5. Diagnostics (error, on the expansion node), parallel to
   `InductiveTraversalMacroDiagnostic.requiresSingleHop`:

   ```text
   `#inductiveLeaf` requires a 1-hop path after identity cut-elimination; use `#inductiveBranch`
   `#inductiveBranch` requires a 2+-hop path after identity cut-elimination; use `#inductiveLeaf`
   `#inductiveCaseLeaf` supports a single hop after Cases/identity drain; multi-hop CasePath uses @Prism or a manual Branch
   ```

6. Record MacroTesting snapshots for Leaf, Branch, writable twins, cut-elim Leaf, and
   the three diagnostics.

### Checklist

- [ ] Five macros declared with concrete `Leaf` / `Branch` results
- [ ] IIFE built from the cut-eliminated component list
- [ ] CasePath drain runs before hop-count
- [ ] No `#inductiveCaseBranch`
- [ ] Verified by — Phase 2 snapshots + hop-count diagnostics in `Tests/InductiveMacroTests`
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-3` — [ ]

> **Depends on:** phase-2

### Goal

Remove `#inductive` / `#inductiveWritable` from both modules and rewrite every in-repo
call site in the same phase so no intermediate tree exports a leftover `#inductive`.

### Interfaces

- **Consumes:** Phase 2 formers
- **Produces:** no `public macro inductive` / `inductiveWritable`; rewritten examples,
  tests, and snapshots

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- `rg 'macro inductive[<(]' Sources/` is empty (no `inductive` / `inductiveWritable`
  declarations)
- In-repo `#inductive(` / `#inductiveWritable(` call sites are gone
- Example `readAuthorField` / `readPostField` accept `#inductiveBranch(...)`
- CasePath 1-hop sites use `#inductiveCaseLeaf`; multi-hop CasePath examples stay on
  `@Prism` / manual `Branch`

> These must fail (RED) before the rewrite and pass (GREEN) after.

### Steps

1. Delete the three old `public macro` declarations and their plugin entries.
2. Rewrite every `#inductive(` / `#inductiveWritable(` site to the matching Leaf / Branch
   former (hop-count after the same cut-elim rules).
3. Convert CasePath **1-hop** sites only. Leave multi-hop CasePath examples on `@Prism` /
   manual `Branch`.
4. Keep the labeled manual `step:` / `hopID:` contrast in `BasicExamples.swift`.
5. Do **not** pop `stash@{0}`.
6. Re-record snapshots that still mention `#inductive` / `#inductiveWritable`.

### Checklist

- [ ] No `public macro inductive` or `inductiveWritable`
- [ ] KeyPath / Writable examples and tests use the new formers
- [ ] CasePath 1-hop sites use `#inductiveCaseLeaf` only
- [ ] Verified by — compile of example targets + updated `Tests/InductiveMacroTests`
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-4` — [ ]

> **Depends on:** phase-3

### Goal

Leave zero `any InductiveKeyPath*` / `any InductiveWritable*` / `any InductiveCasePath*`
in `Sources/` and `Tests/`.

### Interfaces

- **Consumes:** Phase 3 tree
- **Produces:** rewritten helpers / tests that no longer form those existentials; a
  mechanical grep gate

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- Repo grep over `Sources/` and `Tests/` for `any InductiveKeyPath`,
  `any InductiveKeyPathElement`, `any InductiveWritable`, and `any InductiveCasePath`
  has **zero** hits
- Typealiases `InductiveKeyPathElement` / `InductiveWritableKeyPathElement` /
  `InductiveCasePathElement` remain only if they are never written as existentials

> These must fail (RED) before the sweep and pass (GREEN) after. Do not weaken the grep.

### Steps

1. Enumerate every hit. Rewrite each site to a concrete `Leaf` / `Branch`, a generic
   `some Induction` parameter, or a borrowed-witness entry that does not spell the
   forbidden existential.
2. Add a test or script (preferred: a Swift Testing suite that shells out or a
   `Tests/` fixture driven by an existing helper) that fails the phase if a hit
   reappears. If a script is added under `.claude/`, it is brew bash 5 only.
3. Docs under `Vision.md` are **out of this phase** (Phase 5).

### Checklist

- [ ] Zero grep hits in `Sources/` and `Tests/`
- [ ] Mechanical gate committed
- [ ] Verified by — the Phase 4 grep gate
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-5` — [ ]

> **Depends on:** phase-4

### Goal

Finalise the public constructor surface, update documentation and skills, record
CHANGELOG, and close bug `176e874`.

### Prerequisites

Phase 4 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Audit `Sources/` — `public` on the five new macros; no leftover `public` on deleted names.
2. DocC on each new former: concrete result type, hop-count-after-cut-elim, sibling name
   on mismatch. `#inductiveCaseLeaf` must say multi-hop stays `@Prism` / manual `Branch`.
3. Rewrite `Vision.md` / `VisionSupplement.md` constructor examples. Replace existential
   `#inductive` and any stale `AnyInductiveKeyPath` snippet presented as current API.
4. Update `inductive-keypath` and `swift-macro-expert`. Update
   `vision-consistency-review` dispatch prompt if it still expects `#inductive` → `any`.
5. Confirm README Reference Documents and any CLAUDE.md overview-table rows that name
   constructor APIs still match the new formers, or record N/A if those tables do not
   list `#inductive`.
6. No new skills. This plan only updates existing skills (`inductive-keypath`,
   `swift-macro-expert`, `vision-consistency-review`). Do not invoke `skill-creator`.
7. Remove stale `#inductive` / `#inductiveWritable` / `any InductiveKeyPathElement`
   constructor references from CLAUDE.md if present; otherwise N/A.
8. Run `/context-review`; resolve all Must-fix items before proceeding.
9. Add CHANGELOG entries for Phases 1–5. **Removed:** `#inductive`, `#inductiveWritable`
   (both modules) and their `any …Element` constructor types. Update the Evolution-series
   overall-progress table in `CHANGELOG.md` for this plan.
10. Close git-bug `176e874` only after the new names are the only constructors.
11. Do not close `848106fa`, `09362b22`, or `4c96ebfd` unless a Phase 5 edit fully
    resolves that bug.

### Checklist

- [ ] All new public macros have DocC comments
- [ ] Vision.md reflects current API (no existential `#inductive` as shipped constructor)
- [ ] README / CLAUDE.md reference-doc rows updated, or explicit N/A
- [ ] New skills created via `skill-creator` — N/A (this plan only updates existing skills)
- [ ] Stale skill / constructor references removed from CLAUDE.md, or explicit N/A
- [ ] Skills updated (`inductive-keypath`, `swift-macro-expert`, `vision-consistency-review` as needed)
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] CHANGELOG entries added for all phases; Removed section lists old macros
- [ ] CHANGELOG Evolution-series overall-progress table updated for this plan
- [ ] Bug `176e874` closed
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-6` — [ ]

> **Depends on:** phase-5

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not
created here — it is computed at land from the header `Release:` kind and origin's max
tag (Plan 3.2 / 3.8).

### Prerequisites

Phase 5 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed. Never stage `plans/INDEX.md`.
3. Commit with message naming the plan **label**, not an invented version:

   ```text
   Plan 2026-08-12-inductive-leaf-branch-term-formers · Phase 6 — Commit & Tag

   Concrete #inductiveLeaf / #inductiveBranch (and writable / CasePath Leaf) term-formers
   replace existential #inductive / #inductiveWritable. Sources/ and Tests/ contain no
   any InductiveKeyPath* / any InductiveWritable* / any InductiveCasePath*.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch for the release.

### Checklist

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label and release kind
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

None. Interview Groups A–G closed. Phase 1 remains in this plan (hard stop), not a
separate spike PR.
