---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2020
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0283-tuples-are-equatable-comparable-hashable.md
---

# SE-0283: Tuples Conform to Equatable, Comparable, and Hashable

**Proposal:** [SE-0283](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0283-tuples-are-equatable-comparable-hashable.md)  
**Author:** Alejandro Alonso  
**Review manager:** Saleem Abdulrasool  
**Status:** **Returned for revision** (implementation shipped then **reverted**; see history)  
**Impl (historical):** [apple/swift#28833](https://github.com/apple/swift/pull/28833)  
**Reverted:** [apple/swift#34492](https://github.com/swiftlang/swift/pull/34492)  
**Decision notes:** [Acceptance rationale](https://forums.swift.org/t/accepted-se-0283-tuples-conform-to-equatable-comparable-and-hashable/36658) · [Implementation issues](https://forums.swift.org/t/implementation-issues-with-se-0283-tuples-are-ehc/46946)

Special-case **protocol conformances for structural tuples** (EHC = Equatable / Comparable / Hashable). Important prehistory for [[TypeTheory/Parameter-Packs]]: *why* people want tuples to be first-class products, and why **nominal lift** / pack-based conformances are the long-term path.

Related free functions (not full protocol conformances): [SE-0015](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0015-tuple-comparison-operators.md) tuple comparison operators (fixed arity).

## Motivation

Tuples cannot generally conform to protocols. That blocks ordinary stdlib use:

```swift
let points = [(x: 128, y: 316), (x: 0, y: 0)]
points.contains((x: 0, y: 0))  // needs Equatable
points.sorted()                // needs Comparable
Set(points)                    // needs Hashable
```

Also breaks conditional / synthesized conformances on types that *contain* tuples:

```swift
struct Restaurant: Equatable {  // fails if location is a bare tuple field
  let name: String
  let location: (latitude: Int, longitude: Int)
}
```

Users migrate to **structs** for the same product shape — tuples feel second-class.

## Proposed solution

If **every** element of a tuple conforms to `P ∈ {Equatable, Comparable, Hashable}`, the tuple type itself conforms to `P`.

| Protocol | Rule of thumb |
|---|---|
| **Equatable** | Elementwise `==`; **labels ignored** (same as SE-0015) |
| **Comparable** | Lexicographic elementwise order; labels ignored |
| **Hashable** | Combine all elements into the hasher; labels ignored |

```swift
(1, 2, 3) == (1, 2, 3)           // true
(x: 0, y: 0) == (0, 0)           // true — labels do not affect equality
(x: 0, y: 0) < (1, 0)            // true
(x: 0, y: 0).hashValue == (0, 0).hashValue
```

Not a general “any protocol for any tuple” feature — only EHC.

## Implementation character

Because tuples are **non-nominal**, the proposal relied on **runtime / compiler builtins**, not ordinary `extension (…): Equatable` in the stdlib:

- Additive ABI story; special entry points  
- Intended to back-deploy to earlier Swift 5.x clients  
- Explicitly framed as **technical debt** until real structural conformances + variadic generics exist  

Alternatives considered: wait for general tuple protocol conformances — rejected at proposal time in favor of shipping the high-value EHC cases first.

## History of the status line

| Phase | What happened |
|---|---|
| Review | Accepted (with rationale thread) |
| Implementation | Landed in the compiler/runtime |
| Aftermath | **Implementation issues** → proposal marked **returned for revision**; implementation **reverted** |
| Today | Do **not** treat SE-0283 as a stable “tuples are Equatable” language guarantee; check current stdlib/toolchain for what comparison/containment APIs exist |

The wiki records the **design intent and failure mode**: special-casing structural products is hard; the language still wants a cleaner story.

## Future directions (as written then)

- Other structural conformances (`Codable` for tuples, metatype `Hashable`, existential EHC, …)  
- When **tuple extensions + variadic generics** exist, reimplement EHC as ordinary stdlib code; old clients keep runtime builtins  

That “when” is exactly the pack era:

| Mechanism | Role |
|---|---|
| [[Content/SE-0393-Parameter-Packs]] | One `==` over `(repeat each Element)` instead of N overloads |
| [[Content/SE-0408-Pack-Iteration]] | Natural elementwise loop for `==` |
| [[Content/SE-0398-Variadic-Generic-Types]] | `struct Tuple<each T>` with **real** conditional conformances |
| SE-0393 “tuple conformances” future | `extension<each T: Equatable> (repeat each T): Equatable` — still future |
| [[Content/Parameter-Packs-Future-Directions]] | Pack enums, stored packs, concrete-tuple expansion |

## Map to nominal lift

SE-0283 tried to make **structural** tuples first-class protocol witnesses via magic.

[[TypeTheory/Parameter-Packs]] recommends the library path that does not need that magic:

```swift
struct Tuple<each Element> {
  var value: (repeat each Element)
}
extension Tuple: Equatable where repeat each Element: Equatable { … }
```

Same user goal (`Set` of products, `contains`, sort keys); **nominal** type owns the conformance. Structural abstract tuples remain the efficient packing of elements.

## Related pages

[[TypeTheory/Parameter-Packs]] · [[Content/Parameter-Packs-Future-Directions]] · [[Content/SE-0393-Parameter-Packs]] · [[Content/SE-0398-Variadic-Generic-Types]] · [[Content/SE-0408-Pack-Iteration]] · [[Content/Generics-Manifesto-Major-Extensions]] · [[TypeTheory/ProductCoproduct]] · [[TypeTheory/Swift-Existential-Evolution]]
