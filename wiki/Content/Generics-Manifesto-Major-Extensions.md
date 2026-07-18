---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Generics Manifesto — Major Extensions

**Parent:** [[Content/Swift-Generics-Manifesto]]  

Higher design/implementation cost; significantly more expressivity.

## Conditional conformances (*)

**Landed:** [SE-0143](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0143-conditional-conformances.md) (Swift 4.1 / 4.2 stdlib era)

A generic type conforms to a protocol **only when** some constraint holds:

```swift
extension Array: Equatable where Element: Equatable { }

struct SequenceAdaptor<S: Sequence>: Sequence { }
extension SequenceAdaptor: Collection where S: Collection { }
extension SequenceAdaptor: MutableCollection where S: MutableCollection { }
```

**Design tension:** overlapping conformances (two ways for the same type to conform to the same protocol) — must reject or carefully define. Related impossibility results under **private conformances** ([[Content/Generics-Manifesto-Unlikely]]).

Stdlib motivation in the manifesto intro: “array of Equatable elements is Equatable” for ABI-complete generics.

## Variadic generics

**Status (manifesto):** major open design. **Modern landing (Swift 5.9–6.0):** parameter packs — full wiki ingest under [[TypeTheory/Parameter-Packs]].

| Manifesto sketch | Shipped |
|---|---|
| Abstract over N type params | [[Content/SE-0393-Parameter-Packs]] (`each` / `repeat each`) |
| `ZipSequence` with N sequences | [[Content/SE-0398-Variadic-Generic-Types]] |
| Pack ↔ tuple for storage/return | [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] |
| Elementwise `==` without overload N | [[Content/SE-0408-Pack-Iteration]] |

Problem then: fixed-arity generics force copy-paste (`Zip2Sequence`, `Zip3Sequence`, …). C++11-style `...` sketch in the manifesto became Swift’s `each`/`repeat` design (packs deliberately **not** equated with tuples — SE-0393).

## Extensions of structural types

**Status:** still limited for bare tuples as extension/conformance sites. SE-0393 lists **tuple conformances** via parameterized extensions over non-nominal types as a *future* direction.

**Practical substitute:** **nominal lift** — `struct Tuple<each T> { var value: (repeat each T) }` then conditional conformances on `Tuple` ([[TypeTheory/Parameter-Packs]], SE-0398). Libraries get named products with protocol witnesses without waiting for full structural extension of every tuple shape.

Bounds from manifesto still apply: cannot `extension<T> T` (neither structural nor nominal) — blocks sneaky “every `T: P` also `Q`” (see [[Content/Generics-Manifesto-Unlikely]]).

## IKP note

Conditional conformances are how optics-adjacent stdlib types get `Equatable`/`Hashable` only when elements allow it. **Packs** matter for multi-focus / zip-style combinators and nominal products of foci; IKP’s path spine remains binary (`Root`/`Next`/`Value`) — complementary, not a GADT substitute ([[GADT]]).

## Related pages

[[Content/Swift-Generics-Manifesto]] · [[TypeTheory/Parameter-Packs]] · [[Content/SE-0393-Parameter-Packs]] · [[Content/SE-0398-Variadic-Generic-Types]] · [[Content/Generics-Manifesto-Unlikely]] · [[Content/Generics-Manifesto-Parameterized-Declarations]] · [[Content/Generics-Manifesto-Maybe]] · [[TypeTheory/ProductCoproduct]] · [[People/Doug-Gregor]]
