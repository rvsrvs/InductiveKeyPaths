---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-15
confidence: high
source: memory-migration
---

# KeyPathElement

Base protocol `InductiveKeyPathElement<Root, Value>` for all path types. Covers only the two endpoints; the full inductive structure lives in the concrete enum.

```swift
public protocol InductiveKeyPathElement<Root, Value>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    var keyPath: KeyPath<Root, Value> { get }
}
```

**Design intent:** Intentionally carries no `Next` or `Tail`. Generic code that doesn't need intermediate types is written against `InductiveKeyPathElement`; code that inspects intermediate types constrains on `InductiveKeyPath<Root, Next, Value>` directly.

`KeyPath<Root, Value>` itself conforms to `InductiveKeyPathElement` via an extension in `LensTypes.swift` — making it a leaf endpoint of the type hierarchy.

**Parallel:** `InductiveCasePathElement<Root, Value>` is the equivalent for [[InductiveCasePath]].

**Used in:** `.branch` case of [[InductiveKeyPath]] as `any InductiveKeyPathElement<Next, Value>` — the existential that enables the inductive recursion at the cost of erasing the child's inner `Next` type. See [[GADT]].

**Protocol stack:**
```
InductiveKeyPathElement<Root, Value>   — base: keyPath endpoint
     ↑ conformed to by
InductiveKeyPath<Root, Next, Value>    — full inductive structure
     ↑ conformed to by  
DependentTypes-bearing structs         — type-level encoding
```
See [[DependentTypes]].
