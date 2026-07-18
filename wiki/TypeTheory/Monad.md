---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-18
confidence: high
source: ingest
---

# Monad

A monad is a type constructor `M<_>` equipped with two operations satisfying laws analogous to
a [[Monoid]]. See [[Content/Rocca-Why-Monads-2018]] for a full Swift derivation and
[[CategoryTheory]] for the Kleisli-category perspective.

**Swift limitation:** abstracting `M<_>` itself wants [[TypeTheory/Higher-Kinded-Types]], which Swift lacks (Generics Manifesto “Maybe” — [[Content/Generics-Manifesto-Maybe]]).

## Definition

| Operation | Type | Role |
|---|---|---|
| `pure` | `A -> M<A>` | Neutral element — wrap a plain value |
| `joined` | `M<M<A>> -> M<A>` | Append — flatten one layer of nesting |
| `flatMap` | `(A -> M<B>) -> M<A> -> M<B>` | Derived: `m.flatMap(f) = joined(m.map(f))` |

**Laws:**

| Law | Equation |
|---|---|
| Left unit | `pure(a).flatMap(f) == f(a)` |
| Right unit | `m.flatMap(pure) == m` |
| Associativity | `m.flatMap(f).flatMap(g) == m.flatMap { f($0).flatMap(g) }` |

## Monad vs. Monoid

A Monoid operates at the **instance level** (`append: (A, A) -> A`).  
A Monad operates at the **type-constructor level** (`joined: M<M<A>> -> M<A>`).

Both share the same abstract shape: a binary operation and a neutral element satisfying
associativity and neutrality laws. A monad is a "monoid in the category of endofunctors" — the
same algebraic pattern lifted one level of abstraction.

See [[Monoid]] for the instance-level version.

## Concrete Monads in Swift

| Monad | Effect | `pure` | `joined` |
|---|---|---|---|
| `Optional<A>` | Partiality | `.some` | `flatMap { $0 }` |
| `Array<A>` | Non-determinism | `[x]` | `flatMap { $0 }` |
| `Result<E,A>` | Typed failure | `.success` | `flatMap { $0 }` |
| `Effect<A>` (`() -> A`) | Deferred computation | `{ x }` | `{ self().get }` |
| `State<E,A>` (`(E) -> (E,A)`) | Stateful computation | `{ e in (e, x) }` | compose state threads |

`Optional` monad is the foundation of [[CategoryTheory#Kleisli(Maybe)]] — its `flatMap` is
exactly Kleisli composition.

## HKT Limitation in Swift

Swift cannot express a `Monad` protocol because protocols constrain concrete types (`* → Constraint`)
while `Monad` requires abstracting over a type constructor (`(* → *) → Constraint`). Each monad
must be implemented independently. Workarounds:

- **Per-type specialisation:** write `joinedT` and `pureTT` for each concrete monad stack
- **HKT emulation:** phantom-type tags (Yallop / Leo White technique) encode type constructors
  — used in libraries like `bow`
- **`some Protocol`:** opaque return types let callers stay generic over return monads without
  naming the type constructor — reverse of generics; single underlying type preserved for the
  compiler ([[TypeTheory/Opaque-Types]], [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]])
- **`any Protocol`:** boxed existential for heterogeneous monadic values; loses nesting/`Self`
  guarantees that opaque/`some` keeps

This limitation is why InductiveKeyPath has separate `InductiveKeyPath` (Swft morphism) and
`InductiveCasePath` (Kleisli(Maybe) morphism) types rather than a single unified `Optic<M>` type
parameterised over a monad `M`. See [[PlanSeries]] (Plan 5+) for traversal generalisation.

## Relationship to Optics

| Monad | Optic role |
|---|---|
| `Optional` (Kleisli) | [[Prism]] — partial projection; case path composition |
| `Identity` (trivial) | [[Lens]] — total projection; key path composition |
| `Const<M>` (fold) | Getter / fold traversal (Plan 5) |
| `Array` (non-det) | [[AffineTraversal]] / Traversal — 0..n targets |

See [[CategoryTheory]], [[TypeTheory/ProductCoproduct]] (Writer/Either monad instances).
