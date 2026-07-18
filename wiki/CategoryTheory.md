---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-18
confidence: high
source: memory-migration
---

# CategoryTheory

Three categories underpin the library. Source: `VisionSupplement.md` §§1, 3, 10.

---

## Swft — the ambient category (§1)

- **Objects:** Swift types (`GrandParent`, `Parent1`, `Int`, …)
- **Morphisms:** `KeyPath<A, B>` — total read projections (product projections)
- **Identity:** `\.self : KeyPath<A, A>`
- **Composition:** `kp1.appending(path: kp2)` for compatible `KeyPath<A, B>` + `KeyPath<B, C>`

`KeyPath<Root, Value>` is the **quotient** of the free category: any two factorizations of the same morphism are identified. All intermediate types are erased at the boundary of the nominal type.

---

## FreeKeyPath — the free category (§3)

- **Objects:** same as Swft
- **Morphisms A → B:** non-empty sequences of composable single-hop key paths, with **concatenation** as composition (not Swft composition)

`InductiveKeyPath` encodes one such morphism.

**Quotient map Q : FreeKeyPath → Swft** — compose and erase. This is what `KeyPath` does. `InductiveKeyPath` lifts back across Q, recovering factorization evidence.

**Forgetful functor U : FreeKeyPath → Swft** — maps each `InductiveKeyPath` to its `keyPath: KeyPath<Root, Value>` via the composition fold. The [[LensLaws]] property P1 (functoriality) is exactly the statement that U is a functor.

---

## Kleisli(Maybe) — the ambient category for prisms (§10)

- **Objects:** same Swift types
- **Morphisms A → B:** functions `(A) -> B?` — partial functions returning `nil` on failure
- **Identity:** `λa. Optional(a)` — the unit of the `Optional` monad
- **Kleisli composition:** `f >=> g = λa. f(a).flatMap(g)`

`InductiveCasePath` encodes morphisms in the free Kleisli category. See [[InductiveCasePath]], [[PrismLaws]].

**Inclusion functor i : Swft → Kleisli(Maybe):** lifts every total function to an always-succeeding partial function `f ↦ Optional(f(·))`. Theoretical basis for mixed-path algebra — once any step is a case path, the composition lives in Kleisli(Maybe). See [[AffineTraversal]].

---

## Protocol stack in category-theoretic terms (§13.4)

```
OpticTypes                  — type with Root and Value; no categorical commitment
OpticPathTypes              — adds Predecessor (provenance)
LensTypes  : OpticPathTypes — morphism in Swft            (total; KeyPath step)
PrismTypes : OpticPathTypes — morphism in Kleisli(Maybe)  (partial; CaseKeyPath step)
AffineTypes: OpticPathTypes — morphism in Kleisli(Maybe)  (mixed components sequence)
TraversalTypes              — morphism in the fan-out category (0..n targets)
```

The `components: [AnyKeyPath]` array is the shared normal form across all branches — the canonicalization making the prefix partial order uniform regardless of which ambient category a step lives in.

---

## Product / Coproduct as algebraic structures (from [[Content/Rocca-ADTs-Swift-2018]])

`Product<A,B>` (`A * B`, struct) and `Coproduct<A,B>` (`A + B`, enum) are the two fundamental
algebraic data types. Their instance counts multiply / add respectively — see
[[TypeTheory/ProductCoproduct]] for full type-algebra treatment.

**Product as Comonad (CoReader):** `extend` threads a context `A` while transforming `B`; `extract`
projects the main value. The comonad laws (`extend ∘ extract = id`, associativity of `extend`) are
the categorical dual of monad laws.

**Product as Writer Monad:** when `A` is a Monoid, `flatMap` flattens nested `Product<A, Product<A,B>>`
by concatenating the `A` contexts. Monad laws are the standard unit/associativity laws on `flatMap`.

**Coproduct as Either/Result Monad:** `flatMap` short-circuits on `.left` (error), passes through on
`.right` (success). This is the Kleisli composition law for `Optional`-like partial functions —
identical to the Kleisli(Maybe) morphism-composition rule above.

**Bifunctor:** both types are bifunctors when neither component is privileged — `mapLeft`/`mapRight`
operate independently; `fold` reconciles two branches into a common type.

---

## Path groupoids vs FreeKeyPath (HoTT pointer)

In homotopy type theory, each type carries a **groupoid** (really ∞-groupoid) of identifications: paths, path-concat, inverses ([[TypeTheory/Identity-Types]]; Rijke §5). That structure is *internal* to a single type *A*.

[[InductiveKeyPath]] / FreeKeyPath is a different category: objects are Swift types, morphisms are **factorized key-path sequences** between types. The shared slogan is “remember path structure that a quotient forgets” (Swft’s `KeyPath` vs free factorization; HoTT’s judgmental equality vs propositional paths). Do **not** identify FreeKeyPath morphisms with HoTT identity proofs — different arrows. Source notes: [[Content/Rijke-Introduction-to-HoTT-2019]], [[TypeTheory/Homotopy-Type-Theory]].
