---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2023
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0398-variadic-types.md
---

# SE-0398: Allow Generic Types to Abstract Over Packs

**Proposal:** [SE-0398](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0398-variadic-types.md)  
**Authors:** [[People/Slava-Pestov]], [[People/Holly-Borla]]  
**Review manager:** Frederick Kellison-Linn  
**Status:** **Implemented (Swift 5.9)**  
**Previous:** [[Content/SE-0393-Parameter-Packs]]  

Extends type parameter packs from functions to **generic type declarations** — the SE that makes **`struct Tuple<each T>`** (and `ZipSequence<each S>`) expressible. Hub: [[TypeTheory/Parameter-Packs]].

## Motivation

SE-0393 can write:

```swift
func zip<each S>(_ seq: repeat each S) -> ??? where repeat each S: Sequence
```

but the return type needs **arbitrarily many** type parameters. Fixed `Zip2Sequence` / `Zip3Sequence` copy-paste returns without packs on types.

## Proposed solution

`each` in a type’s generic parameter list; stored properties may use pack expansions **inside** tuples / functions / other variadic types:

```swift
struct ZipSequence<each S: Sequence>: Sequence {
  typealias Element = (repeat (each S).Element)
  let seq: (repeat each S)

  func makeIterator() -> Iterator {
    Iterator(iter: (repeat (each seq).makeIterator()))
  }

  struct Iterator: IteratorProtocol {
    typealias Element = (repeat (each S).Element)
    var iter: (repeat (each S).Iterator)
    mutating func next() -> Element? { … }
  }
}

func zip<each S>(_ seq: repeat each S) -> ZipSequence<repeat each S>
  where repeat each S: Sequence
```

### Nominal product lift (the `Tuple` pattern)

```swift
struct Tuple<each Element> {
  var value: (repeat each Element)
}

// Empty product:
// Tuple<>  /  V< >  — pack substituted with {}
```

This is the language mechanism for **lifting** a structural abstract tuple into a **nominal** type constructor that can:

- appear in public API as `Tuple<Int, String, Bool>`  
- receive extensions and **conditional conformances** (`where repeat each Element: Equatable`)  
- nest other variadic types  

See [[TypeTheory/Parameter-Packs]] for the full design angle.

## Design rules (essentials)

| Rule | Detail |
|---|---|
| Declarations | Struct, class, actor, typealias; **enums deferred** |
| One pack per type | `struct S<each T, each U>` illegal; nest types for multiple packs |
| Scalar + pack | `struct S<T, each U, V>` — pack fills the middle of the argument list |
| Empty pack | `S<Int, Float>` can mean `U := {}` if `T`/`V` are the scalars |
| Stored properties | Expansion **nested** in tuple/function/variadic type — not `var x: repeat each T` |
| Nested variadic | Nested type inside variadic outer is also variadic |

```swift
struct S<each T> {
  var a: (repeat each Array<T>)      // OK
  var b: (repeat each T) -> Int      // OK
  var c: Other<repeat each T>        // OK
  // var bad: repeat each T          // not in this proposal
}
```

## Referencing

```swift
struct V<each T> {}
V< >.self                 // empty pack
V<Int, String>.self       // pack {Int, String}

struct S<T, each U, V> {}
S<Int, Float>.self        // U empty
S<Int, Bool, Float>.self  // U = {Bool}
```

`V` alone (no `<>`) does not mean empty pack — only where inference / `Self` allows unconstrained pack.

## IKP / optics

Variadic **products** (`Tuple`, multi-zip) complement binary path spines. Multi-focus optics can target `Tuple<each Field>` as a nominal product of foci without inventing `Focus2`…`Focus6` types. Still orthogonal to [[GADT]] (sums / intermediate path types).

## Future (enums, stored packs)

Variadic **enums** and **stored property packs** (`var x: repeat each T`) are deferred — [[Content/Parameter-Packs-Future-Directions]].

## Related pages

[[TypeTheory/Parameter-Packs]] · [[Content/SE-0393-Parameter-Packs]] · [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] · [[Content/SE-0408-Pack-Iteration]] · [[Content/Parameter-Packs-Future-Directions]] · [[Content/Generics-Manifesto-Major-Extensions]] · [[TypeTheory/ProductCoproduct]] · [[People/Slava-Pestov]] · [[People/Holly-Borla]]
