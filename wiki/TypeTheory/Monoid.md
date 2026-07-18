---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-18
confidence: high
source: ingest
---

# Monoid

A monoid is a set `A` with a binary operation and a neutral element satisfying two laws. It is the
simplest algebraic structure with composition. See [[TypeTheory/Monad]] for the monad generalisation
(monoid lifted to type constructors) and [[Content/Rocca-Why-Monads-2018]] for Swift examples.

## Definition

```swift
protocol Monoid {
    static func append(_ left: Self, _ right: Self) -> Self
    static var empty: Self { get }
}
```

**Laws:**

| Law | Equation |
|---|---|
| Left neutrality | `append(empty, x) == x` |
| Right neutrality | `append(x, empty) == x` |
| Associativity | `append(append(x,y),z) == append(x,append(y,z))` |

## Concrete Instances in Swift

| Type | `append` | `empty` |
|---|---|---|
| `String` | Concatenation | `""` |
| `[A]` | Array concat | `[]` |
| `Int` (additive) | `+` | `0` |
| `Int` (multiplicative) | `*` | `1` |
| `Bool` (any) | `\|\|` | `false` |
| `Bool` (all) | `&&` | `true` |

## Stdlib: `AdditiveArithmetic` ([[Content/SE-0233-AdditiveArithmetic]])

Swift 5 introduced `AdditiveArithmetic` as a **weakening of `Numeric`**:

```swift
protocol AdditiveArithmetic: Equatable {
    static var zero: Self { get }
    static func + (lhs: Self, rhs: Self) -> Self
    static func - (lhs: Self, rhs: Self) -> Self
    // +=, -=
}
// Numeric: AdditiveArithmetic & ExpressibleByIntegerLiteral + * / magnitude …
```

| Algebra (approx.) | Protocol |
|---|---|
| Additive monoid (`+`, `0`) | subset of `AdditiveArithmetic` |
| Additive group (`+`, `0`, `-`) | **`AdditiveArithmetic`** |
| Ring (`+` and `*`) | **`Numeric`** |

Motivation: **vectors** share additive structure with scalars without ring multiplication or integer-literal conversion (dynamically shaped tensors, `x * 1` overload ambiguity). Default `zero` via `ExpressibleByIntegerLiteral` keeps existing scalar code source-compatible.

Do not confuse with optics **`Monoidal`** (profunctor multi-focus sequencing) on [[Optics/Profunctor-Optics]].

## Role in InductiveKeyPath

The `components: [AnyKeyPath]` array inside `InductiveKeyPath` and `InductiveCasePath` forms a
monoid under concatenation — this is the structural basis for the prefix partial order (`isSubpath`,
`isSuperpath`) and the path algebra operators. See [[OpticsAlgebra]], [[CategoryTheory]].

The Writer monad in [[TypeTheory/ProductCoproduct]] requires `A` to be a `Monoid` so that `flatMap`
can concatenate accumulated context (e.g. `[Log]`) across pipeline stages.

## Related pages

[[Content/SE-0233-AdditiveArithmetic]] · [[TypeTheory/Monad]] · [[TypeTheory/ProductCoproduct]] · [[OpticsAlgebra]] · [[CategoryTheory]] · [[Optics/Fold]]
