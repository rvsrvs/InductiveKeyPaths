---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: medium
source: ingest
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Generics Manifesto — Maybe

**Parent:** [[Content/Swift-Generics-Manifesto]]  

Features that *could* fit Swift’s generics system, but need a strong answer to: **how do everyday Swift developers benefit?** Without that, they stay speculative.

## Dynamic dispatch for protocol-extension members

Only protocol **requirements** dynamically dispatch. Extension members on the protocol type use the extension’s implementation — classic gotcha:

```swift
let p: P = X()
p.foo() // requirement → X.foo()
p.bar() // extension-only → P.bar(), not X.bar()
```

Alternative model: extension members also dynamically dispatch. Surprising either way; manifesto leaves it open.

## Named generic parameters

Positional args only today (`Dictionary<String, Int>`). Labels:

```swift
Dictionary<Key: String, Value: Int>
```

More useful if **default generic arguments** exist (skip middle defaults by name) — [[Content/Generics-Manifesto-Minor-Extensions]].

## Generic value parameters

Generics over **values**, not only types:

```swift
struct MultiArray<T, let Dimensions: Int> { … }
```

Enables fixed-length arrays/vectors, dimensional analysis. Touches **constant expressions** and edges of dependent typing — hence “maybe.” Related theory: [[TypeTheory/Identity-Types]] / dependent types discussions, not Swift features.

## Higher-kinded types

Full note: [[TypeTheory/Higher-Kinded-Types]].

Allow relating `Self<T>` and `Self<U>` inside a protocol (e.g. `map` returns the **same kind** of collection with a new element type: `Array`→`Array`, `Set`→`Set`). Manifesto sketch uses a “similarity” constraint `~=`:

```swift
protocol Functor {
  associatedtype A
  func fmap<FB>(f: (A) -> FB.A) -> FB where FB ~= Self
}
```

**Lower-complexity substitute in manifesto:** generic associated types ([[Content/Generics-Manifesto-Parameterized-Declarations]]).

**IKP / optics:** Swift’s lack of HKT is why monadic/optic encodings stay concrete or protocol-witness based rather than a single `Functor` abstraction — [[TypeTheory/Monad]], [[Content/Rocca-Why-Monads-2018]], [[Optics/Profunctor-Optics]].

## Specifying type arguments for generic functions

**Manifesto:** not in scope for Swift 4. Type arguments for functions are inference-only; one cannot write `f<Int>` as a first-class specialized value easily.

```swift
let x = f<Int>  // wished: x has type (Int) -> Void
```

Some of this space later improved via other means; still not full explicit specialization everywhere.

## Related pages

[[Content/Swift-Generics-Manifesto]] · [[TypeTheory/Higher-Kinded-Types]] · [[Content/Generics-Manifesto-Parameterized-Declarations]] · [[Content/Generics-Manifesto-Unlikely]] · [[TypeTheory/Monad]] · [[People/Doug-Gregor]]
