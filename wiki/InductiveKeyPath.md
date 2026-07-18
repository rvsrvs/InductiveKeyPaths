---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-18
confidence: high
source: memory-migration
---

# InductiveKeyPath

Recursive enum that preserves the first intermediate type (`Next`) in a multi-hop key path — the type information that Swift's `KeyPath<Root, Value>` erases.

```swift
public enum InductiveKeyPath<Root, Next, Value>: InductiveTypes {
    case leaf(KeyPath<Root, Value>)      // Next == Never: single-hop path
    case branch(
        keyPath: KeyPath<Root, Next>,    // first hop
        child:   any InductiveKeyPathElement<Next, Value>  // remaining hops
    )
}
```

**Three type parameters:**
- `Root` — source type
- `Next` — first intermediate type; `Never` for leaf (single-hop sentinel)
- `Value` — target type

**The GADT limitation:** `.branch` uses `any InductiveKeyPathElement<Next, Value>` for `child` because Swift enum cases cannot introduce per-case type parameters. The child's own inner intermediate type is erased. See [[GADT]].

**Key invariant (P1 — Functoriality):**
For every `.branch(keyPath: kp, child: tail)`:
```
p.keyPath == kp.appending(path: tail.keyPath)!
```
This is the statement that the forgetful functor **U : FreeKeyPath → Swft** is a functor. See [[CategoryTheory]].

**Normal form:** `componentKeyPaths: [AnyKeyPath]` — the cut-eliminated sequence of single-hop key paths. Two `InductiveKeyPath` values are the same morphism iff their component sequences are equal. Identity hops (`\.self`) are omitted.

**Algebra:** extensional equality `~=`, prefix ordering `>=~`/`<=~`, `classify`. See [[OpticsAlgebra]].

**Macros:** `#inductive`, `@Inductive(keyPath:)`, `@Inductive(keyPath:)`. See [[MacroSystem]].

**Formal properties:** [[LensLaws]] (P1–P8).

**Sum-type parallel:** [[InductiveCasePath]].

---

## Why: the KeyPath erasure problem

Swift's `KeyPath<Root, Value>` erases all intermediate types — a performance trade-off that enables direct memory-layout access (fastpath modes). This makes it impossible to:
- Express "any path from `Root` through type `T`" in the type system
- Compare two paths for shared prefixes without runtime `AnyKeyPath` equality
- Build path-indexed collections without full type erasure via `AnyKeyPath`

`InductiveKeyPath<Root, Next, Value>` preserves `Next` (the first intermediate type) and chains further hops via the `InductiveKeyPathElement` **boxed protocol type** (`any …` existential). See [[GADT]] for the embedded-Swift cost and the encoding that eliminates the existential entirely; see [[TypeTheory/Opaque-Types]] for TSPL’s `some` vs `any` distinction (opaque returns preserve identity; `any` is what `.branch` uses).

**Two kinds of “recursive” in the ecosystem:** (1) **Value-level** induction — this enum’s `.branch` → child path (IKP’s core). (2) **Type-level** recursive *protocol* constraints — e.g. `SubSequence: Sequence where SubSequence.SubSequence == SubSequence` ([[Content/SE-0157-Recursive-Protocol-Constraints]]). IKP does not express path structure via recursive associated types; it uses the enum. SE-0157 still underpins stdlib `Sequence`/`Collection` nesting used by collection/traversal optics.

## The Two Tiers

**Tier 1 — Paths as values.** `InductiveKeyPath` is a runtime value: it preserves `Next`, supports pattern matching on `.leaf`/`.branch`, and exposes `componentKeyPaths` for the full algebra (`~=`, `>=~`, `classify`).

**Tier 2 — Paths as types.** `@Inductive(keyPath:)` generates zero-stored-property structs that _are_ specific paths. Two values of `CompanyDivisionRegionHub` always encode the same key path — the struct body is empty, and creating an instance is free. These types conform to [[DependentTypes]] and expose a `static let value` that IS the path.

The tiers are independent: Tier 1 works without Tier 2 for runtime path arithmetic. Tier 2 uses Tier 1's `componentKeyPaths` as its canonical normal form and gains the full algebra for free.

---

## Use Cases

**Observer / Invalidation:** Register observers on paths; when a field changes, notify every observer whose registered path is a superpath of the changed path. This requires `componentKeyPaths` for hop-by-hop prefix comparison — impossible with plain `KeyPath<Root, Value>` because all intermediate types are erased. See [[Optics/Observer-Pattern]] for the full pattern, including heterogeneous registries and paths as dictionary keys.
