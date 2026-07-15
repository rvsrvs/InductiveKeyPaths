---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-15
confidence: high
source: ingest
article-date: 2018-07-30
url: https://broomburgo.github.io/fun-ios/post/why-monads/
---

# Why Monads?

**Author:** [[People/Elviro-Rocca]]  
**Published:** 2018-07-30  
**Source:** [Fun iOS blog](https://broomburgo.github.io/fun-ios/post/why-monads/)

Motivates [[TypeTheory/Monad]] from first principles via the Monoid concept, then demonstrates
concrete monad patterns for effects in Swift. Companion to [[Content/Rocca-ADTs-Swift-2018]]
(product/coproduct monads) and [[Content/Rocca-Lenses-Prisms-Swift-2017]] (optics).

## Monoids — the foundation

A `Monoid` has:
1. A binary `append` associating two values into one of the same type
2. An `empty` neutral element (`append(x, empty) == x`, `append(empty, x) == x`)

```swift
protocol Monoid {
    static func append(_ left: Self, _ right: Self) -> Self
    static var empty: Self { get }
}
```

Concrete monoids: `String` (concatenation), `[A]` (array concat), sum/product over numbers,
boolean `&&`/`||`. The pattern generalises: **any "merge two into one" operation with a neutral
element is a monoid**.

## Monad — a monoid over type constructors

A monad is a **type constructor** `M<_>` with monoid-like behaviour at the type level:

| Monoid | Monad |
|---|---|
| `append: (A, A) -> A` | `joined: M<M<A>> -> M<A>` (flatten) |
| `empty: A` | `pure: A -> M<A>` (wrap) |
| Associativity law | `joined(joined(x)) == joined(x.map(joined))` |
| Neutrality laws | `joined(pure(x)) == x`; `joined(x.map(pure)) == x` |

The key shift: `append` works on **instances** of the same type; `joined` works on **nested
applications** of the same type constructor.

## Effects

An "effect" is any consequence of an operation that doesn't yield a direct informational value —
partiality (`Optional`), non-determinism (`Array`), state, I/O. Monads encapsulate effects:

| Monad | Effect |
|---|---|
| `Optional<A>` | Partiality — operation may fail |
| `Array<A>` | Non-determinism — zero or more results |
| `Effect<A>` | Deferred/lazy computation |
| `State<Env, A>` | Stateful computation over environment `Env` |

`Effect<A>` wraps a `() -> A` closure — embedding the execution as a value rather than running it
immediately. `State<E,A>` wraps `(E) -> (E, A)` — a function that reads+writes state.

## Monad transformers via `joinedT`

Composing two monadic effects requires a `joinedT` function specific to the outer monad:

```swift
// Outer: State<Env, _>, Inner: M<_>
func joinedT<Env,A>(_ nested: State<Env, M<M<A>>>) -> State<Env, M<A>> {
    nested.map { $0.joined() }
}
```

The identical pattern works for `Effect` as outer monad, `Array` as outer monad, etc. — the
outer monad's `map` lifts the inner `joined` through the stack.

## Swift HKT limitation

Swift **cannot** express a `Monad` protocol. The reason is a kind mismatch:

- A protocol in Swift represents a constraint on a **concrete type** (`* → *` in kind notation)
- `Monad` would need to abstract over a **type constructor** `M<_>` — a kind-`(* → *) → *` entity

```swift
// This cannot be expressed in Swift:
protocol Monad {
    associatedtype A
    static func pure(_ value: A) -> Self  // Self isn't a type constructor
    func joined() -> ???                  // return type depends on Self being applied to A
}
```

Result: each monad (Optional, Array, State, Effect) is implemented separately with no shared
abstraction. Generic monad composition requires either code generation or HKT emulation.

**HKT emulation:** techniques from Jeremy Yallop and Leo White encode type constructors as
phantom type tags, enabling partial generic abstraction at the cost of boilerplate. Used in
libraries like `bow` (Swift functional programming library).

## Relevance to InductiveKeyPath

| Article concept | InductiveKeyPath equivalent |
|---|---|
| Monoid (append + empty) | String/Array accumulation in Writer pattern; see [[TypeTheory/ProductCoproduct]] |
| `Optional` monad | Kleisli(Maybe) — the ambient category for prisms; see [[CategoryTheory]] |
| `joined` (flatten) | `InductiveCasePath.flatMap` — Kleisli composition |
| HKT limitation | Why prism/lens protocols are not unified under a single `Optic` protocol in current Swift |
