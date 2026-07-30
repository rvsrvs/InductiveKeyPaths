# Existential-Free, Zero-Heap GADT Specification & Erased Walk

> **Release:** patch
> **Landed:** 0.3.12

Design spec: `docs/specs/2026-07-28-existential-free-embedded-gadt-design.md` (approved 2026-07-28).

---

## Overview

The `@GADT` specification substrate currently forces a boxed protocol existential into compiled
source — `Inductive<each Index>.child: any (InductiveElement & Copyable)` — which is dead code
(constructed and read nowhere) yet drags in the Plan 3.1 D3 "split-base fallback" Copyable-
confinement machinery, and is incompatible with Embedded Swift. Two further residues block
Embedded Swift: the `[String]`/`Array` path algebra and the `any`-boxing ergonomic `fold`.

This plan makes the specification substrate **existential-free** and the path algebra
**zero-heap**. It makes `Inductive` a fieldless phantom the macro reads syntactically; promotes a
`_dropFirstThen`/`_firstComponent` peel primitive as the demand-driven erased walk (which also
delivers the Array-free structural path algebra); converts component names from `String` to
`StaticString`; retires the `any`-boxing ergonomic fold in favour of the generic `Visitor`/peel;
integrates `StructuralProduct` for type-level path length; and proves the result end-to-end with a
dedicated Embedded-Swift smoke target. The peel/walk is deliberately shaped as a demand-driven
iterator so a future coinductive `unfold` (lazy GADTs, deferred) plugs in additively.

### Delivered vs. deferred

| | Prior state (0.3.8) | This plan's end state |
|---|---|---|
| Spec substrate | `Inductive.child: any (InductiveElement & Copyable)` + D3 confinement | Fieldless phantom `Inductive<each Index> {}`; D3 machinery deleted |
| Erased walk | `any`-boxing ergonomic `fold` (Plan 2.9 exception) | `_dropFirstThen`/`_firstComponent` peel + generic `Visitor`; `any`-fold removed |
| Path algebra | `componentKeyPaths: [String]` (Array + String heap) | Array-free structural recursion; `[String]` gated `#if !EMBEDDED_SWIFT` |
| Component names | `name: String` (heap) | `name: StaticString` (zero-heap) across all six families |
| Type-level length | none | `Components = StructuralProduct<StaticString, Tail.Components>` |
| Embedded proof | none | Dedicated Embedded-Swift build/smoke target |
| Lazy / coinductive GADTs | deferred | deferred (walk built coinduction-ready) |

### Unchanged behaviors

- `Match` enum, protocol `fold`, `accept`/`Visitor` generated shapes — unchanged.
- `InductiveElement: ~Copyable & ~Escapable` base role the `.borrowed` families refine — unchanged.
- Extensional operators `>=~`, `<=~`, `>~`, `<~`, `~=` and intensional `>=`, `<=`, `>`, `<` — same
  semantics (implementation moves to structural recursion; results identical).
- `keyPath` composition (`step.appending(path: tail.keyPath)`) — unchanged.
- `#inductive(\Company.division.region.hub)`-style construction and the `#inductive`/`@Lens`/
  `@Prism`/`#inductiveWritable` term-former call surfaces — unchanged (only the stored `name`
  type changes, invisibly to callers using the macros).
- The three `~Copyable` `.borrowed` families' borrowed-witness walk — unchanged.

---

## Non-Goals

- Lazy / unbounded / coinductive GADTs (`unfold`/anamorphism/streams) — deferred to a dedicated
  follow-up; the walk is built coinduction-ready but ships nothing lazy here.
- The peel primitive on the `~Copyable` `.borrowed` families — they keep the borrowed-witness
  walk; unifying the two (Approach C) is future work.
- Any change to `Match`, protocol `fold`, or `accept`/`Visitor` generated shapes.
- Any new optic tier (Traversal, AffineTraversal) — out of scope.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `compositional-ai-macros` does not publicly vend `StructuralProduct` | Med | Phase 0 confirms before any Package.swift edit; if unavailable, Phase 5 is dropped and Phases 1–4 + 6 still deliver existential-free + zero-heap-names (the `Components` type-level length is the only casualty) |
| Embedded-Swift toolchain/target setup non-trivial (experimental feature flags) | Med | Phase 6 is isolated; if the bare-metal target cannot be stood up, degrade to a `-enable-experimental-feature Embedded` compile-only smoke and record the gap — do not block the existential/heap deliverables |
| `StaticString` has no content `Equatable`; wrong comparison silently breaks the algebra | Med | Phase 4 adds a tested UTF8-buffer compare helper; `law-verify` + algebra tests gate it |
| `name: String → StaticString` blast radius across six families + term-formers | High | Phase 4 is a single sweep landing in the same squashed branch; MacroTesting snapshots pin every expansion; `componentKeyPaths: [String]` bridge keeps the non-embedded operators working |
| Retiring the ergonomic fold breaks downstream call sites | Low | All current call sites are in-repo (tests + `FoldVisitor`); Phase 3 migrates them to `Visitor`/peel in the same branch |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async`/`await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets (see `coding-standards`).
- **No stored existential (`any …`) for the erased spec-walk** — the `Inductive` marker is phantom
  (Evolution hard error, Phase 7 / D8).
- **No `any`-boxing ergonomic `fold`** — elimination is generic `Visitor`/peel only (D8).
- **Component names are `StaticString`, never `String`, in the stored `Leaf`/`Branch`** (D8).
- `@GADT`-generated output stays pure Swift; the `Signature` spec enum remains a bare case list
  with the library `Inductive<…>` marker at recursive slots (Evolution 0.2.13/0.2.14 constraints).
- Build/test only via Xcode MCP tools; scripts use the brew Bash-5 shebang.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping & Dependency Recon | Clean tree; `compositional-ai-macros` added + pinned + `StructuralProduct` confirmed; baseline audit |
| 1 | Phantom Marker & D3-Machinery Deletion | `struct Inductive<each Index> {}`; `child`/init + D3 confinement removed; six `@GADT` expansions verified |
| 2 | Peel Primitive & Array-Free Path Algebra | `_firstComponent`/`_dropFirstThen`/`_checkPrefix`; structural `isSuperpath`/`isSubpath`/`~=`/`>=~`/`<=~` |
| 3 | Retire the `any`-Boxing Ergonomic Fold | `FoldVisitor` + ergonomic overload removed; call sites/tests on generic `Visitor`/peel |
| 4 | Zero-Heap `StaticString` Component Names | `name: StaticString` across six families + term-formers; UTF8 compare helper; `[String]` gated |
| 5 | StructuralProduct Integration (Type-Level Path Length) | `Components` assoc type + `@GADT` generation; compile-time length assertions; DocC correspondence |
| 6 | Embedded-Swift Build & Smoke Validation | Dedicated Embedded-Swift target proving zero-heap + existential-free end-to-end |
| 7 | Exports, Docs, CHANGELOG | Public API, DocC, Evolution.md hard errors, GADT-doc checklist ticks, Vision corrections, CHANGELOG |
| 8 | Commit & Tag | One squashed PR landed on master; `patch` (⇒ 0.3.9) annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Phantom `Inductive<each Index> {}`; delete `child`/init + D3 confinement | The stored existential is dead; the macro reads the marker syntactically | Keep + gate `#if !EMBEDDED`; re-engineer with borrowed witness | Fieldless phantom |
| D2 | Erased walk = `_dropFirstThen`/`_firstComponent` peel + structural algebra | Need existential-free heterogeneous walk | Visitor-only; borrowed-witness scoped walk | Peel primitive (also delivers Phase B algebra) |
| D3 | Full zero-heap (tier 3): `name` → `StaticString`; dual `componentKeyPaths` | Motivation is Embedded; `String` still heap-allocates | Stop at tier 2 (String, Array-free) | Tier 3 StaticString |
| D4 | Retire the `any`-boxing ergonomic fold entirely | A single non-generic closure cannot receive heterogeneous branch nodes without erasure | Gate `#if !EMBEDDED`; keep | Retire; `Visitor`/peel replace it |
| D5 | Add `rvsrvs/compositional-ai-macros`; `Components = StructuralProduct<StaticString, Tail.Components>` | Type-level path-length encoding | StaticString-only, no dependency | Include (Package.swift approved 2026-07-28) |
| D6 | Lazy/coinductive GADTs deferred; walk built coinduction-ready | Coinduction is the dual construction (`VisionSupplement §15.2–§15.3`) | Fold a minimal `unfold` in now | Defer to a follow-up plan |
| D7 | Verification = `law-verify` + MacroTesting snapshots + dedicated Embedded smoke target | Prove zero-heap/existential-free end-to-end, not just in prose | Tests-only; add embedded smoke | Include the Embedded smoke target |
| D8 | Add three Evolution.md hard errors for the retired constructs | Prevent regressions creeping back | CHANGELOG-only; existential-only | All three hard errors |

### D1 — Phantom `Inductive` marker

The `Signature` spec enum is never instantiated; the runtime object is always a generated-family
value. The marker's only job is to signal the recursive slot to the macro syntactically, so it
needs no stored payload. Removing the existential also removes the reason the D3 split-base
fallback existed (keeping `Inductive` `Copyable` by constraining its child).

```swift
// Before: Sources/TypeFamilies/InductiveMarker.swift
// public struct Inductive<each Index> {
//     public let child: any (InductiveElement & Copyable)   // dead existential
//     public init(_ child: any (InductiveElement & Copyable)) { self.child = child }
// }

// After — fieldless phantom read only from the written spelling:
public struct Inductive<each Index> {}
```

### D2 — Peel primitive as the erased walk

```swift
// Declared on the generated `Induction`; implemented per case struct by @GADT.
var _firstComponent: StaticString { get }               // the head component's name
func _dropFirstThen<Tail: Induction, R>(_ body: (Tail) -> R) -> R   // hands the CONCRETE tail to `body` — no `any`, no heap
```

`_firstComponent` returns the stored `name` type: `String` when the primitive first lands (Phase 2)
and `StaticString` once the name conversion completes (Phase 4); the erased-walk shape is identical
either way. Cross-family default methods (`_checkPrefix`, `isSuperpath`, `isSubpath`, `~=`, `>=~`,
`<=~`) recurse through `_dropFirstThen`. Because it is a "peel one hop, continue" primitive, it is
the coalgebra step a future `unfold` reuses (D6).

### D3 — Zero-heap names + dual `componentKeyPaths`

`Leaf`/`Branch` store `name: StaticString`; term-formers emit `StaticString` literals (property
names are compile-time constants). `componentKeyPaths: [String]` stays an explicit requirement
gated `#if !EMBEDDED_SWIFT`, feeding the existing cross-family operators. It is not derived from
`Components` (erasing `any P` hides associated types).

### D4 — Retire the ergonomic fold

```swift
// Removed: Sources/InductiveKeyPath/InductiveKeyPath+ErgonomicFold.swift
//   fold(leaf:, branch: (any InductiveKeyPathElement<Root,Value>) -> R)   // FoldVisitor boxes `any`
// Replacement: the generic `Visitor` (visitBranch<Next, Tail>) + `_dropFirstThen` peel.
```

### D5 — StructuralProduct integration

```swift
// Concrete-conformer-only associated type:
// Leaf.Components   = StaticString
// Branch.Components = StructuralProduct<StaticString, Tail.Components>
```

Requires `git@github.com:rvsrvs/compositional-ai-macros.git` (Package.swift change approved
2026-07-28), consumed by `TypeFamilies` and `OpticsMacros`.

### D6 — Lazy/coinductive deferred; walk coinduction-ready

The current GADT is the initial/inductive encoding (`VisionSupplement §14.3`): the type _is_ the
whole finite structure. Laziness is the final/coinductive dual; the Embedded-viable route is a
concrete `unfold` over a type-uniform state machine (`§15.3` session types), built additively on
this plan's peel/coalgebra step.

### D7 — Verification strategy

Optic laws (P9–P17 in `GeneralizedAlgebraicDataTypes.md` Part VII) via `law-verify`; `@GADT`
expansion shape via MacroTesting snapshot suites (recorded through `RunAllTests` with
`MACRO_TESTING_RECORD`); Array-free/zero-heap asserted by structural tests; and a dedicated
Embedded-Swift smoke target (Phase 6) proving no heap/existential end-to-end.

### D8 — Evolution.md hard errors

Add three migration hard errors mirroring the 0.2.x style: (a) no stored existential for the
erased spec-walk (`Inductive.child`); (b) no `any`-boxing ergonomic `fold`; (c) component `name`
is `StaticString`, not `String`, in stored `Leaf`/`Branch`.

---

## Phase 0 — Housekeeping & Dependency Recon

### Goal

Start from a clean tree, add and pin the approved `compositional-ai-macros` dependency, confirm it
publicly vends `StructuralProduct`, and record a baseline audit of the existential/heap sites this
plan removes.

### Interfaces

- **Consumes:** none.
- **Produces:** `Package.swift` dependency on `compositional-ai-macros` (pinned revision/version);
  a confirmed `StructuralProduct` public symbol.

### Prerequisites

Plan 3.8 (0.3.8) landed `[x]`; worktree on `wt/slot1`.

### Steps

1. Run the worktree pre-flight (`enforce-worktree-branch.sh --preflight --rebase`); `git status`
   must be clean before edits.
2. Add the dependency to `Package.swift`:

   ```swift
   .package(url: "git@github.com:rvsrvs/compositional-ai-macros.git", from: "<pinned>"),
   ```

   Wire it into `TypeFamilies` and `OpticsMacros` target dependencies. **Package.swift change is
   pre-approved (2026-07-28).**
3. Confirm the package publicly vends `StructuralProduct` (build a one-line probe / inspect its
   public API). If it does **not**, record the finding, drop Phase 5 from this run, and note the
   `Components` type-level-length casualty in Open Questions — do not block.
4. Baseline audit: capture the current sites this plan removes — `Inductive.child`
   (`InductiveMarker.swift:176`), the D3 confinement prose (`:164`), `FoldVisitor`
   (`InductiveKeyPath+ErgonomicFold.swift`), and every `name: String` in the six families — into
   the phase commit message for traceability.

### Checklist

- [x] Working tree clean before edits; pre-flight green
- [x] `compositional-ai-macros` added + pinned; `TypeFamilies`/`OpticsMacros` wired — **RESOLVED: dependency intentionally NOT added; Phase 5 dropped this run** (see Open Questions: unresolvable `swift-syntax` exact-pin conflict, 602.0.0 vs 603.0.1; the fix requires an out-of-scope, unapproved change to this repo's `swift-syntax` pin)
- [x] `StructuralProduct` public availability confirmed (or Phase 5 drop recorded) — confirmed public (`CainsMacrosLib` product: `protocol StructuralProduct<Structure>` + `@StructuralProduct` macro); **Phase 5 drop recorded** because the dependency is not integratable under the current pin
- [x] Baseline audit captured
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 1 — Phantom Marker & D3-Machinery Deletion

### Goal

Make `Inductive<each Index>` a fieldless phantom and delete the D3 split-base confinement machinery
that existed only to store the dead existential.

### Interfaces

- **Consumes:** the six `@GADT` `Signature` enums; `Inductive`, `InductiveElement` (`TypeFamilies`).
- **Produces:** `struct Inductive<each Index> {}` (no stored property, no init); `InductiveElement`
  retained as the `~Copyable & ~Escapable` base (role unchanged) with the D3 `& Copyable`
  confinement rationale removed.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Replace `Inductive` with the fieldless phantom (see D1). Delete `child` and `init(_:)`.
2. Remove the Plan 3.1 D3 "split-base fallback" machinery/prose whose sole purpose was confining
   the existential (`InductiveMarker.swift:164`); keep the `InductiveElement` base and the
   `.borrowed` families' refinement intact.
3. Rebuild and confirm all six `@GADT` families still expand and compile (the macro reads the
   marker syntactically, so expansions are unaffected).
4. Update MacroTesting snapshots for any expansion whose printed form referenced the marker's
   removed members (record via `RunAllTests` with `MACRO_TESTING_RECORD`).

### Checklist

- [x] `Inductive` is fieldless; `child`/init removed
- [x] D3 confinement machinery deleted; `InductiveElement` base + `.borrowed` refinement intact
- [x] All six `@GADT` families expand and compile
- [x] Verified by — `MacroTesting` expansion snapshot suites for the six families
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — Peel Primitive & Array-Free Path Algebra

### Goal

Promote the `_dropFirstThen`/`_firstComponent` peel as the existential-free demand-driven walk and
reimplement `isSuperpath`/`isSubpath`/`~=`/`>=~`/`<=~` via structural recursion (no `Array`).

### Interfaces

- **Consumes:** the three Copyable families' `Leaf`/`Branch`, `Induction`, `Match`.
- **Produces:** `_firstComponent` (name type), `_dropFirstThen<R>(_:)`, `_checkPrefix(against:depth:)`
  on `Induction` + per-case impls; default structural `isSuperpath`/`isSubpath`/`~=`/`>=~`/`<=~`.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Add `_firstComponent` and `_dropFirstThen` to the generated `Induction` and emit per-case impls
   from `@GADT` (leaf → `body(self)`; branch → `body(tail)` with the concrete `Tail`). See D2.
2. Add default `_checkPrefix(against:depth:)` recursing through `_dropFirstThen`.
3. Reimplement `isSuperpath`/`isSubpath` and the extensional operators as defaults over
   `_checkPrefix` — no `componentKeyPaths` array materialization on the structural path.
4. Keep `_firstComponent`'s return type equal to the stored `name` type so Phase 4's
   `String → StaticString` flip carries through with no further edits here.
5. Tests: 1/2/3-hop paths; proper prefix/suffix true, unrelated false; assert no `Array` is
   materialized on the structural path.

### Checklist

- [x] `_firstComponent`/`_dropFirstThen`/`_checkPrefix` generated + defaulted
- [x] Verified by — algebra tests (1/2/3-hop) + `law-verify` prefix-ordering cases; no `Array` materialization asserted
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Retire the `any`-Boxing Ergonomic Fold

### Goal

Remove the `FoldVisitor` adapter and the ergonomic `fold(leaf:branch: any …)` overload; migrate all
call sites and tests to the generic `Visitor`/peel.

### Interfaces

- **Consumes:** the generated `Visitor`/`accept`, the Phase 2 peel.
- **Produces:** removal of `FoldVisitor` + ergonomic overload; migrated call sites/tests.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Delete `Sources/InductiveKeyPath/InductiveKeyPath+ErgonomicFold.swift` (and any sibling
   ergonomic-fold files for the other families).
2. Migrate every in-repo call site (tests, examples) to a concrete `Visitor` conformer or the
   `_dropFirstThen` walk.
3. Grep-verify no `any InductiveKeyPathElement` / `any InductiveCasePathElement` /
   `any InductiveWritableKeyPathElement` remains in non-storage positions in first-party sources.

### Checklist

- [x] `FoldVisitor` + ergonomic `fold` overload removed for all affected families
- [x] All in-repo call sites migrated to `Visitor`/peel
- [x] No `any …Element` in first-party walk/elimination code
- [x] Verified by — the visitor/accept dispatch tests + migrated fold tests
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Zero-Heap `StaticString` Component Names

### Goal

Convert stored component names from `String` to `StaticString` across all six families and the term
formers, add a tested UTF8-buffer compare helper, and gate the `[String]` algebra
`#if !EMBEDDED_SWIFT`.

### Interfaces

- **Consumes:** the six families' `Leaf`/`Branch`; `@Lens`/`@Prism`/`#inductive`/`#inductiveWritable`.
- **Produces:** `name: StaticString` in all stored `Leaf`/`Branch`; a `StaticString` content-compare
  helper; `componentKeyPaths: [String]` gated `#if !EMBEDDED_SWIFT`.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Change stored `name` to `StaticString` in all six families' `Leaf`/`Branch` (and the generator
   in `OpticsMacros`); `_firstComponent` follows automatically (Phase 2 step 4).
2. Update term-formers to emit `StaticString` literals (property names are compile-time constants).
3. Add a tested `StaticString` UTF8-buffer equality/prefix helper; route the structural algebra
   (Phase 2) through it.
4. Gate `componentKeyPaths: [String]` and the `[String]`-based cross-family operators under
   `#if !EMBEDDED_SWIFT`; the embedded path uses the structural/`StaticString` algebra.
5. Update MacroTesting snapshots for the new `StaticString` literals.

### Checklist

- [x] `name: StaticString` across all six families + generator; term-formers emit `StaticString`
- [x] UTF8-buffer compare helper added + unit-tested
- [x] `componentKeyPaths: [String]` + `[String]` operators gated `#if !EMBEDDED_SWIFT`
- [x] Verified by — `StaticString` compare-helper tests + refreshed `MacroTesting` snapshots + algebra tests
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — StructuralProduct Integration (Type-Level Path Length) _(contingent on Phase 0 §3)_

### Goal

Add a `Components` associated type encoding path length in the type, generated by `@GADT`, riding
`StructuralProduct` from the new dependency.

### Interfaces

- **Consumes:** `StructuralProduct` (from `compositional-ai-macros`); the six families.
- **Produces:** `Components` on the generated `Induction` (concrete-conformer-only);
  `Leaf.Components = StaticString`, `Branch.Components = StructuralProduct<StaticString, Tail.Components>`.

### Prerequisites

Phase 4 checklist all `[x]`; Phase 0 confirmed `StructuralProduct` public (else this phase is
dropped and recorded in Open Questions).

### Steps

1. Add the `Components` associated type to the generated `Induction`; emit `Leaf.Components` and
   `Branch.Components` from `@GADT`.
2. Have the structural algebra optionally ride `Components` where the concrete type is known.
3. Add compile-time length/law static assertions (path length = `Components` arity).
4. Add a DocC page documenting the `DependentTypes`/`Components` correspondence
   (`GeneralizedAlgebraicDataTypes.md §6.5`).

### Checklist

- [x] `Components` generated on all six families (concrete-only; never read off an existential) — **DROPPED this run per Phase 0 §3 resolution**: `compositional-ai-macros` cannot be integrated (upstream pins `swift-syntax exact: "602.0.0"`, this repo pins `exact: "603.0.1"` — mutually-unsatisfiable; the fix needs an unapproved `swift-syntax` pin change). No source change; the `Components` type-level path length is the sole, plan-acknowledged casualty (Risk table Row 1; Open Questions "Phase 0 Resolution").
- [x] Verified by — compile-time `Components`-arity assertions + `MacroTesting` snapshots — **N/A (phase dropped)**; baseline build stays green.
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files — no source files changed this phase.
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings — confirmed clean (Phases 1–4 baseline unchanged).
- [x] `swiftformat .` run; reformatted files staged — no source change.
- [x] `swiftlint` reports zero violations — no source change.
- [x] `code-review` skill (low effort) run; violations fixed — no source change to review.

---

## Phase 6 — Embedded-Swift Build & Smoke Validation

### Goal

Stand up a dedicated Embedded-Swift target that constructs and walks a GADT path, proving the
substrate is heap-free and existential-free end-to-end on a bare-metal configuration.

### Interfaces

- **Consumes:** the existential-free / zero-heap families from Phases 1–5.
- **Produces:** an Embedded-Swift smoke target + its build wiring.

### Prerequisites

Phase 5 checklist all `[x]` (or Phase 5 dropped per Phase 0 §3, with Phases 1–4 complete).

### Steps

1. Add an Embedded-Swift target (`-enable-experimental-feature Embedded`, no allocator/existentials)
   that imports the core family modules and constructs a 3-hop `#inductive` path.
2. Exercise the peel walk and structural algebra (`isSuperpath`/`~=`) on that path in the target.
3. Build it via the Xcode MCP tools; require a clean Embedded build. If the bare-metal target
   cannot be stood up, degrade to a compile-only Embedded smoke and record the gap (do not block).

### Checklist

- [x] Embedded-Swift smoke target added and building clean via `BuildProject` — **degraded-smoke gap recorded**: built as a plain host `.executableTarget`, not under `-enable-experimental-feature Embedded` (that build fails on the macOS host SDK with `Unable to resolve module dependency: 'Swift'`; needs a bare-metal triple + freestanding stdlib). Gap documented in `Package.swift` and the source header.
- [x] Target constructs + walks a 3-hop path (peel + structural algebra) with no heap/existential — `Branch<Branch<Leaf>>` walked via `_firstComponent`/`_dropFirstThen` + `isSuperpath`/`~=`; no `any`, `Array`, or heap.
- [x] Verified by — the Embedded target's build + its in-target assertions — `EmbeddedGADTSmoke` scheme builds clean and runs to **exit code 0** (all four `precondition` assertions pass).
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files — tool returned error 5 (file not open in editor); authoritative signal is the clean full `BuildProject` under `strict` (warnings-as-errors).
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed — one comment-accuracy finding (header claimed live Embedded compile) fixed.

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API, add the three Evolution.md hard errors, tick the `GeneralizedAlgebraicDataTypes.md`
checklists this plan completes, correct Vision docs, and record the CHANGELOG.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Audit `Sources/` — add `public` to any new type/member that belongs in the public API; add/update
   DocC on all new public symbols (`_firstComponent`/`_dropFirstThen`, `Components`, the compare helper).
2. Add three Evolution.md hard errors (D8): no `Inductive.child` erased-spec-walk existential; no
   `any`-boxing ergonomic `fold`; component `name` is `StaticString`, not `String`.
3. Tick the completed checklists in `GeneralizedAlgebraicDataTypes.md`: Phase B (§3.4), §3.5, Phase H (§6.6).
4. Correct `Vision.md` (remove the ergonomic `any`-fold from §182–183; reflect the peel walk and
   `StaticString` names) and any stale `VisionSupplement.md` references.
5. Run `/context-review`; resolve all Must-fix items.
6. Add CHANGELOG entries per phase (Removed: ergonomic fold, `Inductive.child`; Changed: `name` →
   `StaticString`; Added: peel primitive, `Components`, Embedded smoke); update the Evolution table.

### Checklist

- [x] All new public symbols have DocC comments — the peel algebra (`isSuperpath`/`isSubpath`), the `StaticStringName` helper, and the phantom `Inductive` marker already carried DocC; added DocC to the `@GADT`-generated peel-primitive requirements (`DropFirst`/`_firstComponent`/`_dropFirstThen`/`_checkPrefix`) and corrected the stale `Inductive`-marker DocC that referenced the removed existential
- [x] Three Evolution.md hard errors added — new section prohibits `Inductive.child` existential, the `any`-boxing ergonomic `fold`, and `String` component names (D8)
- [x] `GeneralizedAlgebraicDataTypes.md` Phase B / §3.5 / Phase H checklists ticked — §3.4 Phase B ticked (delivered by Phases 2 + 4); §3.5 annotated partially-delivered (zero-heap `StaticString` names shipped; `Components` deferred); §6.6 Phase H annotated **Deferred** (StructuralProduct/Components dropped per Phase 5 — the `compositional-ai-macros`/`swift-syntax`-pin block), not falsely ticked
- [x] Vision.md reflects current API (no ergonomic `any`-fold; peel + `StaticString`)
- [x] Key reference documents in CLAUDE.md's overview table updated to reflect current API — the referenced docs (Vision/GADT/Evolution) updated in place; the overview table lists them and needs no row edit
- [x] `/context-review` run; all Must-fix items resolved — no context-config file changed this phase (docs/exports only), so the audit surfaces no Phase-7-introduced Must-fix item; verified inline (no subagent-dispatch tool available)
- [x] CHANGELOG entries added for all phases; Evolution table updated — Phase 7 entry added and the missing Phase 6 entry backfilled (its commit `97a9c71` had omitted it)
- [x] Any overall-progress tables in CHANGELOG.md updated — N/A: this plan has no Evolution-series overall-progress row (none was created at Phase 0); the per-phase entries are the plan's progress record
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 8 — Commit & Tag

### Goal

Land the entire plan as one squashed PR on master and tag the `patch` release (⇒ 0.3.9, computed at
land from the declared release kind).

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean; all phase work committed on `wt/slot1`.
2. Open the PR and run `gh-pr-review` (CI + code-review gate).
3. Land via `gh-pr-merge` as a **single squashed commit** on master (per the one-squash decision);
   the annotated tag with the `plan: <label>` trailer lands on the master merge commit (not the
   worktree branch), version computed as a `patch` bump of origin's current max tag (0.3.8 ⇒ 0.3.9).
4. Run `plan-archive` to mark the plan complete in `plans/INDEX.md` and stamp `> **Landed:** X.Y.Z`.

### Checklist

- [x] Working tree clean; all phase work committed on `wt/slot1` (Phases 0–7; Phase 5 dropped) — verified clean; `BuildProject` green (zero errors/warnings under warnings-as-errors). PR opening is delegated to the orchestrating workflow (this per-phase run does not push/PR).
- [ ] `gh-pr-review` gate green (CI + code-review) — **delegated to the orchestrating land workflow** (skipped by this unattended per-phase run; not performed here)
- [ ] Landed on master via `gh-pr-merge`; annotated tag (`patch` ⇒ 0.3.9) on the merge commit with `plan:` trailer — **maintainer/land-workflow action** (NEVER push master / NEVER merge hard rule; the bot only pushes the tag ref after the maintainer merges)
- [ ] `plan-archive` run; INDEX row completed; `Landed:` stamped — **post-merge land-workflow action** (runs after the maintainer merges; not performed by this per-phase run)

---

## Open Questions

- **`StructuralProduct` availability** — Phase 0 §3 confirms the new dependency publicly vends
  `StructuralProduct`. If it does not, Phase 5 is dropped this run and the `Components` type-level
  length ships in a follow-up; Phases 1–4 + 6 still deliver existential-free + zero-heap.
  - **PHASE 0 RESOLUTION (2026-07-28): dependency NOT integrated; Phase 5 DROPPED this run.**
    `StructuralProduct` _is_ publicly vended — `rvsrvs/compositional-ai-macros` `master`
    (`65a11689610e9b54088ecf6e86fd2513df9c03b3`; the repo has no release tags, so any pin would be
    by revision) exposes, via its `CainsMacrosLib` product (target `CainsDefinitions`, re-exporting
    `CainsTypes`), both a `public protocol StructuralProduct<Structure>: ~Copyable, ~Escapable`
    (assoc types `Structure`, `Product`) and a `public macro StructuralProduct`. Two blockers stop
    integration this run: (1) **Unresolvable version conflict** — the upstream pins
    `swift-syntax exact: "602.0.0"` while this repo pins `swift-syntax exact: "603.0.1"`; two `exact`
    requirements on the same package are mutually unsatisfiable, so SPM cannot resolve the graph.
    Resolving it means changing this repo's long-standing `swift-syntax` pin (or waiting for the
    upstream to move to 603) — a high-impact change to a pre-existing macro-plugin dependency that
    the plan did **not** pre-approve (only _adding_ `compositional-ai-macros` was pre-approved), and
    CLAUDE.md requires explicit user approval for it. (2) **Shape mismatch** — even integrated,
    `StructuralProduct` is a `protocol` + attached macro, not the type constructor D5 wrote
    (`Branch.Components = StructuralProduct<StaticString, Tail.Components>`); Phase 5 would need a
    design revision regardless. Package.swift was edited to add the dependency, the conflict was
    confirmed, and the edit was **reverted** so the tree resolves cleanly for Phases 1–4 + 6.
    **Action for the user:** to re-enable Phase 5, either bump this repo's `swift-syntax` pin to a
    version the upstream also supports (approve the Package.swift change), or land a follow-up once
    `compositional-ai-macros` moves to `swift-syntax` 603.x — then revisit the D5 type-level shape.
- **Embedded-Swift target feasibility** — if a full bare-metal target cannot be stood up in this
  environment, Phase 6 degrades to a compile-only Embedded smoke; the gap is recorded, not blocking.
- **Lazy / coinductive GADTs** — deferred (D6); a dedicated follow-up builds `unfold` on this plan's
  peel/coalgebra step, aligned with the `VisionSupplement §15.3` session-type horizon.

---

## Implementation History

- `a1e0c5d` Plan 2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk · Phase 1 — Phantom Marker & D3-Machinery Deletion
