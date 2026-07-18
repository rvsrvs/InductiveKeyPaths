---
type: knowledge
domain: tech
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
---

# Identity Types (paths)

In Martin-Löf type theory, **equality is a type**. For `a, x : A`, the **identity type** (also: equality type, path type) `a =_A x` is a type whose terms are **identifications** (paths) from *a* to *x*. Source development: Rijke 2019 §5 — [[Content/Rijke-Introduction-to-HoTT-2019]]; landing: [[TypeTheory/Homotopy-Type-Theory]].

## Inductive definition (based form)

Fix `a : A`. The family `a =_A x` indexed by `x : A` is inductive with single constructor:

```text
refl_a : a =_A a
```

**Path induction** (identification elimination, J): for a family `P(x, p)` over `x : A` and `p : a =_A x`,

```text
path-ind_a : P(a, refl_a) → ∏(x:A) ∏(p:a=_A x) P(x, p)
```

with computation `path-ind_a(d, a, refl_a) ≡ d`.

Binary form `x =_A y` in context `x:A, y:A` is the same idea with constructor `refl_x` at each *x*.

> [!tip] Mental model
> You never “inspect” an arbitrary path by cases other than reducing the *refl* case: path induction is the only eliminator. All structure (concat, inv, transport) is derived from it.

## Groupoid structure (§5.2)

Paths can be composed and inverted; laws hold **propositionally** (as paths between paths), not always judgmentally:

| Operation | Type (sketch) |
|---|---|
| Concat `p · q` | `(x = y) → (y = z) → (x = z)` |
| Inverse `p⁻¹` | `(x = y) → (y = x)` |
| Associator | `(p · q) · r = p · (q · r)` |
| Left/right unit | `refl · p = p`, `p · refl = p` |

So every type carries a **groupoid**-like structure; higher paths give higher groupoid / ∞-groupoid structure in HoTT.

## Action on paths and transport (§5.3–5.4)

- **`ap_f`:** for `f : A → B` and `p : x =_A y`, a path `ap_f(p) : f(x) =_B f(y)` (functions preserve equality).  
- **Transport `tr_B`:** for family `B` over `A` and `p : x = y`,  
  `tr_B(p) : B(x) → B(y)`  
  with `tr_B(refl) ≡ id`. Dependent types “move” their fibers along base paths — the fibration picture.  
- **`apd_f`:** for `f : ∏(x:A) B(x)`,  
  `apd_f(p) : tr_B(p, f(x)) = f(y)`.

Path lifting in a total space: a base path and a point over the domain determine a path in `∑(x:A) B(x)` (Rijke Ex. 5.4).

## Judgmental vs propositional equality

| Kind | Notation (Rijke) | Role |
|---|---|---|
| Judgmental | `a ≡ b : A` | Definitional; computation; not a type |
| Propositional | `p : a = b` | A type; proofs/identifications are data |

Many algebraic laws (assoc of path concat, assoc of `+` on `ℕ`) are *propositional*. This distinction is why “proving `==` in Swift” is a different game from path algebra in HoTT.

## Relation to this library

- Swift has no native identity type; `==` / `Equatable` is closer to a **set-level** decision procedure than to paths with higher structure.  
- [[DependentTypes]] uses “contractible” in the HoTT sense for *zero-size type-level paths*: one inhabitant, no stored equality proof. See [[TypeTheory/Contractible-Types]].  
- Optic **laws** ([[LensLaws]], [[PrismLaws]]) are intended as propositional equalities on values after get/set — informal cousins of path equations, not a formalization in type theory.

## Related pages

[[TypeTheory/Homotopy-Type-Theory]] · [[TypeTheory/Contractible-Types]] · [[Content/Rijke-Introduction-to-HoTT-2019]] · [[DependentTypes]] · [[CategoryTheory]] · [[TypeTheory/ProductCoproduct]]
