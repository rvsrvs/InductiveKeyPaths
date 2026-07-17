---
type: knowledge
domain: tech
created: 2026-07-17
updated: 2026-07-17
confidence: high
source: ingest
---

# Profunctor Optics

Encoding of optics as **higher-rank functions over profunctors**, so that every optic kind shares one shape and composition is ordinary function composition. Primary source: [[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] (Pickering, Gibbons, Wu — *Profunctor Optics: Modular Data Accessors*).

Related encoding: [[Optics/Van-Laarhoven]] (functor constraint instead of profunctor constraint).

## Motivation

Concrete optics do not compose cleanly across kinds:

- Lens = `view` + `update` (product / “always one focus”)
- Prism = `match` + `build` (sum / “maybe this case”)
- Adapter = `from` + `to` (plumbing / whole-structure re-representation)
- Traversal = multi-focus walk with effect sequencing

You can compose two lenses or two prisms with ad-hoc glue, but **lens ∘ prism** has no obvious concrete product type. The fix is to stop packaging the two methods as a record and instead treat an optic as a **transformer lifter**.

## Core type

```haskell
type Optic p a b s t = p a b → p s t
```

- `p` — a *profunctor*: something that transforms “inputs” contravariantly and “outputs” covariantly
- `a`/`b` — focus type before / after
- `s`/`t` — structure type before / after

A value of type `Optic P A B S T` turns any `P`-transformer on the focus into a `P`-transformer on the whole structure.

## Profunctor ingredients

```haskell
class Profunctor p where
  dimap :: (a' → a) → (b → b') → p a b → p a' b'
  -- laws: dimap id id = id; dimap (f'∘f) (g∘g') = dimap f g ∘ dimap f' g'

class Profunctor p ⇒ Cartesian p where    -- aka Strong
  first  :: p a b → p (a × c) (b × c)
  second :: p a b → p (c × a) (c × b)

class Profunctor p ⇒ Cocartesian p where  -- aka Choice
  left  :: p a b → p (a + c) (b + c)
  right :: p a b → p (c + a) (c + b)

class Profunctor p ⇒ Monoidal p where
  par   :: p a b → p c d → p (a × c) (b × d)
  empty :: p () ()
```

| Constraint | What it “adds” | Optic |
|---|---|---|
| `Profunctor` only | pre/post process both ends | **Adapter** |
| `Cartesian` | strength for products | **Lens** |
| `Cocartesian` | strength for sums | **Prism** |
| `Cartesian` + `Cocartesian` + `Monoidal` | products, sums, *and* multi-focus sequencing | **Traversal** |

### Profunctor optic synonyms

```haskell
type AdapterP  a b s t = ∀p. Profunctor p                         ⇒ Optic p a b s t
type LensP     a b s t = ∀p. Cartesian p                          ⇒ Optic p a b s t
type PrismP    a b s t = ∀p. Cocartesian p                        ⇒ Optic p a b s t
type TraversalP a b s t = ∀p. (Cartesian p, Cocartesian p, Monoidal p) ⇒ Optic p a b s t
```

Paper proves each is **isomorphic** to the corresponding concrete record (via C2P / P2C and Appendix C).

## The lattice (Figure 5)

```
              Traversal
             /         \
          Lens         Prism
             \         /
              Adapter
```

Arrow *X → Y* means *X is a subclass of Y* (more constrained → more specific). Composition of heterogeneous optics sits at the **least upper bound** of constraints:

| Compose | Result constraint | Informal result |
|---|---|---|
| Adapter ∘ anything | that anything | still that optic |
| Lens ∘ Lens | Cartesian | Lens |
| Prism ∘ Prism | Cocartesian | Prism |
| Lens ∘ Prism | Cartesian + Cocartesian | **not full Traversal** (no Monoidal) |
| Traversal ∘ anything | full triple | Traversal |

The Lens∪Prism LUB (Cartesian+Cocartesian, no Monoidal) is the paper’s **fifth lattice point** — power roughly of [[AffineTraversal]] (at most one focus; no need to sequence many effects). Authors leave whether it deserves a named abstraction as future work.

## Concrete ↔ profunctor (schematic)

**Adapter**

```haskell
adapterC2P (Adapter o i) = dimap o i
adapterP2C l             = l (Adapter id id)
```

**Lens**

```haskell
lensC2P (Lens v u) = dimap (fork v id) u · first
lensP2C l          = l (Lens id fst)
```

**Prism** — dual, using `right` / sums instead of `first` / products.

**Traversal** — via `FunList` / `traverse` / `fuse`; most involved equivalence (Theorem 4).

## Composition

Because every profunctor optic is a function `p a b → p s t`, composition is `(.)`:

```haskell
-- types align as s/t of the “inner” optic with a/b of the “outer”
outer . inner  ::  (constraints of both)
```

Constraints **conjoin**. That is why the lattice becomes visible only in this encoding — concrete records have no uniform composition operator across kinds.

Complex-number analogy from the paper: reals and imaginaries compose among themselves; complex numbers make mixed sums expressible. Profunctor optics are the “complex numbers” of data accessors.

## Naming vs libraries

| This paper | Common `lens` / profunctors ecosystem |
|---|---|
| Adapter | often **Iso** (even without invertibility) |
| Cartesian / Cocartesian | **Strong** / **Choice** |
| `first`/`second`/`left`/`right` | sometimes `first'`… to avoid Arrow clash |
| Type order `a b s t` | often `s t a b` |

## vs Van Laarhoven

| | Van Laarhoven | Profunctor (this paper) |
|---|---|---|
| Shape | `(a → f b) → s → f t` | `p a b → p s t` |
| Varies by | constraint on functor `f` | constraint on profunctor `p` |
| Composition | `(.)` | `(.)` |
| Strength | ergonomic runners (`view`/`over` via `Const`/`Identity`) | categorical structure explicit; free mixed composition |
| Equivalence | inter-encodable with profunctor forms (ecosystem folklore + paper’s concrete↔P proofs) | proved equal to *concrete* records |

See [[Optics/Van-Laarhoven]] for the `f`-constraint hierarchy used in practice by Kmett’s `lens`.

## Relevance to InductiveKeyPath

Swift does not expose rank-n quantification over higher-kinded profunctors in the Haskell sense, so IKP cannot adopt `Optic p a b s t` as a single type. The paper still matters because:

1. It is the cleanest statement of **why** mixed composition needs a shared encoding.
2. The **lattice** matches the project’s planned tiers: Adapter≈[[Optics/Iso]], Lens, Prism, LUB≈[[AffineTraversal]], Traversal.
3. Polymorphic four-parameter forms (`a b s t`) underwrite [[Optics/Polymorphic-Optics]] / Bow `P*`.
4. “Laws not required for representation” vs “laws required for meaning” parallels IKP’s [[LensLaws]] / [[PrismLaws]] work.

IKP reconstructs the lattice with **protocols + inductive path values + macros** — see [[Optics/Composition]] — instead of profunctor constraints.

## Related pages

[[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] · [[Optics/Van-Laarhoven]] · [[Optics/Composition]] · [[Optics/Iso]] · [[Optics/Traversal]] · [[Optics/Polymorphic-Optics]] · [[AffineTraversal]] · [[Lens]] · [[Prism]] · [[People/Jeremy-Gibbons]] · [[People/Matthew-Pickering]] · [[People/Nicolas-Wu]] · [[People/Edward-Kmett]]
