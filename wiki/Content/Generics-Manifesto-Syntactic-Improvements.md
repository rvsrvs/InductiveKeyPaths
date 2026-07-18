---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Generics Manifesto — Syntactic Improvements

**Parent:** [[Content/Swift-Generics-Manifesto]]  

Surface-syntax changes that do not enlarge the semantic model much (or duplicate protocol-extension power).

## Default implementations in protocols (*)

Allow method bodies **in the protocol** as defaults (vs only in extensions). Manifesto notes this is largely sugar over **protocol extensions**, which already provide defaults:

```swift
protocol Bag {
  func contains(_ element: Element) -> Bool
  func containsAll<S: Sequence>(… ) -> Bool { /* default body */ }
}
```

Today’s idiomatic form remains `extension Bag { … }`.

## Moving `where` outside angle brackets (*)

**Landed:** [SE-0081](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0081-move-where-expression.md) (Swift 3)

Combat **angle-bracket blindness**:

```swift
// before (conceptual)
func f<S: Sequence where S.Element == Int>(…)

// after
func f<S: Sequence>(…) where S.Element == Int
```

Important parts (name, parameters, result) precede secondary constraints.

## Renaming `protocol<…>` to `Any<…>` (*)

**Landed (different surface):** [SE-0095](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0095-any-as-existential.md) (Swift 3) — composition as **`P1 & P2`**, not manifesto `Any<P1,P2>`.

Old oddity:

```swift
var x: protocol<NSCoding, NSCopying>
typealias Any = protocol<>
```

Manifesto preferred “Any type that conforms to…”. Final Swift 3 choice: infix `&`. Later **[[Content/SE-0335-Existential-Any]]** reuses the word `any` as the **explicit existential** keyword (dual of `some`), distinct from empty composition.

Feeds generalized-existentials spelling debates — [[Content/Swift-Generics-Manifesto]] existentials section · [[TypeTheory/Swift-Existential-Evolution]].

## Related pages

[[Content/Swift-Generics-Manifesto]] · [[Content/SE-0335-Existential-Any]] · [[Content/Generics-Manifesto-Minor-Extensions]] · [[TypeTheory/Opaque-Types]] · [[People/Doug-Gregor]]
