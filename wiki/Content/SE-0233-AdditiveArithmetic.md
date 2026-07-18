---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2018
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0233-additive-arithmetic-protocol.md
---

# SE-0233: Make `Numeric` refine a new `AdditiveArithmetic` protocol

**Proposal:** [SE-0233](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0233-additive-arithmetic-protocol.md)  
**Author:** Richard Wei  
**Review manager:** Chris Lattner  
**Status:** **Implemented (Swift 5.0)**  
**Impl:** [apple/swift#20422](https://github.com/apple/swift/pull/20422)  
**Decision:** [Accepted](https://forums.swift.org/t/accepted-se-0233-make-numeric-refine-a-new-additivearithmetic-protocol/17751)

Splits additive structure out of `Numeric` so **scalars and vectors** can share `+`, `-`, and `zero` without forcing ring multiplication or integer-literal conversion. Rough math analogue: **additive group** (not a full ring).

Knowledge: [[TypeTheory/Monoid]] (related algebraic structure). Distinct from optics `Monoidal` (profunctor constraint) on [[Optics/Profunctor-Optics]].

## Motivation

Pre-Swift 5, `Numeric` refined `ExpressibleByIntegerLiteral` and required full arithmetic including `*` / `*=`. Problems for vector types:

| # | Problem |
|---|---|
| 1 | **Math:** vector spaces are not rings — vector–vector `*` is not standard (would be wrong as a `Numeric` requirement). |
| 2 | **Literals:** `ExpressibleByIntegerLiteral` needs `init(integerLiteral:)` but dynamically shaped vectors need a shape (`init(repeating:shape:)`). |
| 3 | **Ambiguity:** libraries overload `*` for element-wise vs scalar multiply; with vectors also expressible as integer literals, `x * 1` is ambiguous. |

## Solution

```swift
public protocol AdditiveArithmetic: Equatable {
    static var zero: Self { get }
    static func + (lhs: Self, rhs: Self) -> Self
    static func += (lhs: inout Self, rhs: Self)
    static func - (lhs: Self, rhs: Self) -> Self
    static func -= (lhs: inout Self, rhs: Self)
}

public protocol Numeric: AdditiveArithmetic, ExpressibleByIntegerLiteral {
    associatedtype Magnitude: Comparable, Numeric
    // * / *=, magnitude, init(exactly:) …
}
```

- `Numeric` keeps ring-like behaviour; **refines** `AdditiveArithmetic`.  
- Default `zero` for types that are already `ExpressibleByIntegerLiteral`:

```swift
extension AdditiveArithmetic where Self: ExpressibleByIntegerLiteral {
    public static var zero: Self { 0 }
}
```

- Unary prefix `+` moves to `AdditiveArithmetic`.

Vectors / vector protocols conform to **`AdditiveArithmetic` only**; scalars remain `Numeric`.

## Source / ABI

| Aspect | Impact |
|---|---|
| Source | Fully source-compatible (default `zero` for existing numerics) |
| ABI | Hierarchy change — had to land before Swift 5 ABI freeze |
| Resilience | Hierarchy change is permanent |

## Alternatives rejected

1. Drop `ExpressibleByIntegerLiteral` from `Numeric` without a new protocol — breaks generic code using `0`; math argument that rings-with-unity have a map from ℤ.  
2. Also introduce `MultiplicativeArithmetic` — natural algebraically, unclear practical payoff.  
3. Use `init()` instead of `zero` — ambiguous for matrices (zero vs identity).

## Algebraic reading (for the wiki)

| Structure | Rough Swift surface |
|---|---|
| Additive monoid | `+` + `zero` (associative, neutral) |
| Additive group | above + subtraction (additive inverse) → **`AdditiveArithmetic`** |
| Ring | group under `+` and monoid under `*` → **`Numeric`** (with extra stdlib requirements) |

[[TypeTheory/Monoid]] documents the general monoid laws; `AdditiveArithmetic` is the stdlib’s additive-group-shaped protocol (equatable values, operators as static methods).

## Relation to SE-0157

[[Content/SE-0157-Recursive-Protocol-Constraints]]’s detailed design still mentions an older `Arithmetic` associated-type shape (`Magnitude: Arithmetic`). SE-0233 is the **numeric hierarchy** cleanup that landed as `AdditiveArithmetic` / refined `Numeric` in Swift 5 — same stdlib modernization era as recursive collection constraints, different concern.

## Relationship to InductiveKeyPath / optics

| Use | Relevance |
|---|---|
| Generic fold/sum over foci | Algorithms over `AdditiveArithmetic` foci (counts, vector accumulators) without requiring full `Numeric` |
| Path algebra monoid | IKP’s path concatenation monoid is **list concat**, not numeric `+` — see [[TypeTheory/Monoid]] |
| Profunctor `Monoidal` | Unrelated name collision — sequencing multi-focus optics ([[Optics/Profunctor-Optics]]) |

## Related pages

[[TypeTheory/Monoid]] · [[Content/SE-0157-Recursive-Protocol-Constraints]] · [[TypeTheory/ProductCoproduct]] · [[Optics/Fold]] · [[Optics/Traversal]] · [[TypeTheory/Opaque-Types]]
