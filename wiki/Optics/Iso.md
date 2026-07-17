---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-15
confidence: high
source: ingest
---

# Iso (Isomorphism)

An isomorphism between two types `S` and `A`: a **lossless, bidirectional, total** optic. Both
directions succeed — neither `get` nor `reverseGet` can fail.

Source: [[Reference/bow-optics]] (`PIso<S,T,A,B>` / `Iso<S,A>` in Bow).

## Definition

```swift
struct Iso<S, A> {
    let get: (S) -> A          // forward direction  (total)
    let reverseGet: (A) -> S   // backward direction (total)
}
```

Laws:
- `reverseGet(get(s)) == s` — round-trip S→A→S
- `get(reverseGet(a)) == a` — round-trip A→S→A

An `Iso` is thus a proof that `S` and `A` are **isomorphic types** — they carry the same
information, just packaged differently.

## Position in the Optic Hierarchy

`Iso` sits at the top of the hierarchy — it is the most specific optic and can be degraded to all
others:

```
Iso → asLens            (forget reverseGet)
Iso → asPrism           (forget that get is total — treat reverseGet as embed)
Iso → asAffineTraversal
Iso → asTraversal
Iso → asGetter / asFold / asSetter
```

See [[Reference/bow-optics]] for the full composition table.

## Composition

Iso ∘ Iso = Iso (strongest result — both directions preserved).  
Iso ∘ Lens = Lens; Iso ∘ Prism = Prism; etc.

## Examples

```swift
// String ↔ [Character]
let stringChars = Iso<String, [Character]>(
    get: { Array($0) },
    reverseGet: { String($0) }
)

// Newtype wrapper unwrap
struct Metres { let value: Double }
let metresDouble = Iso<Metres, Double>(
    get: { $0.value },
    reverseGet: Metres.init
)
```

## Relationship to InductiveKeyPath

InductiveKeyPath does not yet have an `Iso` type. `KeyPath<A, A>` (`\.self`) is the identity morphism
in Swft but is not a full Iso — it lacks the `reverseGet` direction. Potential future uses:

- **Newtype wrapping/unwrapping** — bridge `Metres` ↔ `Double` in a path chain
- **Codec symmetry** — encode/decode as a single composable value
- **Plan 4 / WritableLens foundation** — a read-write `KeyPath<S, A>` (WritableKeyPath) is
  *almost* an Iso when combined with its set function, but without bijectivity proof

See [[Lens]], [[Prism]], [[AffineTraversal]], [[OpticsAlgebra]], [[Reference/bow-optics]].
