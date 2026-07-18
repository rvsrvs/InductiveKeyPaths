---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Generics Manifesto — Removing Unnecessary Restrictions

**Parent:** [[Content/Swift-Generics-Manifesto]]  
**Author framing:** [[People/Doug-Gregor]]  

Restrictions that fall out of **implementation limits**, not intentional design. No new syntax required — “intended to exist in the model we have today.”

## Recursive protocol constraints (*)

**Landed:** [[Content/SE-0157-Recursive-Protocol-Constraints]] (Swift 4.1)

An associated type may be required to conform to its **enclosing** protocol (or a refinement):

```swift
protocol Sequence {
  associatedtype SubSequence: Sequence  // once illegal
}
```

Without this, every client of `SubSequence` re-states “must be a Sequence,” and the abstraction’s intent is not in the protocol itself.

## Nested generics

**Landed:** Swift 3.1 ([#44055](https://github.com/swiftlang/swift/issues/44055))

```swift
struct X<T> {
  struct Y<U> { }
}
```

Generic types nested in generic types — pure implementation completeness.

## Concrete same-type requirements

**Landed:** Swift 3.1 ([#43621](https://github.com/swiftlang/swift/issues/43621))

Constrained extensions may fix a type parameter to a **concrete** type:

```swift
extension Array where Element == String {
  func makeSentence() -> String { … }
}
```

Related sugar (`extension Array<String>`) is discussed under **parameterized extensions** — [[Content/Generics-Manifesto-Parameterized-Declarations]].

## IKP note

Recursive AT constraints (SE-0157) are the type-level cousin of “the next path segment is still a path” — not the same as value-level `.branch` recursion, but the same honesty about nested structure. See [[TypeTheory/Swift-Existential-Evolution]].

## Related pages

[[Content/Swift-Generics-Manifesto]] · [[Content/SE-0157-Recursive-Protocol-Constraints]] · [[Content/Generics-Manifesto-Parameterized-Declarations]] · [[Content/Generics-Manifesto-Minor-Extensions]] · [[People/Doug-Gregor]]
