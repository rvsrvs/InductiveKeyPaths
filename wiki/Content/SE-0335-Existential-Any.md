---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2022
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0335-existential-any.md
---

# SE-0335: Introduce existential `any`

**Proposal:** [SE-0335](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0335-existential-any.md)  
**Author:** Holly Borla  
**Review manager:** Doug Gregor  
**Status:** **Implemented (Swift 5.6)**  
**Upcoming feature flag:** `ExistentialAny` (Swift 5.8+)  
**Impl:** [apple/swift#40282](https://github.com/apple/swift/pull/40282)  
**Decision:** [Accepted with modifications](https://forums.swift.org/t/accepted-with-modifications-se-0335-introduce-existential-any/54504)

[[Content/SE-0244-Opaque-Result-Types]] · [[Content/Swift-Generics-Manifesto]] · Makes **value-level abstraction** (existentials) **syntactically explicit** with the `any` keyword — dual of opaque `some`. Does **not** change existential semantics; it changes spelling, migration, and pedagogy. Vision parent: [[Content/Groff-Improving-UI-of-Generics-2019]] § “Clarifying existential types” (cf. Rust `dyn`). Knowledge landing: [[TypeTheory/Opaque-Types]]. Companion unlock: [[Content/SE-0309-Unlock-Existentials]]. Author: [[People/Holly-Borla]]. WWDC teaching session: [[Content/WWDC22-Embrace-Swift-Generics]] (box / type erasure / prefer `some`).

## Motivation (active harm)

Bare protocol names as types (`let x: P`) hide costs and confuse programmers with generics:

| Cost / limit | Detail |
|---|---|
| Type erasure | Dynamic concrete type; no static associated type for callers |
| `any P` ⊭ `P` | Cannot pass existential into `T: P` without opening / wrappers |
| Performance | Often heap box beyond ~3-word inline buffer; RC, indirection, unoptimizable dynamic dispatch |
| API surface | Many members unavailable (especially after PAT unlock) — [[Content/SE-0309-Unlock-Existentials]] |

Generics are usually the right default; existentials should be an **explicit opt-in**.

## Solution

```swift
// Allowed in Swift 5.6+ (and preferred)
let p: any P = S()
let pq: any P & Q = S()

// Bare protocol as type — still OK in Swift 5 mode for simple protocols;
// future language mode / ExistentialAny requires `any`
let old: P = S()
```

Grammar: `existential-type → 'any' type`.

**Where `any` applies:** protocols, protocol compositions, metatypes thereof.  
**Where it does not:** concrete nominals, structural types, type parameters (`any T` error).

### `Any` / `AnyObject`

`any Any` / `any AnyObject` allowed but **unnecessary** (names already advertise erasure). Compositions still use `any`: `any AnyObject & P`.

### Metatypes (subtle)

| Spelling | Meaning (proposal rationale) | Formal sketch |
|---|---|---|
| `any P.Type` | **Existential metatype** — some concrete `T: P`’s metatype | `∃ T:P . T.Type` |
| `(any P).Type` | **Protocol metatype** — metatype of the existential type itself | `(∃ T:P . T).Type` |
| `(any P).self` | Value of the protocol metatype | |

`Any.Type` / `AnyObject.Type` remain without required `any`.

### Type aliases

```swift
typealias AnotherP = P      // still dual-use until future mode
typealias AnyP = any P      // existential-only; cannot use as `T: AnyP`
```

Future mode: associated-type witnesses that are existentials must write `typealias A = any P`, not bare `P`.

## Transition plan

| Stage | Behavior |
|---|---|
| Swift 5.6 | `any` **allowed** everywhere existentials are |
| Swift 5 mode | Bare protocol type still accepted for many protocols |
| **Immediate** `any` **required** for protocols with `Self` / associated type requirements | Avoids a flood of bare PAT existentials after [[Content/SE-0309-Unlock-Existentials]] |
| Flag `ExistentialAny` | Require `any` early (Swift 5.8+) |
| Future language mode (Swift 6+) | Missing `any` error; possible repurposing of bare `P` as generic sugar |

Migrator-friendly; ABI/API resilience: **none**.

## Alternatives rejected

| Idea | Why not |
|---|---|
| Rename to `any Value` / `any Object` | Huge churn; current names already clear |
| `Any<P>` angle brackets | Looks like a generic type preserving `P` statically; breaks symmetry with `some P` for future `some/any Sequence<Int>` |

Symmetry with `some` is intentional so programmers can often replace `any` with `some`.

## Future directions (not SE-0335 itself)

- `extension any Equatable: Equatable { … }` — extend the existential type
- Bare protocol name as **generic** sugar only (`append(contentsOf: Sequence<Element>)`) once existentials always need `any`

## Relationship to SE-0309 and IKP

| Piece | Role |
|---|---|
| SE-0309 | **Semantics unlock** — PAT protocols may be existential types |
| SE-0335 | **Syntax** — those types must be written `any …` (esp. PAT) |
| SE-0352 | **Interop** — open `any` into generic `T: P` at calls ([[Content/SE-0352-Implicit-Open-Existentials]]) |
| IKP | `any InductiveKeyPathElement<Next, Value>` is the modern, intentional spelling of the boxed recursive child |

SE-0335 makes the **cost of IKP’s `.branch` existential** visible in source. It does not reduce box cost or restore GADT identity — Plan 6 still replaces `any` with a concrete generic `Tail` ([[GADT]]).

## Related pages

[[Content/SE-0244-Opaque-Result-Types]] · [[Content/Swift-Generics-Manifesto]] · [[TypeTheory/Opaque-Types]] · [[TypeTheory/Existential-Types]] · [[Content/Wikipedia-Existential-Types]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[GADT]] · [[KeyPathElement]] · [[InductiveKeyPath]] · [[Optics/Composition]]
