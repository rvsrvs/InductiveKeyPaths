---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2016-02
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Swift Generics Manifesto (Doug Gregor)

**Document:** [GenericsManifesto.md](https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md) (apple/swift `docs/`)  
**Author:** [[People/Doug-Gregor]]  
**Origin:** [swift-evolution list post](https://lists.swift.org/pipermail/swift-evolution/Week-of-Mon-20160229/011666.html) (Feb 2016) on “Complete generics”  
**Role:** Long-horizon **vision catalogue** — not a single SE; many items later shipped or were rejected  

Downstream UI vision: [[Content/Groff-Improving-UI-of-Generics-2019]]. Opaque results: [[Content/SE-0244-Opaque-Result-Types]]. Existential chronology: [[TypeTheory/Swift-Existential-Evolution]]. Deep dual: [[TypeTheory/Opaque-Types]].

## What it is

1. A **vision** for completing Swift generics (and intertwined existentials)  
2. Shared **terminology** (conditional conformances, generalized existentials, …)  
3. Rough **priority**: needed for stdlib ABI vs minor vs maybe vs unlikely  

Items marked `(*)` in the original often note later SE acceptance. This page is the **hub**; side-chapters expand every non-trivial section.

## Side chapters (full manifesto body)

| Chapter | Scope | Page |
|---|---|---|
| Removing unnecessary restrictions | Recursive ATs; nested generics; concrete `==` in extensions | [[Content/Generics-Manifesto-Removing-Restrictions]] |
| Parameterizing other declarations | Generic typealias / AT / subscript / `let`; parameterized extensions | [[Content/Generics-Manifesto-Parameterized-Declarations]] |
| Minor extensions | SE-0142-style `where` on ATs; protocol typealias; defaults; class/supertype bounds | [[Content/Generics-Manifesto-Minor-Extensions]] |
| Major extensions | Conditional conformances; variadic generics; structural extensions | [[Content/Generics-Manifesto-Major-Extensions]] |
| Syntactic improvements | Default bodies; `where` placement; `protocol<>` → composition / Any | [[Content/Generics-Manifesto-Syntactic-Improvements]] |
| Maybe | HKT; value params; named generic args; dyn-dispatch extensions; `f<T>` | [[Content/Generics-Manifesto-Maybe]] · [[TypeTheory/Higher-Kinded-Types]] |
| Unlikely | Generic protocols; private conformances; retroactive refinement | [[Content/Generics-Manifesto-Unlikely]] |
| Potential removals | Associated-type inference (SE-0108 rejected) | [[Content/Generics-Manifesto-Associated-Type-Inference]] |
| Existentials | Generalized existentials + opening (below + SE stack) | this page § Existentials |

## Existentials section (load-bearing)

### Generalized existentials

Restrictions on PAT / `Self` protocols as types framed as **implementation limits**. Wishlist:

1. Existential of PAT protocols (`IteratorProtocol` as a type; results upper-bound erased).  
2. Constrain existential ATs: “`Sequence` of `String`” via strawman `Any<Sequence where .Element == String>`.

| Manifesto idea | Shipped as |
|---|---|
| PAT protocols as existentials | [[Content/SE-0309-Unlock-Existentials]] (5.7) |
| Explicit existential spelling | [[Content/SE-0335-Existential-Any]] (`any`) |
| Constrain existential ATs | [[Content/SE-0346-Primary-Associated-Types]] + [[Content/SE-0353-Constrained-Existentials]] |

Strawman `Any<… where …>` lost to angle-bracket PATs + `any` after Groff 2019.

### Opening existentials

`Equatable` on two independent existentials is unsafe (unknown same dynamic type). Strawman: `openas T`. **Shipped:** [[Content/SE-0352-Implicit-Open-Existentials]] (implicit unbox into generic/`some`).

### Syntax: `protocol<…>` → composition

[[Content/Generics-Manifesto-Syntactic-Improvements]] · SE-0095 `P1 & P2`.

## Shipped-elsewhere quick index

| Manifesto item | Landing |
|---|---|
| Recursive protocol constraints | [[Content/SE-0157-Recursive-Protocol-Constraints]] |
| Conditional conformances | SE-0143 (see major extensions chapter) |
| Generic typealiases / subscripts | SE-0048 / SE-0148 (parameterized declarations chapter) |
| AT constraints in protocols | SE-0142 (minor extensions) |
| Against generic `Sequence` protocol | [[Content/Generics-Manifesto-Unlikely]] → use constrained existentials |

## Map to InductiveKeyPath

| Manifesto | IKP |
|---|---|
| Generalized existentials + constrained ATs | `any InductiveKeyPathElement<Next, Value>` |
| Opening | Algorithms on boxed tails (SE-0352) |
| No HKT | Optics stay nominal/specialized, not `Functor`-parameterized — [[TypeTheory/Higher-Kinded-Types]] |
| No generic protocols for Sequence | One conformance + PATs, not multi-`Sequence<Element>` conformances |
| Not a GADT | Language path is existential; library path is Plan 6 — [[GADT]] |

## Related pages

[[People/Doug-Gregor]] · [[TypeTheory/Swift-Existential-Evolution]] · [[Content/Generics-Manifesto-Removing-Restrictions]] · [[Content/Generics-Manifesto-Parameterized-Declarations]] · [[Content/Generics-Manifesto-Minor-Extensions]] · [[Content/Generics-Manifesto-Major-Extensions]] · [[Content/Generics-Manifesto-Syntactic-Improvements]] · [[Content/Generics-Manifesto-Maybe]] · [[Content/Generics-Manifesto-Unlikely]] · [[Content/Generics-Manifesto-Associated-Type-Inference]] · [[TypeTheory/Higher-Kinded-Types]] · [[Content/Groff-Improving-UI-of-Generics-2019]] · [[Content/SE-0244-Opaque-Result-Types]] · [[Content/SE-0157-Recursive-Protocol-Constraints]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0353-Constrained-Existentials]] · [[TypeTheory/Opaque-Types]] · [[TypeTheory/Existential-Types]] · [[TypeTheory/Monad]] · [[GADT]] · [[InductiveKeyPath]]
