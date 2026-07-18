---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2022
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0346-light-weight-same-type-syntax.md
---

# SE-0346: Lightweight same-type requirements for primary associated types

**Proposal:** [SE-0346](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0346-light-weight-same-type-syntax.md)  
**Authors:** Pavel Yaskevich, Holly Borla, Slava Pestov  
**Review manager:** John McCall  
**Status:** **Implemented (Swift 5.7)**  
**Acceptance:** [forums](https://forums.swift.org/t/accepted-se-0346-lightweight-same-type-requirements-for-primary-associated-types/56747)

Part of [[Content/Groff-Improving-UI-of-Generics-2019]] (Joe Groff’s 2019 vision — § “Expressing constraints directly on arguments and returns”). Builds on a Sequence/Collection hierarchy already made honest by [[Content/SE-0157-Recursive-Protocol-Constraints]] (Swift 4.1). Introduces **primary associated types** so protocols can be constrained with angle-bracket syntax like concrete generics:

```swift
protocol Sequence<Element> { associatedtype Element; … }

func f() -> some Sequence<String> { … }
func g<S: Collection<String>>(_ s: S) { … }
```

**Does not** by itself enable `any Sequence<String>` — that is [[Content/SE-0353-Constrained-Existentials]]. SE-0346 is the **declaration + generic/`some` use** half; SE-0353 reuses the same surface for `any`.

Knowledge: [[TypeTheory/Opaque-Types]]. IKP: `protocol InductiveKeyPathElement<Root, Value>`.

## Motivation

1. **Opaque results** could not express `Element == [Token]` — no `where` on `-> some Sequence`.  
2. **`where S.Element == String`** works but is heavy compared to writing `Array<String>` at the concrete level.

Wanted: same *shape* as `Array<String>` for protocol constraints → `Sequence<String>`.

## Solution

### Declaration

Optional primary-associated-type list after the protocol name; each entry **names an existing** `associatedtype` (own body or inherited):

```swift
protocol Sequence<Element> {
  associatedtype Element
  associatedtype Iterator: IteratorProtocol where Element == Iterator.Element
  ...
}

protocol DictionaryProtocol<Key, Value> {
  associatedtype Key: Hashable
  associatedtype Value
}
```

Intent: ATs **usually supplied by the caller**, often witnessed by a generic parameter of the conforming type (`Array<Element>` ↔ `Sequence<Element>`).

### Use sites (desugar to same-type requirements)

| Position | Example | Equivalent |
|---|---|---|
| Extension | `extension Collection<String>` | `extension Collection where Element == String` |
| Protocol inheritance | `protocol Lines: Collection<String>` | `… : Collection where Element == String` |
| Generic param inheritance | `S: Collection<String>` | `S: Collection where S.Element == String` |
| Associated type inheritance | `associatedtype Lines: Collection<String>` | + `where Lines.Element == String` |
| `where` RHS | `S.Element: Sequence<String>` | same-type on that Element’s primary ATs |
| Opaque result | `-> some Sequence<[Token]>` | **new power** (no prior where-form) |
| Opaque parameter (SE-0341) | `some Sequence<String>` | same |

Omitting angle brackets leaves the protocol unconstrained. Wrong arity is an error. **Adding** a PAT list is source-compatible; **removing / reordering / changing** it is source-breaking (but ABI-safe — PAT list is not in the ABI).

### Opaque results (key new expressiveness)

```swift
func readSyntaxHighlightedLines(_ file: String) -> some Sequence<[Token]> { … }
```

Before SE-0346 there was no way to pin `Element` on a bare `some Sequence` return.

## Not in this proposal

| Deferred | Where it landed / lives |
|---|---|
| `any Collection<String>` | [[Content/SE-0353-Constrained-Existentials]] |
| `Collection<.Element == String>` named-AT syntax | Future (not precluded) |
| “Generic protocols” / multi-param typeclasses | Explicitly *not* this; different feature |
| Stdlib adopting `Sequence<Element>` etc. | Separate adoption work |

## Alternatives rejected (summary)

| Idea | Why not |
|---|---|
| Declare ATs only inside `<>` | Looks like generic params; defaults misread as defaulted type args |
| Always write `.Element ==` in brackets | Verbose; weaker analogy to `Array<Int>`; fights SE-0081 where-at-end |
| `primary associatedtype` modifier | Ordering significance; worse progressive disclosure |
| Ship named opaque results first | Less “feels like generics” payoff for common cases |

## ABI / resilience

- **No runtime support** required — back-deployable to old OS Swift runtimes.  
- PAT list not part of ABI → add/remove/change is binary-compatible (but remove/change is source-breaking).

Contrast: SE-0353 parameterized *existentials* need runtime/ABI support for the box.

## Relationship to InductiveKeyPath

```swift
public protocol InductiveKeyPathElement<Root, Value>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    var keyPath: KeyPath<Root, Value> { get }
}
```

| SE-0346 idea | IKP |
|---|---|
| Primary ATs `Root`, `Value` | Endpoints of every path — the ATs “usually provided by the caller” |
| Angle-bracket constraints | `some InductiveKeyPathElement<A, B>`, `T: InductiveKeyPathElement<A, B>` |
| Existential form | `any InductiveKeyPathElement<Next, Value>` via SE-0353 |
| Concrete analogy | Like `KeyPath<Root, Value>` / path structs parameterized by endpoints |

Stack:

1. **SE-0346** — declare PATs; constrain in generics / `some`  
2. [[Content/SE-0353-Constrained-Existentials]] — same syntax on `any`  
3. [[Content/SE-0309-Unlock-Existentials]] / [[Content/SE-0335-Existential-Any]] / [[Content/SE-0352-Implicit-Open-Existentials]] — rest of existential story  

---

## WWDC22 teaching (primary ATs in the wild)

[[Content/WWDC22-Design-Protocol-Interfaces]] uses `some Collection<any Animal>` / `any Collection<any Animal>` and states PAT design rule: primaries should be types **usually provided by the caller** (e.g. Element), not implementation details (Iterator).

## Related pages

[[Content/Groff-Improving-UI-of-Generics-2019]] · [[People/Joe-Groff]] · [[Content/WWDC22-Design-Protocol-Interfaces]] · [[People/Slava-Pestov]] · [[Content/SE-0157-Recursive-Protocol-Constraints]] · [[Content/SE-0353-Constrained-Existentials]] · [[TypeTheory/Opaque-Types]] · [[KeyPathElement]] · [[GADT]] · [[InductiveKeyPath]] · [[Content/SE-0335-Existential-Any]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]]
