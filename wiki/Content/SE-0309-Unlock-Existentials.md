---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2021
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0309-unlock-existential-types-for-all-protocols.md
---

# SE-0309: Unlock existentials for all protocols

**Proposal:** [SE-0309](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0309-unlock-existential-types-for-all-protocols.md)  
**Authors:** Anthony Latsis, Filip Sakel, Suyash Srijan  
**Review manager:** Joe Groff  
**Status:** **Implemented (Swift 5.7)**  
**Impl PRs:** [apple/swift#33767](https://github.com/apple/swift/pull/33767), [#39492](https://github.com/apple/swift/pull/39492), [#41198](https://github.com/apple/swift/pull/41198)  
**Decision:** [Accepted rationale](https://forums.swift.org/t/accepted-se-0309-unlock-existentials-for-all-protocols/47902)

Preamble in the “improve generics UI / generalized existentials” series. Removes the type-level ban on using protocols with `Self` or associated type requirements as **existential types**, and moves the restriction to **per-member access**. Capability first sketched in [[Content/Swift-Generics-Manifesto]] § Generalized existentials. Knowledge landing: [[TypeTheory/Opaque-Types]] (existentials half), [[GADT]].

## Problem (pre–Swift 5.7)

Compiler error when a protocol was used as a type:

> Protocol can only be used as a generic constraint because it has `Self` or associated type requirements

Two historically conflated rules:

1. **Associated type requirements** — incomplete witness-table / metadata recovery (implementation relic).
2. **`Self` in non-covariant position** on a *requirement* — real type-safety concern for *that* member (e.g. `func bar(_: Self)`), wrongly applied to the *whole* protocol.

Extension members already failed **on access** only; requirements sealed the entire protocol. That discouraged refining useful protocols (fear of losing existential qualification) and blocked incremental progress toward [generalized existentials](https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md#generalized-existentials).

## Solution

| Before | After (SE-0309) |
|---|---|
| PAT / non-covariant-`Self` protocol → **cannot be a type** | **Any protocol** may be an existential type |
| Restriction is type-level | Restriction is **member-level**, uniform for requirements *and* extensions |
| Associated types always poison the type | Known implementations + **covariant erasure** restore many members |

A protocol / extension member may be used on an existential **unless**, as viewed from the base existential type, its type contains `Self` or `Self`-rooted associated types in **non-covariant** position.

### Covariant positions (erasure allowed)

Per proposal, the following are treated as covariant carriers of `Self` / associated types:

- Function **result** types
- Tuple **element** types
- `Optional.Wrapped`, `Array.Element`, `Dictionary.Value`

Examples:

```swift
// covariant Self result → OK; result type-erased to the existential
protocol Copyable { func copy() -> Self }
func test(_ c: Copyable) { let x = c.copy() }  // x: Copyable

// covariant associated type result → OK; erased to upper bound
func test(_ c: RandomAccessCollection) {
  let x = c.dropLast()  // x: RandomAccessCollection (was SubSequence)
}
```

### Still unavailable on existentials

```swift
let lhs: Equatable = "Paul"
let rhs: Equatable = "Alex"
lhs == rhs  // ❌ Self in contravariant/invariant parameter position

// Sequence.enumerated() → EnumeratedSequence<Self> (invariant Self)
// RangeReplaceableCollection.append — Element in contravariant position
```

Diagnostics suggest switching the parameter to a **generic** constraint (`fix-it` when applicable).

### Known associated-type implementations

If the existential’s generic signature **binds** an associated type (same-type constraint or superclass-provided `typealias`), members using that type become available:

```swift
protocol IntCollection: RangeReplaceableCollection where Self.Element == Int {}
var array: any IntCollection = [3, 1, 4, 1, 5]
array.append(9)  // OK — Element known as Int
```

## Non-goals / still true after SE-0309

- Existential **does not conform** to its protocol (`any P` ⊭ `P`) — the classic paradox remains.
- **Box / type erasure** performance model unchanged.
- Full “generalized existentials” (opening, richer syntax) — future work; SE-0309 is the unlock step.
- Syntax renovation to explicit `any P` — **[[Content/SE-0335-Existential-Any]]** (Swift 5.6; required for PAT existentials immediately; full require via `ExistentialAny` / future mode).
- Constraining associated types on the existential — **[[Content/SE-0353-Constrained-Existentials]]** (`any Collection<String>`, etc.).

## Resilience

- ABI-additive, source-compatible.
- Adding **defaulted** requirements becomes always source-compatible (no longer breaks “protocol as type” clients).

## Alternatives rejected (summary)

1. **Opt-in availability modifiers** on protocols/members — too easy to fight generics; availability is relative to *which* existential is used.
2. **New syntax first only for newly unlocked types** — dual syntax worse than eventual uniform `any` (with deprecation of bare protocol as type).

## Relationship to InductiveKeyPath

`InductiveKeyPathElement` declares **associated types** (`Root`, `Value`) and is used as:

```swift
any InductiveKeyPathElement<Next, Value>
```

| SE-0309 claim | IKP consequence |
|---|---|
| PAT protocols can be existential types | Legal to store path tails in `.branch` without a hand-rolled `AnyPath` class |
| Known associated types unlock members | Constraining `Root`/`Value` (primary associated type args) keeps endpoint API usable |
| Non-covariant `Self` still blocked | Operations needing same concrete child type still need generics / Plan 6 |
| Type-erasing wrappers less mandatory | IKP *is* the open recursive encoding rather than a closed `AnySequence`-style facade |
| Box cost unchanged | Embedded Swift still needs [[GADT]] Plan 6 (`IKPBranch` concrete generics) |

Companion language-guide reading: [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]]. Deep rules: [[TypeTheory/Opaque-Types]].

---

## WWDC22 teaching

[[Content/WWDC22-Design-Protocol-Interfaces]] explains **why** unlocked PAT methods still differ: producing ATs erase to upper bounds on `any P`; consuming ATs require unboxing. Companion to the “what is allowed as a type” story on this page.

## Related pages

[[TypeTheory/Opaque-Types]] · [[Content/Swift-Generics-Manifesto]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0353-Constrained-Existentials]] · [[Content/SE-0244-Opaque-Result-Types]] · [[Content/WWDC22-Design-Protocol-Interfaces]] · [[Content/WWDC22-Embrace-Swift-Generics]] · [[People/Doug-Gregor]] · [[GADT]] · [[KeyPathElement]] · [[InductiveKeyPath]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[Optics/Composition]]
