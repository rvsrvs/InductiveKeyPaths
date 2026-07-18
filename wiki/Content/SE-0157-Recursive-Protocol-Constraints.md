---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2017
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0157-recursive-protocol-constraints.md
---

# SE-0157: Support recursive constraints on associated types

**Proposal:** [SE-0157](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0157-recursive-protocol-constraints.md)  
**Authors:** Douglas Gregor, Erica Sadun, Austin Zheng  
**Review manager:** John McCall  
**Status:** **Implemented (Swift 4.1)**  
**Bug:** [SR-1445](https://bugs.swift.org/browse/SR-1445)  
**Decision:** [Rationale](https://forums.swift.org/t/se-0157-support-recursive-constraints-on-associated-types/5494)  
**Related manifesto:** [Completing Generics — recursive protocol constraints](https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md#recursive-protocol-constraints-)  
**Impl notes:** [DougGregor gist](https://gist.github.com/DougGregor/e7c4e7bb4465d6f5fa2b59be72dbdba6)

Allows associated-type constraints to **reference the enclosing protocol** (and other mutually recursive protocols), so the type system can express facts that previously lived only in documentation.

Knowledge: [[TypeTheory/Opaque-Types]]. Foundation for modern `Sequence` / `Collection` hierarchies used throughout optics and paths.

## Motivation

You could constrain an associated type to *another* protocol:

```swift
protocol Foo {
    associatedtype SomeType: Bar  // OK pre-SE-0157
}
```

But not **recursively** to the enclosing protocol (or a refinement of it):

```swift
// Pre-SE-0157: will not compile
protocol Sequence {
    associatedtype SubSequence: Sequence
        where Iterator.Element == SubSequence.Iterator.Element,
              SubSequence.SubSequence == SubSequence

    func dropFirst(_ n: Int) -> Self.SubSequence
}
```

Without the language feature, authors documented “SubSequence is itself a Sequence…” and repeated constraints at every use site. Concrete types could still implement the intended shape; the compiler simply could not **require** it.

## Solution (user-facing)

Lift the restriction: associated-type constraints may name any protocol, including ones that depend on the enclosing protocol. No new surface syntax beyond accepting previously illegal definitions.

Second half of the proposal: **standard library adoption** — fold recursive constraints + `where` clauses (with SE-0142) into Sequence/Collection family, remove underscored helper protocols (`_Indexable`, `_BidirectionalIndexable`, …).

## Stdlib shape (illustrative)

| Protocol / type | Notable recursive (or refined) constraint |
|---|---|
| `Sequence` | `SubSequence: Sequence where Element matches, SubSequence.SubSequence == SubSequence` |
| `Collection` | `SubSequence: Collection where SubSequence.Index == Index`; `Indices: Collection` with index element constraints |
| `BidirectionalCollection` / `RandomAccessCollection` / `MutableCollection` / `RangeReplaceableCollection` | `SubSequence` refined to the same protocol tier |
| Lazy filter/map collections | Default `SubSequence = Self<Base.SubSequence>` |
| Slices | Default `Indices = Base.Indices` |

Effect for clients: **fewer explicit generic constraints** on correct code; **more rejections** of previously “working but wrong” conformances (e.g. a `RangeReplaceableCollection` whose subsequence was not range-replaceable — Foundation’s `Data` once violated this).

## Source / ABI

| Aspect | Impact |
|---|---|
| Source (correct code) | Additive — fewer where clauses needed |
| Source (wrong conformances) | May stop compiling — treated as fixing invalid models, not “source break” in spirit |
| ABI | **Changes** (stdlib surface / layout of constraints) — part of crystallizing stdlib design |
| Resilience | Feature unlikely to be removed |

## Alternatives considered

None listed in the proposal (`n/a`).

## Relationship to later generics UI work

SE-0157 is **semantic power** (what constraints may say). Later UI work builds *on* richer protocols:

| Later piece | Depends on recursive constraints how? |
|---|---|
| [[Content/SE-0346-Primary-Associated-Types]] | PATs like `Element` live on protocols whose nested ATs already recurse (`SubSequence`) |
| [[Content/SE-0353-Constrained-Existentials]] | `any Collection<String>` sits on a Collection hierarchy that is recursively well-formed |
| [[Content/Swift-Generics-Manifesto]] | Recursive protocol constraints listed early (marked accepted SE-0157)
| [[Content/Groff-Improving-UI-of-Generics-2019]] | Assumes Sequence/Collection model; recursive constraints make that model honest |

## Relationship to InductiveKeyPath

| SE-0157 idea | IKP |
|---|---|
| Associated type constrained to enclosing protocol | Value-level **inductive** enum is a different recursion axis (structure of paths, not AT bounds) |
| `SubSequence.SubSequence == SubSequence` | Same “nested thing is same kind” spirit as branch-of-branch remaining a path |
| Compiler-enforced nested protocols | Future traversal/collection optics can rely on `Collection`/`Sequence` without restating recursive facts |
| Wrong conformances rejected | Encourages lawful nested path types rather than doc-only contracts |

IKP’s `InductiveKeyPathElement<Root, Value>` does not currently use a recursive associated-type constraint of the `SubSequence: Sequence` form; the recursion is in the **enum** `.branch` → child element. SE-0157 still underpins any stdlib-shaped generic algorithms over nested collections of foci.

## Later stdlib numeric hierarchy

The proposal’s detailed design still names an `Arithmetic` associated-type shape for magnitudes. The public Swift 5 numeric ladder landed as **`AdditiveArithmetic` ⊃ refined by `Numeric`** in [[Content/SE-0233-AdditiveArithmetic]] — related stdlib modernisation, separate from recursive *protocol* constraints.

## Related pages

[[TypeTheory/Opaque-Types]] · [[Content/Swift-Generics-Manifesto]] · [[Content/SE-0233-AdditiveArithmetic]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0353-Constrained-Existentials]] · [[Content/Groff-Improving-UI-of-Generics-2019]] · [[Optics/Traversal]] · [[Optics/Composition]] · [[InductiveKeyPath]] · [[GADT]]
