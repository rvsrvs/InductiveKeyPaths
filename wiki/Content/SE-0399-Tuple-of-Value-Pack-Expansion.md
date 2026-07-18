---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2023
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0399-tuple-of-value-pack-expansion.md
---

# SE-0399: Tuple of Value Pack Expansion

**Proposal:** [SE-0399](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0399-tuple-of-value-pack-expansion.md)  
**Authors:** Sophia Poirier, [[People/Holly-Borla]]  
**Review manager:** Xiaodi Wu  
**Status:** **Implemented (Swift 5.9)**  
**Previous:** [[Content/SE-0393-Parameter-Packs]], [[Content/SE-0398-Variadic-Generic-Types]]  

Enables pack expansion over **abstract tuple values** — the bridge that makes stored `(repeat each T)` fields on nominal types usable as packs again. Hub: [[TypeTheory/Parameter-Packs]].

## Motivation

After SE-0393/0398:

- Packs live in function params or **inside** abstract tuples for returns/storage.  
- No way to **reference pack elements** of a tuple value returned from another function or stored on `struct S<each T>`.  

Without this, `Tuple<each T>.value` is a dead end for pack-based algorithms.

## Abstract tuple

| Term | Meaning |
|---|---|
| **Abstract tuple type** | Tuple of unknown length/types whose elements are **exactly one** unlabeled type parameter pack — i.e. `(repeat each T)` |
| **Abstract tuple value** | Value of that type |

```swift
func tuplify<each T>(_ value: repeat each T) -> (repeat each T) {
  (repeat each value)
}

func example<each T>(_ value: repeat each T) {
  let abstractTuple = tuplify(repeat each value)
  repeat print(each abstractTuple)   // SE-0399: OK

  let concreteTuple = (true, "two", 3)
  // repeat print(each concreteTuple)  // invalid

  let mixed = (1, repeat each value)
  // repeat print(each mixed)          // invalid
}
```

## Pack vs tuple (still distinct)

```swift
func example<each T>(
  packElements value: repeat each T,
  tuple: (repeat each T)
) {
  print((repeat each value))                 // pack → tuple for print
  print((repeat each tuple))                 // expand abstract tuple
  print((repeat (each value, each tuple)))   // zip-style parallel expansion
}
```

Evaluation of `repeat each <tuple expr>` evaluates the tuple **once**, then iterates elements (like binding a temp).

## Design choices

- No required `.element` accessor on abstract tuples (avoid reserved labels / source break).  
- Future: expand **concrete** tuples; expand packs among mixed labeled elements; arrays as packs.

## Role in nominal lift

```swift
struct Tuple<each Element> {
  var value: (repeat each Element)
}

func mapFirsts<each T: Collection>(_ t: Tuple<repeat each T>) -> (repeat (each T).Element?) {
  // need SE-0399 to treat t.value as a pack:
  (repeat (each t.value).first)
}
```

SE-0398 stores the pack; SE-0399 **opens the structural box** without abandoning the nominal wrapper.

## Future

Concrete-tuple expansion, mixed tuples, array packs — [[Content/Parameter-Packs-Future-Directions]].

## Related pages

[[TypeTheory/Parameter-Packs]] · [[Content/SE-0393-Parameter-Packs]] · [[Content/SE-0398-Variadic-Generic-Types]] · [[Content/SE-0408-Pack-Iteration]] · [[Content/Parameter-Packs-Future-Directions]] · [[People/Holly-Borla]]
