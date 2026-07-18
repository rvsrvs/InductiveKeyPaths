---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2024
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0408-pack-iteration.md
---

# SE-0408: Pack Iteration

**Proposal:** [SE-0408](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0408-pack-iteration.md)  
**Authors:** Sima Nerush, [[People/Holly-Borla]]  
**Review manager:** [[People/Doug-Gregor]]  
**Status:** **Implemented (Swift 6.0)**  
**Impl:** [apple/swift#67594](https://github.com/apple/swift/pull/67594)  
**Previous:** [[Content/SE-0393-Parameter-Packs]]  

`for-in` over pack expansions — elementwise algorithms with `break`/`continue`/`return`, without throwing short-circuit hacks. Hub: [[TypeTheory/Parameter-Packs]].

## Motivation

Pack expansions are **expression**-oriented. Statement-heavy logic required local functions/closures; short-circuit meant `throw` + `do/catch` (e.g. early exit from multi-element `==`).

## Solution

```swift
func == <each Element: Equatable>(
  lhs: (repeat each Element),
  rhs: (repeat each Element)
) -> Bool {
  for (left, right) in repeat (each lhs, each rhs) {
    guard left == right else { return false }
  }
  return true
}
```

Also:

```swift
func iterate<each Element>(over element: repeat each Element) {
  for element in repeat each element {
    // element: i-th scalar type of the pack
  }
}
```

On the *i*th iteration, the loop variable’s type is the *i*th element of the pack (with matching requirements), conceptually a fresh scalar type parameter.

Pattern matching works:

```swift
for case .one(let value) in repeat each element { … }
```

Pattern expression of `for-in repeat` is evaluated **per iteration** (not fully unrolled eagerly into N evaluations up front in the same way as a pure expression expansion).

## Role in nominal lift

Makes `Equatable` / validation / “all empty?” natural on **abstract tuples** and thus on `struct Tuple<each T>` fields:

```swift
extension Tuple: Equatable where repeat each Element: Equatable {
  static func == (lhs: Self, rhs: Self) -> Bool {
    for (l, r) in repeat (each lhs.value, each rhs.value) {
      guard l == r else { return false }
    }
    return true
  }
}
```

Without SE-0408, the same logic is expressible but ugly (throwing helpers). With it, nominal products over packs match how programmers write loops.

## Future

`guard let` over pack expansions (variadic zip) — [[Content/Parameter-Packs-Future-Directions]].

## Related pages

[[TypeTheory/Parameter-Packs]] · [[Content/SE-0393-Parameter-Packs]] · [[Content/SE-0398-Variadic-Generic-Types]] · [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] · [[Content/Parameter-Packs-Future-Directions]] · [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] · [[People/Holly-Borla]] · [[People/Doug-Gregor]] · [[TypeTheory/ProductCoproduct]]
