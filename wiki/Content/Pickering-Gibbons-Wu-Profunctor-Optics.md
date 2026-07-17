---
type: knowledge
domain: content
created: 2026-07-17
updated: 2026-07-17
confidence: high
source: ingest
article-date: 2017
url: https://www.cs.ox.ac.uk/people/jeremy.gibbons/publications/poptics.pdf
---

# Profunctor Optics: Modular Data Accessors (Pickering, Gibbons, Wu)

**Authors:** [[People/Matthew-Pickering]], [[People/Jeremy-Gibbons]], [[People/Nicolas-Wu]]  
**Affiliations:** University of Bristol (Pickering, Wu); University of Oxford (Gibbons)  
**Venue:** *The Art, Science, and Engineering of Programming* (51 pages, CC BY 4.0)  
**Source PDF:** [cs.ox.ac.uk …/poptics.pdf](https://www.cs.ox.ac.uk/people/jeremy.gibbons/publications/poptics.pdf)  
**Accompanying code:** Zenodo [10.5281/zenodo.400437](https://doi.org/10.5281/zenodo.400437) (Apr 2017)  
**Origin:** condensed from Pickering’s Oxford undergraduate thesis (May 2016)

Canonical **profunctor encoding** paper for optics: proves that concrete adapters/lenses/prisms/traversals are *precisely equivalent* to higher-rank functions over constrained profunctors, and that composition becomes ordinary function composition.

## Thesis (one paragraph)

Concrete data accessors (getter+setter pairs, match+build pairs, etc.) are easy for simple types but do **not** compose modularly across optic *kinds*. The paper reframes every optic as a **first-class mapping between transformers**:

```haskell
type Optic p a b s t = p a b → p s t
```

Informally: if `S` has a component of type `A` (and `T` the structure with that component replaced by `B`), an `Optic P A B S T` lifts a component transformer `P A B` to a whole-structure transformer `P S T`. Vary the constraints on the profunctor `P` to recover Adapter / Lens / Prism / Traversal. See [[Optics/Profunctor-Optics]].

## Section map

| § | Topic | Wiki landing |
|---|---|---|
| 1 | Intro: polymorphic `Lens a b s t` / `Prism a b s t`; view–update problem | [[Optics/Polymorphic-Optics]], [[Lens]], [[Prism]] |
| 2.1 | **Adapters** (`from`/`to`) — common specialisation of lens & prism | [[Optics/Iso]] |
| 2.2–2.3 | **Traversals** concretely; `FunList`; contents + fill-hole | [[Optics/Traversal]] |
| 3 | Profunctors; Cartesian / Cocartesian / Monoidal | [[Optics/Profunctor-Optics]] |
| 4 | Profunctor optics + C↔P translations; equivalence proofs (App. C) | [[Optics/Profunctor-Optics]] |
| 5 | Composition as `(.)`; lattice of constraints; examples | [[Optics/Composition]] |
| 6 | Discussion: lattice figure; naming vs Kmett libraries; Scala note | [[Optics/Profunctor-Optics]], [[Optics/Van-Laarhoven]] |
| App. A–C | Haskell idealisations; Scala sketch; formal equivalence proofs | (source only) |

## Concrete signatures (paper order `a b s t`)

```haskell
data Adapter a b s t = Adapter { from :: s → a, to :: b → t }
data Lens    a b s t = Lens    { view :: s → a, update :: b × s → t }
data Prism   a b s t = Prism   { match :: s → t + a, build :: b → t }
-- Traversal: S ≃ FunList A B T (existential length / hole-filling)
```

Paper uses **`a b s t`** so the first two parameters can be partially applied as the profunctor instance (`Profunctor (Lens a b)`). Conventional `lens` / mezzolens order is often `s t a b`.

## Profunctor hierarchy (constraints on `p`)

| Optic | Constraint | Kmett-ish synonym |
|---|---|---|
| Adapter | `Profunctor p` | often called **Iso** (even when not bijective) |
| Lens | `Cartesian p` | **Strong** |
| Prism | `Cocartesian p` | **Choice** |
| Traversal | `Cartesian` + `Cocartesian` + `Monoidal` | (full effect sequencing) |
| *Lattice LUB of Lens∪Prism* | `Cartesian` + `Cocartesian` only | “fifth point” ≈ [[AffineTraversal]] power |

Heterogeneous composition **conjoins** constraints (upper bound in the lattice). Lens∘Prism needs Cartesian+Cocartesian but *not* full Monoidal — paper flags this fifth lattice point as possibly useful / future work (today’s wiki maps it near AffineTraversal).

## Equivalence pattern (all four optics)

1. Concrete optic types form the right kind of profunctor (`instance Cartesian (Lens a b)`, …).
2. **C→P:** wrap with `dimap` + `first` / `right` / `traverse` as appropriate.
3. **P→C:** apply the higher-rank optic at `p =` the concrete optic type, on a trivial identity optic (`Lens id fst`, `Adapter id id`, …).
4. Prove inverses (Appendix C). **Laws of well-behavedness are not required** for representational equivalence — ill-behaved optics are representable too.

## Notable claims / caveats

- Adapter `from`/`to` need **not** be inverses (so “Iso” is a conventional misnomer).
- Presentation does **not** depend on classical lens/prism/traversal laws; well-behavedness laws for *profunctor* optics left as future work.
- Language requirements: higher-order functions, higher-kinded type parameters, interfaces vs implementations — **not** Haskell-specific; Scala sketch in App. B.
- Credits community work: Kmett, O’Connor, van Laarhoven, Barton, Ben-Kiki, Hird, et al.

## Relationship to InductiveKeyPath

| Paper idea | Project mapping |
|---|---|
| Modular first-class accessors | Goal of composable [[InductiveKeyPath]] / [[InductiveCasePath]] |
| Four-parameter polymorphic optics | [[Optics/Polymorphic-Optics]]; Bow `P*`; not yet in IKP |
| Composition via shared encoding | Swift lacks rank-n profunctors → three mechanisms on [[Optics/Composition]] |
| Lens∘Prism LUB (no Monoidal) | [[AffineTraversal]] (Plan 5) |
| Traversal + FunList | [[Optics/Traversal]] (Plan 4) |
| Adapter plumbing | [[Optics/Iso]] (not yet in IKP) |
| VL alternative encoding | [[Optics/Van-Laarhoven]] |

## Related pages

[[Optics/Profunctor-Optics]] · [[Optics/Van-Laarhoven]] · [[Optics/Composition]] · [[Optics/Iso]] · [[Optics/Traversal]] · [[Optics/Polymorphic-Optics]] · [[People/Edward-Kmett]] · [[Learning/Kmett-Lenses-Talk]] · [[Content/Penner-Optics-By-Example-2020]]
