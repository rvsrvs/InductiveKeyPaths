# Design — Existential-Free, Zero-Heap GADT Specification & Erased Walk

> **Status:** design approved in brainstorm (2026-07-28); awaiting spec review, then `plan-create`.
> **Release kind (proposed):** `major` — breaking API (retired ergonomic fold; `name: StaticString`).
> **Supersedes/advances:** `GeneralizedAlgebraicDataTypes.md` Phase B (§3.4), §3.5, Phase H (§6.6).

## 1. Problem

The `@GADT` specification substrate forces a **boxed protocol existential** into compiled
source, even though the *generated* families are already existential-free:

- `Inductive<each Index>.child: any (InductiveElement & Copyable)`
  (`Sources/TypeFamilies/InductiveMarker.swift:176`) is a stored existential. It is **dead**:
  grep shows `Inductive(` is constructed nowhere and `.child` is read nowhere; the
  "runtime-walkable spec enum" it justifies is never implemented. It exists only to make the
  never-instantiated `Signature` spec enum theoretically walkable.
- To keep that existential storable inside a `Copyable` enum case, the code carries the entire
  **Plan 3.1 D3 "split-base fallback"** (`InductiveMarker.swift:164`) — machinery whose sole
  purpose is confining the dead existential.

Two further residues block Embedded Swift:

- The path algebra (`isSuperpath`, `isSubpath`, `~=`, `Hashable`) rides `componentKeyPaths: [String]`
  — `Array` **and** `String` heap allocation.
- The **ergonomic** `fold(leaf:branch:)` overload boxes the branch node as
  `any InductiveKeyPathElement<Root,Value>` (`Sources/InductiveKeyPath/InductiveKeyPath+ErgonomicFold.swift:33`,
  `Vision.md:183`) — the one existential walk in active use (an approved Plan 2.9 exception).

The generated `Leaf`/`Branch` structs, the protocol `fold`, and `accept`/`Visitor` are already
existential-free and allocation-free — but they are not the promoted surfaces.

## 2. Goals

1. **Zero existential in the spec substrate.** `Inductive<each Index>` becomes a fieldless
   phantom the macro reads syntactically only; delete the D3 confinement machinery.
2. **Existential-free erased walk.** Promote the `_dropFirstThen`/`_firstComponent` peel
   primitive (`GeneralizedAlgebraicDataTypes.md §3.2`, currently proposal-only) as the
   demand-driven walk, `@GADT`-generated on `Leaf`/`Branch`, driving a structural (Array-free)
   `isSuperpath`/`isSubpath`/`~=`. Keep the generic `Visitor`/`accept` as the richer elimination.
3. **Zero-heap component names.** Convert macro-generated `name: String` → `StaticString`
   across all six families and the term-formers; retain `componentKeyPaths: [String]` only as
   the `#if !EMBEDDED_SWIFT` erased form for cross-family operators.
4. **Type-level path length.** Add a `Components` associated type
   `= StructuralProduct<StaticString, Tail.Components>` (leaf `= StaticString`) via the
   `compositional-ai/macros` dependency (Phase H integration).
5. **Single elimination story.** Retire the `any`-boxing ergonomic fold; peel + generic
   `Visitor` replace it.
6. **Coinduction-ready walk.** Shape the peel/walk as a demand-driven iterator so a future
   anamorphism (`unfold`) plugs in additively (see §7).

## 3. Non-goals (this plan)

- **Lazy / unbounded / coinductive GADTs.** Deferred to a dedicated follow-up (§7). The walk is
  built coinduction-ready, but no `unfold`/stream/anamorphism ships here.
- The `~Copyable` `.borrowed` families do **not** receive the peel primitive; they keep the
  borrowed-witness walk. Unifying the two is future work (Approach C).
- No change to `Match`, protocol `fold`, `accept`/`Visitor` shapes, or the
  `InductiveElement: ~Copyable & ~Escapable` base role the `.borrowed` families refine.

## 4. Locked decisions (from brainstorm 2026-07-28)

| # | Decision | Rationale |
|---|---|---|
| D1 | Phantom `Inductive<each Index> {}`; delete `child`/init + D3 confinement | The existential is dead; the macro reads the marker syntactically only |
| D2 | Erased walk = `_dropFirstThen`/`_firstComponent` peel (Approach B) + structural algebra | One primitive delivers both the existential-free walk and Phase B embedded algebra |
| D3 | Full zero-heap (tier 3): `name` → `StaticString`; dual `componentKeyPaths` | Motivation is Embedded; `String` still heap-allocates at tier 2 |
| D4 | Retire the ergonomic `any`-fold entirely | A single non-generic closure cannot receive heterogeneous branch nodes without erasure; peel + `Visitor` replace it |
| D5 | Include `StructuralProduct` (Phase H) + new dependency `rvsrvs/compositional-ai-macros` (approved) | Adds type-level path-length encoding; `Package.swift` change approved 2026-07-28 |
| D6 | Lazy/coinductive GADTs deferred; walk built coinduction-ready | Coinduction is the *dual* construction (`VisionSupplement §15.2–§15.3`), a separate plan |

## 5. Architecture

### 5.1 Why the existential was never needed

The `Signature` spec enum is never instantiated; the runtime object is always a generated-family
value (`Leaf`/`Branch`). "Runtime-walkable erased view" therefore relocates from
*walk the spec enum via stored `any` children* to *walk the generated family via generic
elimination* — which is already existential-free.

### 5.2 The peel primitive (existential-free erased walk)

Per `GeneralizedAlgebraicDataTypes.md §3.2`, generated by `@GADT` on each Copyable family:

```swift
// Declared on the generated `Induction`; implemented per case struct by @GADT.
var _firstComponent: StaticString { get }
func _dropFirstThen<R>(_ body: (some Induction) -> R) -> R   // hands the CONCRETE tail to `body`
```

`_dropFirstThen` passes the statically-typed tail into a generic closure — no `any`, no heap.
Cross-family default methods (`_checkPrefix`, `isSuperpath`, `isSubpath`, `~=`) recurse through
it. Because it is a "peel one hop, continue" primitive, it is the coalgebra step a future
`unfold` reuses (§7).

### 5.3 Zero-heap names + dual `componentKeyPaths`

- `Leaf`/`Branch` store `name: StaticString`; term-formers (`@Lens`, `@Prism`, `#inductive`,
  `#inductiveWritable`) emit `StaticString` literals (property names are compile-time constants).
- A `StaticString` content-compare helper (UTF8 buffer) — `StaticString` has no content `Equatable`.
- `componentKeyPaths: [String]` stays an **explicit** requirement gated `#if !EMBEDDED_SWIFT`,
  feeding the existing cross-family operators (`>=~`, `<=~`, `~=`, `Hashable`). It is **not**
  derived from `Components` (erasing `any P` hides associated types).

### 5.4 `Components` associated type (Phase H)

Concrete-conformer-only: `Leaf.Components = StaticString`,
`Branch.Components = StructuralProduct<StaticString, Tail.Components>`. Encodes path length in the
type; structural algebra can ride it. Never read off an `any` existential.

## 6. Phased rollout

Phases are logically separable but the plan **lands as one squashed commit / PR at the end** —
no interim landing. The "Isolated?" column means the phase's work stands alone in review, not
that it ships on its own.

| Phase | Deliverable | Isolated? |
|---|---|---|
| **0** | Housekeeping + dependency recon: add `compositional-ai-macros` (`git@github.com:rvsrvs/compositional-ai-macros.git`); pin a version/revision; confirm it publicly vends `StructuralProduct`; **explicit `Package.swift` approval**; baseline existential/heap audit; clean tree | n/a |
| **1** | Phantom marker + machinery deletion: `struct Inductive<each Index> {}`; drop `child`/init; delete D3 confinement; verify all six `@GADT` expansions | Yes — the standalone existential kill |
| **2** | Peel primitive + embedded algebra: `@GADT` emits `_firstComponent`/`_dropFirstThen`; default `_checkPrefix`/`isSuperpath`/`isSubpath`/`~=`; Array-free tests (1/2/3-hop) | Yes |
| **3** | Retire ergonomic `any`-fold: remove `FoldVisitor`/overload; migrate tests + call sites to `Visitor`/peel | Yes (breaking) |
| **4** | `StaticString` names: convert `name` across six families; term-formers emit `StaticString`; compare helper; gate `[String]` algebra `#if !EMBEDDED_SWIFT` | Yes (breaking) |
| **5** | StructuralProduct integration (Phase H): `Components` assoc type + `@GADT` generation; structural algebra rides `Components`; compile-time length/law assertions; DocC correspondence | Yes |
| **6** | Docs + validation: tick §3.4/§3.5/§6.6 checklists in `GeneralizedAlgebraicDataTypes.md`; CHANGELOG; zero-warnings; `law-verify`; embedded-build smoke if feasible | n/a |

## 7. Deferred follow-up — Lazy / Coinductive GADTs

Recorded now so this plan's walk is built to receive it. The current GADT is the **initial /
inductive** encoding (`VisionSupplement §14.3`): the type *is* the whole finite structure, which
is why it is decidable and Embedded-friendly — and why it **cannot be infinite**.

Laziness is the **final / coinductive** dual. Impossibility triangle — pick two of three:

| Want | Route | Cost |
|---|---|---|
| lazy/unbounded **+** heterogeneously-typed hops | profunctor / existential spine | not Embedded (HKT / heap) |
| lazy/unbounded **+** Embedded | concrete `unfold` over a **type-uniform** state machine | hops must be homogeneous (session-type shape) |
| heterogeneously-typed **+** Embedded | the current eager finite GADT | finite only |

The Embedded-viable route is a concrete coalgebraic `unfold` (anamorphism): a `Seed` +
concrete `step: (Seed) -> Hop?` generator shaped like `IteratorProtocol` (not a boxed closure),
restricted to type-uniform hops — exactly the **session-type** horizon in
`VisionSupplement §15.3` (`Branch(step, tail)` as a protocol transition, `Next` the successor
state). The follow-up plan builds `unfold` on the §5.2 peel/coalgebra step this plan ships.

## 8. Risks & open items

1. **New dependency** — `git@github.com:rvsrvs/compositional-ai-macros.git` (user-approved
   2026-07-28). Phase 0 pins a version/revision and confirms it publicly vends `StructuralProduct`;
   if it does not, Phase 5 stalls while Phases 1–4 still deliver existential-free + zero-heap-names.
2. **Breaking API** (retired fold; `name: StaticString`) ⇒ `major` semver bump.
3. `StaticString` content comparison requires a UTF8-buffer helper.
4. `Components` cannot be read off an existential; `componentKeyPaths: [String]` remains the
   explicit erased requirement.
5. **Landing** — one squashed commit / PR at the end (user decision 2026-07-28); no interim
   landing of Phase 1.

## 9. Definition of done

- No `any` in the `@GADT` spec substrate; D3 confinement machinery removed.
- Erased walk + `isSuperpath`/`isSubpath`/`~=` operate without `Array` materialization.
- Component names heap-free (`StaticString`); `[String]` algebra gated `#if !EMBEDDED_SWIFT`.
- Ergonomic `any`-fold removed; peel + `Visitor` cover all elimination.
- `Components` type-level length via `StructuralProduct` (Phase H) — contingent on §8.1.
- Zero warnings; optic laws re-verified; `GeneralizedAlgebraicDataTypes.md` checklists ticked.
