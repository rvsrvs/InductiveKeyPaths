---
type: entity
entity-type: person
created: 2026-07-15
updated: 2026-07-17
status: active
source: ingest
---

# Edward Kmett

Haskell library author; primary creator of the [`lens`](https://hackage.haskell.org/package/lens) package and the dominant figure in Haskell optics research. Key populariser of the Van Laarhoven encoding and profunctor optics.

See also: [[Optics/Van-Laarhoven]], [[Optics/Profunctor-Optics]], [[Learning/Kmett-Lenses-Talk]], [[People/Jeremy-Gibbons]].

## Key Contributions

| Contribution | Description |
|---|---|
| `lens` library | Unified optics hierarchy for Haskell; first major release ~2012 |
| Van Laarhoven encoding | Popularised `forall f. Functor f => (a -> f b) -> s -> f t` as the practical representation |
| Profunctor optics | Co-developed profunctor encodings with Russell O'Connor et al.; canonical *modular accessors* write-up is [[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] (credited in acknowledgements) |
| `semigroupoids` | Generalised categorical structures used throughout the lens hierarchy |
| `comonad` | Haskell library; complements the `lens` co-optic work |
| `adjunctions` | Formal adjunction machinery that underlies Lens ↔ Getter/Setter duality |

## The NYC Talk (2012)

"Lenses, Folds, and Traversals" presented at the New York Haskell User Group. First comprehensive
public explanation of how a single type family — parameterised by the functor constraint — covers
every optic: `Iso`, `Lens`, `Prism`, `AffineTraversal`, `Traversal`, `Fold`, `Getter`, `Setter`,
`Review`. See [[Learning/Kmett-Lenses-Talk]] for the full breakdown.

## Optics Hierarchy (Summary)

From most to least constrained:

```
Iso  ⊂  Lens  ⊂  AffineTraversal  ⊂  Traversal  ⊂  Fold  ⊂  Getter
Iso  ⊂  Prism ⊂  AffineTraversal  ⊂  Traversal  ⊂  Fold
                                                  ⊂  Setter
```

Each level corresponds to weakening the functor constraint on `f` in the Van Laarhoven signature.

## Relevance to InductiveKeyPath

Swift `KeyPath<Root, Value>` is structurally analogous to Kmett's monomorphic `Getter s a` (read-only, total,
single focus). The InductiveKeyPath project extends this toward the full hierarchy:

| Kmett type | InductiveKeyPath equivalent |
|---|---|
| `Getter s a` | `InductiveKeyPath` / `LensTypes` (read-only) |
| `Lens s t a b` (mono) | `WritableLensTypes` (Plan 3) |
| `Prism s t a b` | `InductiveCasePath` / `@Prism` macro (Plan 2) |
| `Traversal` | future plan |

## Related Pages

[[Optics/Van-Laarhoven]] · [[Optics/Traversal]] · [[Learning/Kmett-Lenses-Talk]] · [[Lens]] · [[Prism]]
