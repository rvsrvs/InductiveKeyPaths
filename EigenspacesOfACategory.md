# Eigenspaces of a Category — the Diagonal Functor as Projection and Trace

## Why this document exists

`DiagonalFunctor.md` introduces the diagonal functor `Δ : Set → [I, Set]` and
its two adjoints `∃ ⊣ Δ ⊣ ∀`. This companion answers a different question: in
what sense is the *image* of `Δ` — the constant families — an **eigenspace**, and
where do the **eigenvalues** actually live?

The short answer, developed below, is that `Δ`'s image behaves like a fixed
subspace and `Δ` composed with its adjoints behaves like the projection onto it,
in three precise senses:

1. **Fixed-point eigenspace.** Constant families are the fixed objects of an
   idempotent (co)monad `Δ∘lim` / `Δ∘colim` — the categorical `P² = P`.
2. **Eigenvalue-1 eigenspace of the symmetry.** Constant families are exactly
   the families invariant under reindexing — the trivial representation, the
   simultaneous eigenvalue-1 eigenspace of the permutation action.
3. **The diagonal is a trace.** Restricting a "matrix" (a profunctor over pairs
   of indices) to its diagonal and integrating is the categorical trace; the
   eigenvalues are the scalars that fall out of it. `Δ` is what exposes the
   diagonal.

A caveat runs through all three: in plain `Set` there is no field, so you get
eigen*spaces*, eigen*projections*, and a *trace operation*, but not a spectrum
of numbers. To make the structure **literal** rather than analogical, the Swift
below works in the ℝ-enriched incarnation — a family is a real vector indexed by
`I` — which is the categorified setting where `Δ`'s image genuinely is an
eigenspace and averaging genuinely is the eigenprojection. Each section states
the general categorical fact and then illustrates it in that linear model.

All Swift is point-free: named functions only, no trailing-closure or anonymous
syntax, small fixed arities so sums are written out rather than folded through a
closure.

## 0. A family is a vector; `[I, Set]` is the space

Fix a three-object discrete index category `I = {0, 1, 2}`. A family
`F : I → Set` assigns a fiber to each index. Take every fiber to be ℝ; then a
family *is* a vector in ℝ³, and `[I, ℝ-Vect]` is that vector space. This is the
enriched incarnation of `[I, Set]` in which the eigen-structure is exact.

```swift
// A family over I = {0,1,2}, fibered in ℝ. This IS a vector; [I, ℝ] is ℝ³.
struct Family3 {
    let at0: Double
    let at1: Double
    let at2: Double
}

// Forward composition, the only combinator we need. `composed` is a named
// function, so nothing anonymous escapes.
func forward<A, B, C>(_ f: @escaping (A) -> B, _ g: @escaping (B) -> C) -> (A) -> C {
    func composed(_ input: A) -> C {
        return g(f(input))
    }
    return composed
}
```

## 1. Constant families are a fixed-point eigenspace

**The general fact.** For `I` connected, `colim ∘ Δ ≅ Id` and `lim ∘ Δ ≅ Id` —
the statement that `Δ` is fully faithful. Therefore `Δ ∘ lim` is an idempotent
comonad and `Δ ∘ colim` is an idempotent monad on `[I, Set]`. An idempotent
endofunctor is the categorical `P² = P`, and its fixed objects — the coalgebras
of `Δlim`, the algebras of `Δcolim` — are exactly the constant families. An
eigenspace is the fixed space of a projection; the image of `Δ` is the fixed
space of a projection built from `Δ` and its adjoint.

**The linear illustration.** `Δ` is the constant embedding. The "scalar part"
map (`lim`/`colim`'s enriched incarnation, the averaging Reynolds operator) sends
a vector to its mean, and re-embedding gives the idempotent projection onto the
constants.

```swift
// Δ : ℝ → [I, ℝ]   — the diagonal embedding, a scalar as a constant family.
func constant(_ scalar: Double) -> Family3 {
    return Family3(at0: scalar, at1: scalar, at2: scalar)
}

// The scalar part — the enriched `lim`/`colim`, i.e. projection onto invariants.
func scalarPart(_ family: Family3) -> Double {
    return (family.at0 + family.at1 + family.at2) / 3
}

// P = Δ ∘ scalarPart : the eigenprojection onto the constant subspace.
func eigenProjection(_ family: Family3) -> Family3 {
    return forward(scalarPart, constant)(family)
}
```

`eigenProjection` is idempotent — `P² = P` — because `scalarPart(constant(m)) ==
m`: averaging an already-constant vector returns the same scalar. So
`eigenProjection(eigenProjection(v)) == eigenProjection(v)` for every `v`, and
its fixed points — the vectors it leaves alone — are precisely the constants,
the image of `Δ`. That is the fixed-point eigenspace, realised as the image of an
idempotent.

## 2. Constant families are the eigenvalue-1 eigenspace of the symmetry

**The general fact.** The automorphisms of `I` — relabelings of the indices —
act on `[I, Set]` by permuting fibers. The families invariant under *all* of them
are exactly the constant ones: the image of `Δ`. In representation-theoretic
terms `Δ(Set)` is the **trivial subrepresentation** — the simultaneous
eigenvalue-1 eigenspace of every permutation operator. `Δ` is "the scalar part,"
the categorical shadow of the fact that the operators commuting with everything
are exactly the scalars `λ·I`.

**The linear illustration.** Let the cyclic group act by shifting indices. A
constant family is fixed by the shift — an eigenvector with eigenvalue 1 — and the
averaging operator of §1 is the projection onto that eigenspace (its eigenvalues
are 1 on the constants and 0 on their complement).

```swift
// The generator of the ℤ/3 reindexing action: a cyclic shift of the fibers.
func cycle(_ family: Family3) -> Family3 {
    return Family3(at0: family.at2, at1: family.at0, at2: family.at1)
}
```

For any scalar `x`, `cycle(constant(x)) == constant(x)`: the constant family is a
fixed point of the symmetry — eigenvalue 1. And `eigenProjection` is the group
average `(Id + cycle + cycle²)/3`, the Reynolds operator, whose image is the
eigenvalue-1 eigenspace and whose kernel is everything the symmetry moves. Sense 1
and Sense 2 are the same projection seen two ways: the idempotent comonad `Δ∘lim`
*is* averaging over the symmetry.

## 3. The diagonal is a trace; this is where eigenvalues live

**The general fact.** From `DiagonalFunctor.md` §4, maps `Σ → Π` form a "matrix"
indexed by pairs of indices,

```text
Hom(Σ, Π) = ∫_A ∫_{A'} Hom(F(A'), F(A)),
```

and the natural transformations are the diagonal `A = A'`:

```text
Nat(F, F) = ∫_A Hom(F(A), F(A)).
```

Restricting a hom-profunctor to its diagonal and taking the **end** yields
`Nat(F, F)`; taking the **coend** `∫^A P(A, A)` yields the **trace** (or
*shadow*) of the profunctor. Both are "evaluate on the diagonal" — the operation
`Δ` exposes. In linear algebra the trace is the sum of the diagonal entries and
equals the sum of the eigenvalues: the diagonal is exactly where the eigenvalues
are read off. So the scalars you sense behind `Δ` are the values of these
(co)ends on the diagonal.

**The linear illustration.** An operator on the family is a 3×3 matrix — a value
of `Hom(F(A'), F(A))` at each cell `(A', A)`. Its diagonal restriction is the
natural / block-diagonal part; the trace sees only that diagonal and discards the
off-diagonal cross-terms.

```swift
// An operator on the family: the "matrix" whose (row, col) cell is a
// component of Hom(F(A'), F(A)). Rows are A, columns are A'.
struct Operator3 {
    let m00: Double, m01: Double, m02: Double
    let m10: Double, m11: Double, m12: Double
    let m20: Double, m21: Double, m22: Double
}

// The categorical trace / shadow: the coend on the diagonal, ∫^A P(A, A).
func trace(_ op: Operator3) -> Double {
    return op.m00 + op.m11 + op.m22
}

// Restrict-to-the-diagonal: the natural part, Nat(F, F). Off-diagonal → 0.
func diagonalPart(_ op: Operator3) -> Operator3 {
    return Operator3(
        m00: op.m00, m01: 0, m02: 0,
        m10: 0, m11: op.m11, m12: 0,
        m20: 0, m21: 0, m22: op.m22
    )
}
```

For every `op`, `trace(op) == trace(diagonalPart(op))`: the trace is blind to
everything off the diagonal. The `roundTrip` of `DiagonalFunctor.md` §4 —
`inject at A`, cross a bridge `Σ → Π`, `project at the same A` — reads exactly the
diagonal cell `(A, A)` and nothing else. Running it over all indices assembles
`diagonalPart`; summing gives `trace`. The **block-diagonal lawful bridge** is
`id_F`, whose only content is its diagonal entries — the eigen-aligned operator.

## 4. Back to the GADT families

The eigen-picture makes the `0 ↔ 1` remark from `DiagonalFunctor.md` §5 vivid. An
operator is *already diagonal* when its off-diagonal cells vanish; that is exactly
the **index-disjoint** GADT, where each concrete index is produced by at most one
constructor, the sum's `0`-branches and the product's `1`-branches fill the
off-diagonal, and `Σ ≅ Π` is a **biproduct**. A diagonal matrix wears its
eigenvalues on the diagonal and needs no diagonalizing; an index-disjoint GADT
wears its content on the diagonal and needs no bridge — the canonical comparison
`Σ → Π` is already an isomorphism.

```swift
// Reusing DiagonalFunctor.md's Σ (Fibered) and Π (Product): when the family is
// index-disjoint, project-then-inject at a fixed index is a diagonal cell, and
// copairing these cells over all indices is the biproduct iso Σ ≅ Π.
//
//   func diagonalCell<I: Index>(_ index: I) -> (Product) -> Fibered {
//       return forward(counit(index), unit(index))   // ε_A then η_A  :  Π → F(A) → Σ
//   }
//
// The off-diagonal cells are the 0/1-filled branches; they carry no content, so
// the diagonal cells are all there is — hence Σ and Π coincide.
```

An *overlapping-index* GADT — two constructors sharing an index — is a
non-diagonal matrix: the sum at that index is a real choice `A + B`, the product
is `A × B`, and they genuinely differ. `roundTrip` there is a trace: it keeps the
diagonal (the natural endomorphisms) and discards the cross-terms `F(A') → F(A)`
for `A ≠ A'` that a general bridge could carry. Enforcing a lawful optic is
enforcing that the bridge is diagonal — that the operator is in its eigenbasis.

## 5. The limits of the analogy — and where it becomes literal

In plain `Set` there is no field, so the three senses give you genuine structure
but not numbers: a fixed-point **subcategory** (the constant families), an
idempotent **(co)monad** projecting onto it, and a **trace operation** (the
diagonal coend) — but no spectrum of scalars to call "the eigenvalues." The Swift
above smuggles in ℝ precisely to have numbers; that is the enrichment doing the
work, not `Set` alone.

The analogy becomes literal exactly when the ambient category is linear enough to
have numbers on its own:

- In **2-vector spaces** (Kapranov–Voevodsky), a functor between finite index
  categories is a matrix of vector spaces, and the diagonal coend is a literal
  trace valued in a vector space; its dimension is a number.
- Over **groupoids**, the diagonal coend computes **groupoid cardinality**
  (Baez–Dolan) and, for a general category, **Leinster's Euler characteristic** —
  a rational number that is the honest categorical trace of the identity.
- The **trivial-representation multiplicity** of §2 becomes the literal
  eigenvalue-1 dimension: `dim(Δ-image) = 1` for a connected `I`, the rank of the
  averaging projection.

So the instinct is correct: `Δ` is the "restrict-to-the-diagonal / take-the-
invariant-part" operator, its image is the eigenvalue-1 eigenspace of the
reindexing symmetry, and the eigenvalues are what fall out of the diagonal when
the setting is linear enough to have a spectrum at all.

## 6. Summary

| Eigen concept | Category theory | Swift / library |
|:--|:--|:--|
| Eigenspace (fixed subspace) | image of `Δ` = constant families | `constant`'s range; fixed points of `eigenProjection` |
| Eigenprojection `P² = P` | idempotent (co)monad `Δ∘lim` / `Δ∘colim` | `eigenProjection = forward(scalarPart, constant)` |
| Eigenvalue-1 eigenspace | invariants of reindexing = trivial rep | `cycle(constant(x)) == constant(x)` |
| The projector as symmetrization | Reynolds / group average | `(Id + cycle + cycle²)/3 = eigenProjection` |
| Trace = Σ eigenvalues | diagonal coend `∫^A P(A,A)` (shadow) | `trace(op) == trace(diagonalPart(op))` |
| Natural part | end `Nat(F,F) = ∫_A Hom(F(A),F(A))` | `diagonalPart` |
| Already-diagonal operator | index-disjoint GADT, biproduct `Σ ≅ Π` | vanishing off-diagonal (`0 ↔ 1`) |
| Literal eigenvalues | categorification (2-vect, Euler characteristic) | requires ℝ-enrichment, not `Set` |

The one sentence: **the constant families are the eigenvalue-1 eigenspace of the
reindexing symmetry, `Δ` composed with its adjoints is the eigenprojection onto
them, and the eigenvalues themselves are the scalars the diagonal coend — the
categorical trace — reads off, literal only once the setting is linear.**

See also: `DiagonalFunctor.md` (the `∃ ⊣ Δ ⊣ ∀` triple, §4 the matrix/round-trip,
§5 the `0 ↔ 1` biproduct); `VisionSupplement.md` §14 (the optic-residual coend,
a *different* diagonal — over `M`, not over the index `A`).
