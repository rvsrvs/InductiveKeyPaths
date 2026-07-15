---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-15
confidence: high
source: ingest
article-date: 2017-11-19
article-updated: 2018-09-08
url: https://broomburgo.github.io/fun-ios/post/lenses-and-prisms-in-swift-a-pragmatic-approach/
---

# Lenses and Prisms in Swift: a Pragmatic Approach

**Author:** [[People/Elviro-Rocca]]  
**Published:** 2017-11-19 (updated 2018-09-08)  
**Source:** [Fun iOS blog](https://broomburgo.github.io/fun-ios/post/lenses-and-prisms-in-swift-a-pragmatic-approach/)

A pragmatic introduction to [[Lens]] and [[Prism]] in Swift. Emphasises composability as the payoff
and grounds the concept in practical LoginPage-style examples before addressing laws and the
categorical duality with [[AffineTraversal]].

## Core Definitions

**Lens** — encapsulates a read/write relationship over **product types** (struct/class):

```swift
struct Lens<Whole, Part> {
    let get: (Whole) -> Part
    let set: (Whole, Part) -> Whole
}
```

**Prism** — handles **sum types** (enum), where extraction may fail:

```swift
struct Prism<Whole, Part> {
    let tryGet: (Whole) -> Part?
    let inject: (Part) -> Whole
}
```

**Affine** — bridges lens and prism; either focuses on something or nothing. Equivalent to
[[AffineTraversal]] in this library's taxonomy.

## Implementation Pattern

Lenses are stored as static properties inside a nested enum namespace so they have a single
instance available across the app lifetime:

```swift
extension Person {
    enum lens {
        static let name = Lens<Person, String>(
            get: { $0.name },
            set: { person, name in Person(name: name, age: person.age) }
        )
    }
}
```

Since Swift 4, trivial struct lenses can be derived directly from `WritableKeyPath` — no boilerplate
needed. Enum prisms still require Sourcery or equivalent code generation.

## Composition Strategies

| Strategy | Operator | Description |
|---|---|---|
| Vertical | `then` | Chain lens/prism from parent → child → grandchild |
| Horizontal | `zip` | Combine lenses sharing the same `Whole`, focus on multiple parts |
| Function | `•` | General function composition for mixed lens/prism chains |

Vertical composition (`then`) builds paths identical in spirit to [[InductiveKeyPath]]'s
`branch(keyPath:child:)`. Horizontal zip has no direct InductiveKeyPath counterpart yet.

## Lens Laws

Three laws verified via property-based testing (e.g. SwiftCheck):

| Law | Equation | Meaning |
|---|---|---|
| `getSet` | `set(whole, get(whole)) == whole` | Setting extracted value leaves whole unchanged |
| `setGet` | `get(set(whole, part)) == part` | Getting after setting returns the set value |
| `setSet` | `set(set(w, p1), p2) == set(w, p2)` | Last set wins (idempotence) |

These correspond directly to [[LensLaws]] P1/P2/P3.

## Prism Laws

Analogous round-trip invariants hold for prisms:
- `tryGet(inject(part)) == .some(part)` — round-trip through inject recovers the part
- `inject(tryGet(whole)!) == whole` when `tryGet` succeeds — round-trip through tryGet recovers whole

See [[PrismLaws]].

## Mathematical Perspective (Duality)

Reversing all function arrows transforms a product type (struct/class) into a coproduct type (enum).
This categorical duality formally derives prisms from lenses — the arrow-reversal interpretation
connects to [[CategoryTheory]].

## Relevance to InductiveKeyPath

| Article concept | InductiveKeyPath equivalent |
|---|---|
| `Lens<Whole, Part>` (get + set) | [[InductiveKeyPath]] + `WritableKeyPath` (Plan 4) |
| `Prism<Whole, Part>` (tryGet + inject) | [[InductiveCasePath]] |
| Affine (Lens ∘ Prism) | [[AffineTraversal]] |
| `then` vertical composition | `branch(keyPath:child:)` |
| Laws via SwiftCheck | [[LensLaws]], [[PrismLaws]] |
