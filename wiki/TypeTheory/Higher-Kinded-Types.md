---
type: knowledge
domain: tech
created: 2026-07-18
updated: 2026-07-18
confidence: medium
source: ingest
---

# Higher-Kinded Types (HKT)

**Higher-kinded types** abstract over **type constructors** (things of kind `* → *`), not only over ground types (`*`). In Swift terms: talk about `Array` / `Optional` / `Result` as parameters, not only `Array<Int>`.

**Manifesto home:** [[Content/Generics-Manifesto-Maybe]] (Doug Gregor “Maybe” section). Parent catalogue: [[Content/Swift-Generics-Manifesto]].

## What problem they solve

Relate two specializations of the **same** nominal type inside a protocol. Classic: `map` preserves the **shape** of the container:

```text
Array<Int>.map  → Array<String>
Set<Int>.map    → Set<String>
// not Array → Set
```

Without HKT, a `Functor`-style protocol cannot say “return `Self` but with a different type argument.”

Manifesto-era sketch (similarity constraint `~=`):

```swift
protocol Functor {
  associatedtype A
  func fmap<FB>(f: (A) -> FB.A) -> FB where FB ~= Self
}
```

## Swift today

Swift has **no** first-class HKT. Workarounds:

| Approach | Tradeoff |
|---|---|
| Concrete methods per type (`Array.map`, `Optional.map`) | No single `Functor` abstraction |
| Protocols with associated types + witnesses | Can model some laws; not full constructor abstraction |
| Generic associated types (manifesto) | Lower complexity than full HKT; partial overlap — [[Content/Generics-Manifesto-Parameterized-Declarations]] |
| Libraries / macros simulating HKT | Encoding tax |

[[Content/Rocca-Why-Monads-2018]] and [[TypeTheory/Monad]] discuss the monadic case: monads need `M<_>` as a parameter; Swift forces monomorphized or ad-hoc encodings.

## Not the same as…

| Feature | Difference |
|---|---|
| **Primary associated types** ([[Content/SE-0346-Primary-Associated-Types]]) | Constrain ATs of *one* conformance; not abstract over the constructor |
| **Generic protocols** (manifesto **Unlikely**) | Multiple conformances with different args; wrong tool for Sequence |
| **Existentials** | Hide a ground type, not abstract a constructor |
| **GADT** ([[GADT]]) | Per-constructor type indices at the *value* level; dual problem space |

## Optics / IKP

Profunctor / van Laarhoven optics in Haskell rely heavily on HKT (`Functor`, `Profunctor` as parameters). Swift ports ([[Optics/Profunctor-Optics]], [[Optics/Van-Laarhoven]], [[Learning/Kmett-Lenses-Talk]]) specialize encodings or use protocol hierarchies instead of quantifying over constructors. InductiveKeyPath’s free-path encoding is a **nominal recursive type + existential**, not an HKT `Traversable`-style abstraction — by design for Embedded/static endpoints.

## Related pages

[[Content/Generics-Manifesto-Maybe]] · [[Content/Swift-Generics-Manifesto]] · [[Content/Generics-Manifesto-Parameterized-Declarations]] · [[Content/Generics-Manifesto-Unlikely]] · [[TypeTheory/Monad]] · [[Content/Rocca-Why-Monads-2018]] · [[Optics/Profunctor-Optics]] · [[GADT]] · [[People/Doug-Gregor]]
