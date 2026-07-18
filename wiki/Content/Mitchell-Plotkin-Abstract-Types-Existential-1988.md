---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 1988-07
url: https://homepages.inf.ed.ac.uk/gdp/publications/Abstract_existential.pdf
---

# Abstract Types Have Existential Type (Mitchell & Plotkin, 1988)

**Authors:** [[People/John-C-Mitchell]], [[People/Gordon-Plotkin]]  
**Venue:** *ACM Transactions on Programming Languages and Systems* (TOPLAS) **10**(3):470–502, July 1988  
**Earlier:** POPL 1985 (New Orleans)  
**PDF:** [homepages.inf.ed.ac.uk/gdp/publications/Abstract_existential.pdf](https://homepages.inf.ed.ac.uk/gdp/publications/Abstract_existential.pdf)  
**Also cited as:** theory.stanford.edu/~jcm/papers/mitch-plotkin-88.pdf

Canonical formal account that **abstract data type packages are values of existential type**. Theory landing: [[TypeTheory/Existential-Types]]. Swift surface: [[TypeTheory/Opaque-Types]].

## Thesis

Ada packages, Alphard forms, CLU clusters, and ML `abstype` all bind names to a **data algebra**: a private carrier type plus operations, packaged so the representation is inaccessible. The paper:

1. Separates **defining** a data algebra from **binding** names to its components.  
2. Types data algebras with **existential types** <math>\exists t.\,\sigma</math> (“there exists a type *t* with operations of types …”).  
3. Embeds this in **SOL** — a second-order typed λ-calculus (notational variant of Girard’s **System F**, extension of Reynolds’ polymorphic λ-calculus) with both **∀** (polymorphism) and **∃** (abstract types).

Slogan (title and Wikipedia paraphrase): **abstract types have existential type**.

## Data algebra and `pack`

```text
pack τ M₁ … Mₙ to ∃t.σ
```

- `τ` — concrete representation type (carrier).  
- `Mᵢ` — implementing operations at types with `τ` substituted for the abstract `t`.  
- `∃t.σ` — interface: how the package may be *used*, without revealing `τ` or algorithms.

Typing sketch: if each `Mᵢ : [τ/t]σᵢ`, then  
`pack τ M₁…Mₙ to ∃t.(σ₁ ∧ … ∧ σₙ) : ∃t.(σ₁ ∧ … ∧ σₙ)`.

The **intended existential type is part of the syntax** of `pack` so the type is unique — without it, one pack could inhabit many ∃ types (same issue as modern annotations / `as any …`).

### Complex numbers (paper’s running example)

```text
abstype complex with
  create : real → real → complex,
  plus   : complex → complex → complex,
  re, im : complex → real
is
  pack (real × real)  <impls…>  to  ∃t. …
in  …
```

Implementations use pairs of reals; outside the package only `create` / `plus` / `re` / `im` apply.

## `abstype` = open + bind (three rules)

```text
abstype t with x₁:σ₁, …, xₙ:σₙ is M in N
```

| Rule | Content |
|---|---|
| **AB.1** | `M` must have type `∃t.(σ₁ ∧ … ∧ σₙ)` |
| **AB.2** | Scope: free identifiers in `N` (other than the `xᵢ`) must not mention `t` free in their types — blocks “outer `stack` ≠ inner `stack`” bugs |
| **AB.3** | Result type of `N` must not mention free `t` — representation does not escape the scope (ML-style local abstype) |

Reduction (open eliminates pack):

```text
abstype t with x:σ is (pack τ M to ∃t.σ) in N
  →  [M/x][τ/t]N
```

So **pack = intro**, **abstype = elim** for existential types — the same dual later seen as open/elim in Swift ([[Content/SE-0352-Implicit-Open-Existentials]]).

## SOL (sketch)

| | |
|---|---|
| Types | constants, `→`, `∧` (product), `∨` (sum), `∀t.α` (poly), `∃t.α` (abstract package) |
| Terms | λ, application, pairs, case on sums, type abstraction `Λt.M` / application `M{τ}`, **pack** / **abstype** |
| Metatheory claimed | evaluation need not consult types; types preserved under reduction → no run-time type errors from this discipline |

Authors stress: SOL is more flexible than Ada/CLU/ML *of the day* because **data algebras are first-class** (pass/return packages), not only declaration-bound names.

## Formulas-as-types (Section 4)

Existential type formers match **intuitionistic proof rules for ∃**. The paper situates SOL in the Howard/Curry formulas-as-types tradition: designing languages from constructive logic. Universal quantifier ↔ polymorphic types; existential ↔ abstract packages. Related systems mentioned: Pebble, Kernel Russell, Martin-Löf type theory, calculus of constructions; later Standard ML modules influenced after this work.

## What the paper is *not*

- Full algebraic specification / initial-algebra “stack = all models of axioms” — compilers of ordinary languages don’t check that; paper studies **type-system information hiding**, not full modular verification.  
- A complete modern account of “type security” — authors flag representation independence as open (cite follow-ups [52], [55] in the text).

## Map to Swift / InductiveKeyPath

| Mitchell–Plotkin | Swift / IKP |
|---|---|
| Data algebra | Concrete type + operations hidden behind a protocol |
| `∃t.σ` | `any P` / `any P<Args>` ([[Content/SE-0335-Existential-Any]], [[Content/SE-0353-Constrained-Existentials]]) |
| `pack τ … to ∃t.σ` | Constructing a boxed value of existential type |
| `abstype … is M in N` | Open package in a scope; SE-0352 open at generic calls |
| AB.2 / AB.3 scope | Abstract type name must not leak / cross scopes incorrectly |
| First-class packages | Heterogeneous `[any Producer<Event>]` style APIs |
| Path tail as abstract structure | `any InductiveKeyPathElement<Next, Value>` — pack unknown concrete path shape ([[GADT]]) |
| Prefer static specialization | Plan 6 concrete `Tail` — leave the existential encoding |

## Section map

| § | Topic |
|---|---|
| 1 | Introduction — ML/Ada/CLU abstype; data algebra |
| 2 | Typing rules for abstract declarations; pack; AB.1–3 |
| 3 | Language SOL (syntax, opsem, comparisons) |
| 4 | Formulas as types; ∀/∃ quantifiers |
| 5 | More programming examples |
| 6 | Conclusion; representation independence; open problems |
| App. | Collected definition of SOL |

## Pedagogical companion

[[Content/Debusmann-Existential-Types-Slides]] (Saarland 2002) walks TAPL pack/open rules, ∀-encoding of ∃, and ADT-vs-object packaging — useful lecture notes alongside this paper.

## Related pages

[[TypeTheory/Existential-Types]] · [[Content/Debusmann-Existential-Types-Slides]] · [[People/John-C-Mitchell]] · [[People/Gordon-Plotkin]] · [[Content/Wikipedia-Existential-Types]] · [[Content/nLab-Existential-Type]] · [[TypeTheory/Opaque-Types]] · [[GADT]] · [[KeyPathElement]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0353-Constrained-Existentials]]
