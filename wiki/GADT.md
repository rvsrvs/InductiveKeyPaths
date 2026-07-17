---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-15
confidence: high
source: memory-migration
---

# GADT

**Generalized Algebraic Data Type** — the encoding that `InductiveKeyPath` approximates, and the limitation that drives the existential workaround.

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
