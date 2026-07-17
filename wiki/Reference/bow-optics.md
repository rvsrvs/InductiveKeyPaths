---
type: entity
entity-type: tool
created: 2026-07-15
updated: 2026-07-15
status: inactive
source: ingest
---

# BowOptics (bow-swift/bow)

[bow-swift/bow](https://github.com/bow-swift/bow) · Apache 2.0 · ~660 stars  
`BowOptics` module within the Bow Swift functional programming library.

> "Bow is a cross-platform library for Typed Functional Programming in Swift."

**Status:** Last release 0.8.0 (2020-05-04). No releases since 2020 — effectively archived.  
**Relevance:** The most complete optics hierarchy in Swift prior to Point-Free's
[[Reference/swift-case-paths]]. Establishes the composition table that InductiveKeyPath's
algebra is converging towards.

## Optic Taxonomy

```
Iso          (bijection — lossless, invertible, both directions total)
 ├─ asLens
 ├─ asPrism
 └─ asAffineTraversal ─ asTraversal ─ asFold
Lens         (product projection — total get, total set)
 └─ asAffineTraversal ─ asTraversal ─ asSetter ─ asFold ─ asGetter
Prism        (sum injection — partial get via getOrModify, total reverseGet)
 └─ asAffineTraversal ─ asTraversal ─ asSetter ─ asFold
AffineTraversal  (partial, exactly 0 or 1 target)
 └─ asTraversal ─ asSetter ─ asFold
Traversal    (0..n targets — most general read/write optic)
 └─ asSetter ─ asFold
Getter       (read-only lens — no write)
Fold         (read-only traversal — no write)
Setter       (write-only — no read)
BoundSetter  (Setter with bound source value)
```

Source files: `Iso.swift`, `Lens.swift`, `Prism.swift`, `AffineTraversal.swift`, `Traversal.swift`,
`Fold.swift`, `Getter.swift`, `Setter.swift`, `BoundSetter.swift`.

## Polymorphic P* Types

Every optic has both a monomorphic and polymorphic form:

| Monomorphic | Polymorphic | Extra params |
|---|---|---|
| `Lens<S, A>` | `PLens<S, T, A, B>` | `T` = modified source, `B` = modified focus |
| `Prism<S, A>` | `PPrism<S, T, A, B>` | same |
| `Iso<S, A>` | `PIso<S, T, A, B>` | same |
| `Traversal<S, A>` | `PTraversal<S, T, A, B>` | same |

The 4-type-parameter form allows **type-changing modification** — setting a `Lens<Person, String>` can
return a different type if needed (e.g. `Lens<Box<A>, A>` → modify to `Box<B>`). InductiveKeyPath
currently uses 2-type-param (monomorphic) only; polymorphic write-back is targeted for Plan 4.

## Core Operation Differences vs. InductiveKeyPath

| Optic | Bow operation | InductiveKeyPath equivalent |
|---|---|---|
| Lens get | `get: (S) -> A` | `keyPath: KeyPath<Root, Value>` |
| Prism extract | `getOrModify: (S) -> Either<T, A>` | `keyPath: CaseKeyPath<Root, Value>` (→ `Optional<A>`) |
| Prism embed | `reverseGet: (B) -> T` | embedding via `CaseKeyPath` |
| Iso | `get + reverseGet` (both total) | no `Iso` type yet (Plan 4+) |

Bow's `PPrism.getOrModify` returns `Either<T, A>` rather than `Optional<A>`. The `Either` carries
the source unchanged in the `.left` case — needed for the polymorphic type to compile correctly.
In the monomorphic `Prism<S,A>`, this simplifies to `Option<A>`.

## Composition Table (via `+` operator)

| Left | Right | Result |
|---|---|---|
| Iso | Iso | Iso |
| Iso | Lens | Lens |
| Iso | Prism | Prism |
| Lens | Lens | Lens |
| Lens | Prism | AffineTraversal |
| Prism | Lens | AffineTraversal |
| Prism | Prism | Prism |
| Lens/Prism/Affine | AffineTraversal | AffineTraversal |
| Any | Traversal | Traversal |
| Any | Setter | Setter |
| Any | Fold | Fold |

This composition table is the target algebra for InductiveKeyPath. See [[OpticsAlgebra]].

## State / Reader Integration

`Lens<S,A>` bridges to stateful computation:

```swift
lens.extract()            // State<S, A>  — get as state action
lens.update(f)            // State<S, A>  — modify, return old value
lens.assign(a)            // State<S, A>  — set, return old value
lens.ask()                // Reader<S, A>
```

## HKT Emulation

Bow implements `modifyF<F: Functor>` using `Kind<F, T>` — the library's HKT encoding technique
(Yallop / Leo White approach mentioned in [[Content/Rocca-Why-Monads-2018]]). This allows optic
methods to be generic over functors/applicatives/monads at the cost of `Kind<>` wrapping boilerplate.

See [[Lens]], [[Prism]], [[Optics/Iso]], [[AffineTraversal]], [[OpticsAlgebra]], [[TypeTheory/Monad]].
