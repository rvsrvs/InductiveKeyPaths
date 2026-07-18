---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Generics Manifesto — Parameterizing Other Declarations

**Parent:** [[Content/Swift-Generics-Manifesto]]  

Declarations that historically could not take generic parameters — natural extensions of the generics model.

## Generic typealiases

**Landed:** [SE-0048](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0048-generic-typealias.md) (Swift 3)

```swift
typealias StringDictionary<Value> = Dictionary<String, Value>
```

Still **aliases** (no new nominal type). Useful sugar for constrained existential / manifesto `AnySequence<Element>` sketches — [[Content/Swift-Generics-Manifesto]] existentials section.

## Generic associated types

**Status (manifesto):** proposed; not a core “everyday” feature in the same way as SE-0346 PATs.

```swift
protocol Wrapper {
  associatedtype Wrapped<T>
  static func wrap<T>(_ t: T) -> Wrapped<T>
}
```

Conformers supply a **generic** nested type/typealias. Manifesto note: addresses many use cases also served by **higher-kinded types** ([[Content/Generics-Manifesto-Maybe]], [[TypeTheory/Higher-Kinded-Types]]) with lower implementation complexity.

## Generic subscripts

**Landed:** [SE-0148](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0148-generic-subscripts.md) (Swift 4)

```swift
extension Collection {
  subscript<Indices: Sequence>(indices: Indices) -> [Element]
    where Indices.Element == Index { … }
}
```

## Generic constants

**Status:** wishlist. `let` with generic parameters for named literals:

```swift
let π<T: ExpressibleByFloatLiteral>: T = 3.14159…
```

Especially useful for Clang-imported macros.

## Parameterized extensions

**Status:** partially realized via modern `where` / concrete extensions; full “extension list with free type params + structural match” is the general vision.

Examples from the manifesto:

```swift
extension<T> Array where Element == T? {
  var someValues: [T] { … }
}

// sugar for concrete specializations:
extension Array<String> { … }
```

Also protocol extensions with free type parameters. Overlaps **concrete same-type requirements** ([[Content/Generics-Manifesto-Removing-Restrictions]]).

## Related pages

[[Content/Swift-Generics-Manifesto]] · [[Content/Generics-Manifesto-Removing-Restrictions]] · [[Content/Generics-Manifesto-Maybe]] · [[TypeTheory/Higher-Kinded-Types]] · [[Content/SE-0346-Primary-Associated-Types]] · [[People/Doug-Gregor]]
