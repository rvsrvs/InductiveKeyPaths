---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-18
confidence: high
source: memory-migration
---

# GADT

**Generalized Algebraic Data Type** — the encoding that `InductiveKeyPath` approximates, and the limitation that drives the existential workaround.

Swift’s existential *language* story (why `any InductiveKeyPathElement<…>` is even legal) is [[TypeTheory/Swift-Existential-Evolution]]; this page is why existentials are still a **workaround**, not a GADT.

---

## The ideal: a true GADT

In Haskell notation:
```haskell
data InductivePath :: Type -> Type -> Type where
  Leaf   :: KeyPath a b                ->  InductivePath a b
  Branch :: KeyPath a b -> InductivePath b c  ->  InductivePath a c
```

Each constructor carries its own type indices. The `Branch` constructor introduces a fresh intermediate type `b` scoped to that constructor. Swift cannot express this.

---

## The Swift limitation

Swift enum cases **cannot introduce per-case type parameters**. For the `.branch` case:

```swift
case branch(keyPath: KeyPath<Root, Next>, child: any InductiveKeyPathElement<Next, Value>)
```

The child's own internal `ChildNext` type must be erased via `any InductiveKeyPathElement<Next, Value>`. This existential causes:
- **Heap allocation** — the existential box allocates on the heap
- **Dynamic dispatch** — method calls go through a protocol witness table
- **Embedded Swift incompatibility** — Embedded Swift disallows heap allocation and existentials

The two type-checked endpoints of the child (`Next` as root, `Value` as value) are preserved; only the child's own inner structure is erased.

---

## Current encoding: existential workaround

`any InductiveKeyPathElement<Next, Value>` is the idiomatic workaround. Acceptable for non-embedded use. The existential erasure propagates only as far as operations need — `componentKeyPaths`, `isSuperpath`, `~=` all recurse through the child via this existential.

| GADT constructor | Swift encoding |
|---|---|
| `Leaf a b` | `.leaf(KeyPath<Root, Value>)` with `Next = Never` |
| `Branch a b c` | `.branch(keyPath: KeyPath<Root, Next>, child: any InductiveKeyPathElement<Next, Value>)` |

---

## Future encoding: IKPBranch / IKPLeaf (Plan 6)

`IKPBranch<Root, Next, Tail: InductiveKeyPathElement>` — child becomes a **concrete type parameter** of a generic struct, not an existential. Stack-allocated, zero heap cost, Embedded Swift compatible. Described in `GeneralizedAlgebraicDataTypes.md`.

See [[PlanSeries]] (Plan 6 = 0.6.0), [[InductiveKeyPath]].

---

## TSPL vocabulary: this is a boxed protocol type

[[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] / [[TypeTheory/Opaque-Types]] name `any P` a **boxed protocol type** (existential): “there exists a type *T* conforming to *P*.” That matches the `.branch` child exactly.

| Spelling | Would it work for the recursive child? |
|---|---|
| Generic type parameter on the enum | **No** — Swift enum cases cannot introduce per-case type parameters (the GADT gap above) |
| `some InductiveKeyPathElement<Next, Value>` | **No** as stored enum payload for *varying* child shapes — opaque means **one** underlying type, and different paths have different concrete child types |
| `any InductiveKeyPathElement<Next, Value>` | **Yes** today — mixed child implementations, identity of the child’s own `Next` erased, box cost |
| Plan 6 struct `IKPBranch<…, Tail: …>` | **Yes** preferred — concrete generic parameter, no existential box |

TSPL also notes that **`any P` does not conform to `P`**, which is why existential-heavy APIs nest poorly; IKP works around that by programming to the protocol *requirements* through the box (witness table), not by treating the box as a `T: InductiveKeyPathElement` generic argument.

Opaque returns (`-> some P`) remain useful at **API boundaries** to hide concrete path types from clients, but they do not solve the internal recursive encoding problem.

### SE-0309 / SE-0335 context (why `any InductiveKeyPathElement` is written that way)

| Proposal | What it contributes to `.branch` |
|---|---|
| [[Content/SE-0346-Primary-Associated-Types]] | Protocol declares primary ATs `Root`, `Value` — angle-bracket constraint surface |
| [[Content/SE-0309-Unlock-Existentials]] | PAT protocols may be existential types at all (member-level limits) |
| [[Content/SE-0335-Existential-Any]] | Existentials must be spelled `any …` (required immediately for PAT protocols) |
| [[Content/SE-0353-Constrained-Existentials]] | `any InductiveKeyPathElement<Next, Value>` — bind primary ATs so endpoints stay known |
| [[Content/SE-0352-Implicit-Open-Existentials]] | Call sites can pass the boxed child into `T: InductiveKeyPathElement` generics (local open + re-erase) |

Together they explain the modern payload type and how to *use* it with generics. They do **not** remove the stored box, make the box itself conform as a value in all contexts, or eliminate Plan 6 when Embedded Swift forbids existentials. SE-0335’s performance note (~3-word inline buffer else heap + dynamic dispatch) is exactly the Embedded cost. Member availability still fails for non-covariant `Self` / unbound associated types — see [[TypeTheory/Opaque-Types]].

**Theory slogan:** Mitchell & Plotkin (1988) — *abstract types have existential type* ([[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]], [[TypeTheory/Existential-Types]]). Their `pack τ … to ∃t.σ` / `abstype … is pack … in N` is the classical pack/open dual of `.branch`’s boxed child. TAPL-style unpack scoping (`X` not free in the result) is the same non-escape rule as Debusmann’s slides ([[Content/Debusmann-Existential-Types-Slides]]). Object-style “each value is its own package” matches heterogeneous path tails; ADT-style shared rep (binary ops) matches Plan 6’s concrete generic `Tail`.
