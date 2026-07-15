---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-15
confidence: high
source: ingest
article-date: 2018-03-19
url: https://broomburgo.github.io/fun-ios/post/algebraic-datatypes-for-contextual-and-conditional-computation/
---

# Algebraic Data Types for Contextual and Conditional Computation

**Author:** [[People/Elviro-Rocca]]  
**Published:** 2018-03-19  
**Source:** [Fun iOS blog](https://broomburgo.github.io/fun-ios/post/algebraic-datatypes-for-contextual-and-conditional-computation/)

Practical treatment of [[TypeTheory/ProductCoproduct]] in Swift. Products enable contextual and
logging computations (comonad / Writer monad); coproducts enable error handling and railway
programming (Either monad). All patterns emerge from functor/monad/comonad laws. See also
[[Content/Rocca-Lenses-Prisms-Swift-2017]] (same author, optics perspective).

## Products (`A * B`)

```swift
struct Product<A,B> {
    let first: A   // context / left
    let second: B  // main value / right
}
var extract: B { second }
```

### Application 1 — Contextual Computation (Comonad / CoReader)

`extend` threads context while transforming the main value:

```swift
extension Product {
    func extend<C>(_ transform: (Product<A,B>) -> C) -> Product<A,C> {
        Product(first: first, second: transform(self))
    }
}
```

Comonad laws (`extend` + `extract`):
- `p.extend { $0.extract } == p`
- `p.extend(f).extract == f(p)`
- `p.extend(f).extend(g) == p.extend { g($0.extend(f)) }`

Related to the Reader/ReaderT dependency-injection pattern.

### Application 2 — Writer Monad (accumulating context)

When `A` is a `Monoid` (e.g. `[Log]`), `flatMap` concatenates accumulated context:

```swift
extension Product where A: RangeReplaceableCollection {
    func flatMap<C>(_ transform: (B) -> Product<A,C>) -> Product<A,C> {
        flatten(map(transform))  // flatten: merges two [Log] contexts
    }
    static func pure(_ value: B) -> Product<A,B> {
        Product(first: A(), second: value)
    }
}
```

Writer monad laws (`flatMap` + `pure`):
- `pure(x).flatMap(f) == f(x)`
- `p.flatMap { pure($0) } == p`
- `p.flatMap(f).flatMap(g) == p.flatMap { f($0).flatMap(g) }`

Use cases: audit logs, discarded intermediate data, mutable-state accumulation.

## Coproducts (`A + B`)

```swift
enum Coproduct<A,B> {
    case left(A)   // failure / error path
    case right(B)  // success / happy path
}
```

`Optional<T>` is `Coproduct<(),T>`.

### Application 1 — Error Handling (Either / Result Monad)

Advantages over `throws`:
1. Explicit error type (not erased to `Error`)
2. Exhaustive switch — no unchecked optionals
3. Composes naturally in async / callback contexts

`flatMap` short-circuits on `.left`; `map` transforms `.right`; `mapError` transforms `.left`.

Pipeline example:

```swift
transform1(input)
    .flatMap(transform2)  // A -> Coproduct<Err,B>
    .map(transform3)      // B -> C (total)
    .flatMap(transform4)  // C -> Coproduct<Err,E>
```

### Application 2 — Railway Programming

Neither `.left` nor `.right` is privileged — both branches are transformed independently:

```swift
func mapLeft<T>(_ transform: (A) -> T) -> Coproduct<T,B>
func mapRight<T>(_ transform: (B) -> T) -> Coproduct<A,T>
func fold<T>(onLeft: (A) -> T, onRight: (B) -> T) -> T  // reconcile branches
```

Pattern: split at a condition → process each branch → reconcile via `fold`. Used in observable
pipelines (RxSwift/Combine) where two independent transformations need a shared output type.

### Bridging to Imperative Swift

```swift
// Coproduct → throws
extension Coproduct where A: Error {
    func run() throws -> B
}
// throws → Coproduct
extension Coproduct where A == AnyError {
    static func from(throwing: () throws -> B) -> Coproduct<A,B>
}
```

## Bifunctor

Both `Product<A,B>` and `Coproduct<A,B>` are **bifunctors** when neither side is privileged —
each component can be mapped independently via `mapLeft`/`mapRight`.

## Functor Laws (apply to both types)

```
Law 1: p.map { $0 } == p
Law 2: p.map(f).map(g) == p.map { g(f($0)) }
```

## Relevance to InductiveKeyPath / CategoryTheory

| Article concept | Wiki equivalent |
|---|---|
| `Product<A,B>` as `A * B` | Struct fields → `KeyPath` steps in [[CategoryTheory#Swft]] |
| `Coproduct<A,B>` as `A + B` | Enum cases → `CaseKeyPath` steps in [[CategoryTheory#Kleisli(Maybe)]] |
| `Optional<T>` ≅ `Coproduct<(),T>` | `CaseKeyPath` partial-function semantics |
| Comonad / CoReader (`extend`) | Theoretical basis for `LensTypes.step` path threading |
| Writer monad | Context-accumulation pattern over optic paths |
| Either monad (`flatMap` on coproduct) | `InductiveCasePath.flatMap` / Kleisli composition |
| Railway programming | [[AffineTraversal]] mixed-path split/merge |
