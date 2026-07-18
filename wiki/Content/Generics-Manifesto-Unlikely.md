---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Generics Manifesto — Unlikely

**Parent:** [[Content/Swift-Generics-Manifesto]]  

Requested often, but a poor fit: overcomplicate the model, fight the runtime, or **duplicate better features**.

## Generic protocols

Most-requested: parameterize the protocol itself.

```swift
protocol ConstructibleFromValue<T> {
  init(_ value: T)
}
// Real: ConstructibleFromValue<Float> and ConstructibleFromValue<Double> separately
```

Implies a type may conform **multiple times** with different arguments.

### What people usually want instead

```swift
func foo(strings: Sequence<String>)  // any sequence of String
```

That is **“existential / constrained Sequence with Element == String”**, not multi-conformance generic protocols — covered by **generalized existentials** ([[Content/Swift-Generics-Manifesto]], [[Content/SE-0353-Constrained-Existentials]], [[Content/SE-0346-Primary-Associated-Types]]).

### Why not model `Sequence` as a generic protocol

- You do **not** want one type conforming to `Sequence` in multiple ways (`for..in` breaks).  
- You lose casting to an unbound existential `Sequence` without binding `Element`.  
- Associated types + constrained existentials are the intended design.

**Modern nuance:** SE-0346 `protocol Sequence<Element>` is **primary associated type sugar**, not multi-parameter multi-conformance generic protocols. One conformance, named AT, angle-bracket constraints at use sites.

## Private conformances

```swift
extension X: internal P { }  // public type, non-public conformance
```

Breaks or complicates **dynamic casting** (`value as? P`): which modules see the conformance? Module of the cast? Module where the existential was formed? Never? All bad for static/dynamic coherence.

Overlaps **conditional / overlapping conformances** issues ([[Content/Generics-Manifesto-Major-Extensions]]).

## Retroactive protocol refinement

```swift
extension Q: P {  // every Q is a P
  func foo() { bar() }
}
```

Extremely powerful (map domains: every `Matrix` is a `Graph`) but forces the runtime to chase long/cyclic conformance chains — “efficient implementation nearly impossible” per manifesto.

Cannot sneak this in via `extension<T: P> T: Q` either ([[Content/Generics-Manifesto-Major-Extensions]] structural-extension bounds).

## Related pages

[[Content/Swift-Generics-Manifesto]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0353-Constrained-Existentials]] · [[Content/Generics-Manifesto-Major-Extensions]] · [[TypeTheory/Swift-Existential-Evolution]] · [[People/Doug-Gregor]]
