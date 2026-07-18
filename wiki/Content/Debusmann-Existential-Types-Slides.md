---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2002
url: https://www.ps.uni-saarland.de/courses/seminar-ws02/ExistentialTypes.slides.pdf
---

# Existential Types (Debusmann seminar slides, Saarland)

**Author:** Ralph Debusmann (`rade@ps.uni-sb.de`)  
**Venue:** Programming Systems Lab, Universität des Saarlandes — seminar WS 2002  
**Form:** Slide deck (~42 content pages; PDF 115 pages with overlays)  
**PDF:** [ExistentialTypes.slides.pdf](https://www.ps.uni-saarland.de/courses/seminar-ws02/ExistentialTypes.slides.pdf)  
**Primary textbook:** Benjamin C. Pierce, *Types and Programming Languages* (2002)

Pedagogical companion to [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]]: TAPL-style **pack/open** rules, encoding of ∃ via ∀, parametricity, and **ADT vs object** packaging. Theory landing: [[TypeTheory/Existential-Types]].

## Outline (slides)

1. Typing and evaluation rules (intro/elim)  
2. Encoding existential types with universals  
3. ADTs and objects  
   - (a) ADTs  
   - (b) Objects  
   - (c) Objects vs ADTs  

## Pack / open (TAPL presentation)

### Introduction (T-PACK)

```text
Γ ⊢ t : [S/X]T
─────────────────────────────── T-PACK
Γ ⊢ ⟨S, t⟩ as ∃X.T  :  ∃X.T
```

- Value is a **pair** of a type component `S` and a term `t`.  
- Intuition: module with type component `S` and term component whose type is `T` with `S` for `X`.  
- Without `as ∃X.T`, types are **not unique** (same pack can inhabit many ∃ types) — annotation mandatory (same lesson as Mitchell–Plotkin SOL).

Example:

```text
⟨Int, {a=5, f=λx:Int.succ(x)}⟩ as ∃X.{a:X, f:X→X}
```

### Elimination (T-UNPACK)

```text
Γ ⊢ t1 : ∃X.T1
Γ, X, x:T1 ⊢ t2 : T2
X ∉ FV(T2)
──────────────────────────────── T-UNPACK
Γ ⊢ open ⟨X, x⟩ = t1 in t2  :  T2
```

Evaluation:

```text
open ⟨X, x⟩ = (⟨S, t⟩ as T1) in t2  →  [S/X][t/x]t2
```

**Scoping:** result type must not mention free `X` — cannot return the abstract component “raw” (`open … in x.a` errors). Side condition is AB.3-style representation non-escape.

Cannot use abstract fields as concrete types (`succ(x.a)` when `a:X` fails).

## Encoding ∃ via ∀

Duality: ∀ = for all; ∃ = for some. Encode:

```text
∃X.T  ≝  ∀Y. (∀X. T → Y) → Y
```

Operational view: a package is a value that, given a **result type** `Y` and a **continuation** `∀X.T → Y`, runs the continuation on the hidden witness.

| Form | Encoding |
|---|---|
| open | `t1 [T2] (λX. λx:T. t2)` |
| pack `⟨S,t⟩ as ∃X.T` | `λY. λf:(∀X.T→Y). f [S] t` |

## Parametricity → representation independence

Two packages with different carriers but same “abstract behaviour” (e.g. constant-zero `f`) yield the same open results. Evaluation of clients is **parametric in X** — basis for ADTs/objects as programmer abstractions (cf. Mitchell–Plotkin representation independence agenda).

## ADTs vs objects (counter example)

### ADT style (SML signature/structure)

- One **shared** abstract type `counter`; values are bare representation elements.  
- Binary operations easy (same rep for both args).  
- Implementations of the *module* are not freely mixed as values of different carriers under one abstract type in the object sense.

### Object style

```text
C = ∃X.{ state:X, methods:{ get:X→Int, inc:X→X } }
```

- Each counter is a **whole package** (state + methods).  
- Different implementations freely **intermixed**.  
- Mutators must **repack** fresh state (`sendinc` opens, updates, packs as `C` again) — cannot return naked `X` (scoping).  
- **Binary methods fail** in pure form: `union : X → IntSet → X` cannot open the second `IntSet`’s private rep. Mainstream OO hybrids (C++/Java) weaken pure object model to allow binary ops.

| Style | Intermix impls | Binary ops on abstract type |
|---|---|---|
| ADT (shared abstract type) | Limited | Yes |
| Object (per-value ∃ package) | Yes | No (pure form) |

## References (slides)

- Pierce TAPL (2002)  
- Pitts 1998 — existential types, logical relations, operational equivalence  
- Mitchell 1991 — equivalence of data representations  
- Cardelli & Leroy — abstract types and the dot notation  

## Map to Swift / IKP

| Slides | Project |
|---|---|
| `⟨S,t⟩ as ∃X.T` | Construct `any P` / `any P<Args>` with known interface |
| Mandatory annotation | SE-0335 `any` + SE-0353 PAT args |
| `open` + `X ∉ FV(result)` | Don’t leak abstract type; SE-0352 local open + re-erase |
| Encoding via ∀ | Existentials not primitive — related to CPS-style open |
| Object-style package | Each path tail as independent box |
| ADT shared type | Ideal of one concrete `Tail` / Plan 6 generics for binary algebra |
| Binary ops need shared rep | Why two `any Equatable` / two separately opened paths don’t share identity |

## Related pages

[[TypeTheory/Existential-Types]] · [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] · [[Content/Wikipedia-Existential-Types]] · [[TypeTheory/Opaque-Types]] · [[GADT]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0353-Constrained-Existentials]]
