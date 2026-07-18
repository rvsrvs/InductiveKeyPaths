---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2023
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0393-parameter-packs.md
---

# SE-0393: Value and Type Parameter Packs

**Proposal:** [SE-0393](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0393-parameter-packs.md)  
**Authors:** [[People/Holly-Borla]], John McCall, [[People/Slava-Pestov]]  
**Review manager:** Xiaodi Wu  
**Status:** **Implemented (Swift 5.9)**  

First step of modern **variadic generics**: abstract over a variable number of types and values on **generic functions**. Hub narrative (nominal `Tuple` lift): [[TypeTheory/Parameter-Packs]]. Next: [[Content/SE-0398-Variadic-Generic-Types]].

## Motivation

Without packs, libraries choose:

- `Any…` erasure  
- Single tuple argument  
- Fixed overloads up to an artificial N (stdlib tuple `==` / `<` up to 6)

```swift
// One declaration instead of N overloads
func < <each Element: Comparable>(
  lhs: (repeat each Element),
  rhs: (repeat each Element)
) -> Bool
```

## Core concepts

| Concept | Spelling | Role |
|---|---|---|
| Type parameter pack | `each T` in `<>` | List of types, abstract length |
| Value parameter pack | `repeat each T` parameters / `each x` | List of values |
| Pack expansion | `repeat <pattern with each …>` | Expand pattern into surrounding list |
| Abstract tuple type | `(repeat each T)` | Structural **first-class** container for a pure pack |

Packs are **not** first-class types/values; elements appear via expansions and requirements.

```swift
func zip<each S>(_ sequence: repeat each S) where repeat each S: Sequence { … }
```

Substitution example: if `S := {Array<Int>, Set<String>}`, then `repeat Optional<each S>` → `Optional<Array<Int>>, Optional<Set<String>>`.

## Same-shape requirements

Inferred (no surface syntax in SE-0393): packs used in parallel expansions / same-type-pack requirements must have the **same length**. Notation in the proposal: `shape(T) == shape(U)`.

## Single-element unwrapping

Substituting a one-element pack into `(repeat each T)` yields a **scalar**, not a 1-tuple — avoids ubiquitous `.0` unwraps in the programming model.

## Alternatives rejected (critical for tuple story)

### Modeling packs as tuples with abstract elements

Rejected. Attractive for “all tuples get better,” but:

- Ambiguity: forward flattened vs pass whole tuple  
- Unclear zip  
- Footguns once tuples gain protocol conformances  

Packs stay distinct; converting abstract tuples ↔ packs is layered on later ([[Content/SE-0399-Tuple-of-Value-Pack-Expansion]]).

### Syntax

`repeat each` preferred over bare `...` (conflicts with existing operators / mental model of explicit iteration under substitution).

## Future directions named in SE-0393

| Direction | Later landing |
|---|---|
| Variadic generic **types** | [[Content/SE-0398-Variadic-Generic-Types]] |
| Pack iteration | [[Content/SE-0408-Pack-Iteration]] |
| Pack element projection / destructuring | partial / ongoing |
| **Tuple conformances** via parameterized extensions over non-nominal types | still future — [[Content/Parameter-Packs-Future-Directions]]; libraries use **nominal** `Tuple<each T>` |
| Pack enums / stored property packs / projection | [[Content/Parameter-Packs-Future-Directions]] |

Prehistory of structural EHC: [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]].

## Map to nominal lift

SE-0393 alone lets you write functions over `(repeat each T)` but **not** `struct Tuple<each T>`. Storage of packs as named products needs SE-0398; round-tripping stored tuples as packs needs SE-0399; ergonomic elementwise logic needs SE-0408.

## Related pages

[[TypeTheory/Parameter-Packs]] · [[Content/SE-0398-Variadic-Generic-Types]] · [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] · [[Content/SE-0408-Pack-Iteration]] · [[Content/Parameter-Packs-Future-Directions]] · [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] · [[Content/Generics-Manifesto-Major-Extensions]] · [[People/Holly-Borla]] · [[People/Slava-Pestov]] · [[TypeTheory/ProductCoproduct]]
