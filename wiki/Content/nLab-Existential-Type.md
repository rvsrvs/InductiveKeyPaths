---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://ncatlab.org/nlab/show/existential+type
---

# nLab: existential type (missing page → related entries)

**Requested URL:** [ncatlab.org/nlab/show/existential+type](https://ncatlab.org/nlab/show/existential+type)  
**Status as of ingest (2026-07-18):** **HTTP 404 — no page with that title**

nLab does **not** currently host a page titled *existential type*. The closest first-class entries for the same conceptual neighbourhood are:

| nLab page | URL | Role |
|---|---|---|
| **dependent sum type** | [show/dependent+sum+type](https://ncatlab.org/nlab/show/dependent+sum+type) | Σ-types / dependent pairs; constructive “there is a *d* with *c* in *C_d*” |
| **existential quantifier** | [show/existential+quantifier](https://ncatlab.org/nlab/show/existential+quantifier) | Logic ∃; in DTT = **bracket type / propositional truncation of Σ** |
| **System F** | [show/System+F](https://ncatlab.org/nlab/show/System+F) | Impredicative **universal** (∀) polymorphism — dual quantifier at the type level |
| **polymorphism** | [show/polymorphism](https://ncatlab.org/nlab/show/polymorphism) | Parametric vs ad hoc; ∀-style type variables |

Theory landing (updated with this material): [[TypeTheory/Existential-Types]].  
Programming/Swift surface: [[TypeTheory/Opaque-Types]].  
Wikipedia PL/ADT account: [[Content/Wikipedia-Existential-Types]].

## What nLab *does* say (dependent sum)

From *dependent sum type*:

- Terms of <math>\sum_{x:A} B(x)</math> are **ordered pairs** `(x, y)` with `x : A` and `y : B(x)` — also called **dependent pair type**.
- Also called **dependent coproduct**; categorical semantics: internal coproducts over an index (fibration categories).
- Special cases: if `B` independent of `x` → ordinary product `A × B`; if `A = Bool` → binary coproduct.
- **Adjoint dual** of dependent product (Π / dependent function / sections of a bundle):

| Type former | Terms mean |
|---|---|
| Dependent product Π | Dependent function / section |
| Dependent sum Σ | Dependent pair / element of total space |

- Full formation / intro / elim / β / η rules (positive and negative presentations) — formal type theory, not PL sugar.

## What nLab says (existential quantifier)

From *existential quantifier*:

- Logic: <math>\exists x:T.\,\phi(x)</math> true iff φ holds for **at least one** object of type `T`.
- Important caveat: ∃ may be provable **without** a constructible witness term in the context.
- Elimination characterized by a left-adjoint-style rule (prove `Q` from ∃ by assuming a generic `x` and `P(x)`).
- **In dependent type theory** (propositions-as-types): existential quantifier ≔ **bracket type / propositional truncation of the dependent sum**:

```text
∃ x:A. P(x)  ≃  ‖ Σ_{x:A} P(x) ‖
```

  (also presented via impredicative encoding over `Prop`, or as a higher inductive type with a `exist` constructor plus path constructors making it a proposition).

## Three notions often conflated

| Notion | What you get | nLab home | PL / Swift analogue |
|---|---|---|---|
| **Σ** (dependent sum) | Pair: **visible** first component + dependent second | dependent sum type | `(T, value)` / open witness |
| **Logic ∃** | Proposition: “some *x* exists” — **no** retained witness | existential quantifier = ‖Σ‖ | Boolean “is there any?” |
| **PL existential type** | Runtime package of a **hidden type** + operations (pack/open) | *no* dedicated nLab page | Swift `any P`, System-F-style ∃ (cf. Wikipedia/Mitchell–Plotkin) |

[[Content/Wikipedia-Existential-Types]] covers the third row (modules/ADTs). nLab’s constructive type theory path is rows 1–2. They are **related but not identical**.

## Relation to InductiveKeyPath

| nLab idea | IKP |
|---|---|
| Σ-pair keeps the witness | Ideal recursive path would keep concrete `Tail` (Plan 6 generics) |
| Truncation / logic ∃ forgets *which* | Closer to “I only know some path exists” — weaker than needed for algebra |
| PL `any` erases type identity | Current `.branch` payload — [[GADT]] cost |
| Open/elim of package | [[Content/SE-0352-Implicit-Open-Existentials]] at call sites |

## Related pages

[[TypeTheory/Existential-Types]] · [[TypeTheory/Opaque-Types]] · [[Content/Wikipedia-Existential-Types]] · [[DependentTypes]] · [[GADT]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0352-Implicit-Open-Existentials]]
